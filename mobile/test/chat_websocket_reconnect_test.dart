// ChatRemoteDataSource's WebSocket reconnect/backoff loop — the piece that
// used to just let the stream end the moment the socket dropped. Run as
// testWidgets purely to get Flutter's fake-async test zone, which virtualizes
// Timer (the backoff uses a plain Timer) — the same technique this codebase
// already relies on elsewhere (see provider_job_lifecycle_test.dart's
// `tester.pump(Duration)` calls to skip past a real SnackBar duration)
// rather than pulling in a new test dependency like fake_async.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/data/datasources/chat_remote_data_source.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'fakes.dart';

// `with StreamChannelMixin` supplies WebSocketChannel's inherited
// StreamChannel members (cast, pipe, etc.) so only the channel-specific
// members below need a fake implementation.
class FakeWebSocketChannel with StreamChannelMixin implements WebSocketChannel {
  FakeWebSocketChannel({this.readyError});

  /// If set, [ready] completes with this instead of succeeding — simulates
  /// a failed connection attempt (as opposed to a connection that succeeds
  /// and later drops).
  final Object? readyError;

  final _incoming = StreamController<dynamic>();
  bool isClosed = false;

  @override
  Future<void> get ready => readyError == null ? Future<void>.value() : Future<void>.error(readyError!);

  @override
  Stream get stream => _incoming.stream;

  @override
  WebSocketSink get sink => _FakeWebSocketSink(this);

  @override
  String? get protocol => null;
  @override
  int? get closeCode => null;
  @override
  String? get closeReason => null;

  /// Simulates the server sending a message down this specific socket.
  void emit(String raw) => _incoming.add(raw);

  /// Simulates the socket dropping (server restart, network blip) — ends
  /// this channel's stream without anyone having called disconnect().
  void dropConnection() {
    if (isClosed) return;
    isClosed = true;
    _incoming.close();
  }
}

class _FakeWebSocketSink implements WebSocketSink {
  _FakeWebSocketSink(this._channel);
  final FakeWebSocketChannel _channel;

  @override
  Future get done => Future<void>.value();
  @override
  void add(dynamic data) {}
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future addStream(Stream stream) async {}
  @override
  Future close([int? closeCode, String? closeReason]) async {
    _channel.dropConnection();
  }
}

void main() {
  testWidgets('reconnects after the socket drops, without ending the stream', (tester) async {
    final channels = <FakeWebSocketChannel>[];
    final dataSource = ChatRemoteDataSource(
      tokenStorage: InMemoryTokenStorage(),
      baseUrl: 'http://example.com',
      channelFactory: (uri) {
        final channel = FakeWebSocketChannel();
        channels.add(channel);
        return channel;
      },
    );

    final received = <String>[];
    final subscription = dataSource.connect('1').listen((message) => received.add(message.body));
    addTearDown(subscription.cancel);
    await tester.pump();

    expect(channels, hasLength(1));
    channels[0].emit('{"id":1,"conversation_id":1,"sender_id":2,"body":"hello"}');
    await tester.pump();
    expect(received, ['hello']);

    // The socket drops on its own — not a disconnect() call.
    channels[0].dropConnection();
    await tester.pump();

    // Still nothing new yet — the reconnect is waiting out its backoff.
    expect(channels, hasLength(1));

    // Let the (1 second) backoff elapse.
    await tester.pump(const Duration(seconds: 1));

    expect(channels, hasLength(2));
    channels[1].emit('{"id":2,"conversation_id":1,"sender_id":2,"body":"still here"}');
    await tester.pump();

    // The SAME outer stream delivered a message from the NEW underlying
    // socket — reconnecting is invisible to whoever is listening.
    expect(received, ['hello', 'still here']);

    dataSource.disconnect();
  });

  testWidgets('a disconnect() stops reconnecting — no further attempts, no lingering timer', (tester) async {
    final channels = <FakeWebSocketChannel>[];
    final dataSource = ChatRemoteDataSource(
      tokenStorage: InMemoryTokenStorage(),
      baseUrl: 'http://example.com',
      channelFactory: (uri) {
        final channel = FakeWebSocketChannel();
        channels.add(channel);
        return channel;
      },
    );

    final events = <String>[];
    final subscription = dataSource.connect('1').listen(
          (message) => events.add(message.body),
          onDone: () => events.add('done'),
        );
    addTearDown(subscription.cancel);
    await tester.pump();
    expect(channels, hasLength(1));

    channels[0].dropConnection();
    await tester.pump();

    dataSource.disconnect();
    // Even if the backoff's own duration were still pending, disconnect()
    // resolves it immediately rather than leaving it to fire later.
    await tester.pump(const Duration(seconds: 5));

    expect(channels, hasLength(1)); // no reconnect attempt was made
    expect(events, contains('done')); // the stream itself actually ended
  });

  testWidgets('connect() called again tears down the previous connection first', (tester) async {
    final channels = <FakeWebSocketChannel>[];
    final dataSource = ChatRemoteDataSource(
      tokenStorage: InMemoryTokenStorage(),
      baseUrl: 'http://example.com',
      channelFactory: (uri) {
        final channel = FakeWebSocketChannel();
        channels.add(channel);
        return channel;
      },
    );

    final first = dataSource.connect('1');
    final firstEvents = <String>[];
    final firstSub = first.listen((m) => firstEvents.add(m.body), onDone: () {});
    await tester.pump();
    expect(channels, hasLength(1));

    // Called again without an intervening disconnect() — the old socket
    // must be closed, not left running alongside a second one.
    final second = dataSource.connect('1');
    final secondEvents = <String>[];
    final secondSub = second.listen((m) => secondEvents.add(m.body));
    await tester.pump();

    expect(channels[0].isClosed, isTrue);
    expect(channels, hasLength(2));

    channels[1].emit('{"id":1,"conversation_id":1,"sender_id":2,"body":"hi"}');
    await tester.pump();
    expect(secondEvents, ['hi']);
    expect(firstEvents, isEmpty);

    // Not awaited: cancelling a subscription to an already-closed
    // controller (first's, torn down by the second connect() above) can
    // leave its returned Future waiting on a "done" notification nothing
    // is left to pump forward in a test — fire-and-forget is correct here,
    // same as a widget's dispose() never awaiting a subscription cancel.
    unawaited(firstSub.cancel());
    unawaited(secondSub.cancel());
    dataSource.disconnect();
  });

  testWidgets('a failed connection attempt also backs off and retries', (tester) async {
    var attempt = 0;
    final channels = <FakeWebSocketChannel>[];
    final dataSource = ChatRemoteDataSource(
      tokenStorage: InMemoryTokenStorage(),
      baseUrl: 'http://example.com',
      channelFactory: (uri) {
        attempt++;
        final channel = FakeWebSocketChannel(readyError: attempt == 1 ? Exception('connection refused') : null);
        channels.add(channel);
        return channel;
      },
    );

    final received = <String>[];
    final subscription = dataSource.connect('1').listen((message) => received.add(message.body));
    addTearDown(subscription.cancel);
    await tester.pump();

    expect(channels, hasLength(1)); // the failed attempt

    await tester.pump(const Duration(seconds: 1));

    expect(channels, hasLength(2)); // retried, this time succeeding
    channels[1].emit('{"id":1,"conversation_id":1,"sender_id":2,"body":"connected now"}');
    await tester.pump();
    expect(received, ['connected now']);

    dataSource.disconnect();
  });
}
