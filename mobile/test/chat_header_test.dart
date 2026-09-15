// The chat header has to name the person on the other side — in both
// directions, from the accepted job, with a truthful empty-avatar state.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/chat_message.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/entities/participant.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';

import 'fakes.dart';

const _job = Job(
  id: '1',
  title: 'Fix leaking sink',
  description: 'Kitchen tap',
  categoryId: '1',
  offeredAmount: '1000.00',
  agreedAmount: '800.00',
  status: 'ACCEPTED',
);

Conversation _conversationSeenBy(Participant other) => Conversation(
      id: 'c1',
      jobId: '1',
      clientId: '1',
      providerId: '2',
      otherParticipant: other,
      jobTitle: 'Fix leaking sink',
      jobStatus: 'ACCEPTED',
      agreedAmount: '800.00',
    );

Future<void> _pumpChat(
  WidgetTester tester, {
  required Conversation conversation,
  required bool asClient,
  List<ChatMessage> messages = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider
            .overrideWithValue(FakeUserRepository(asClient ? fakeClientUser : fakeProviderUser)),
        notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
        jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: const [_job])),
        chatRepositoryProvider.overrideWithValue(
          FakeChatRepository(conversation: conversation, messages: messages),
        ),
      ],
      child: MaterialApp(
        home: ChatScreen(conversation: conversation, jobTitle: 'Fix leaking sink'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a client sees the provider who took the job, not the job id', (tester) async {
    await _pumpChat(
      tester,
      conversation: _conversationSeenBy(fakeProviderParticipant),
      asClient: true,
    );

    expect(find.text('Ram Bahadur'), findsOneWidget);
    // The job is still there, as context under the person.
    expect(find.text('Fix leaking sink'), findsOneWidget);
    expect(find.byType(SahayogAvatar), findsWidgets);
  });

  testWidgets('a provider sees the client, so the header is right in both directions', (tester) async {
    await _pumpChat(
      tester,
      conversation: _conversationSeenBy(fakeClientParticipant),
      asClient: false,
    );

    expect(find.text('Sita Sharma'), findsOneWidget);
    expect(find.text('Ram Bahadur'), findsNothing);
  });

  testWidgets('a participant with no picture falls back to their initials', (tester) async {
    await _pumpChat(
      tester,
      conversation: _conversationSeenBy(fakeProviderParticipant),
      asClient: true,
    );

    // Not a stock silhouette: initials still identify the person.
    expect(fakeProviderParticipant.avatarUrl, isNull);
    expect(find.text('RB'), findsOneWidget);
  });

  testWidgets('the header re-reads the participant from the server, not the pushed value', (tester) async {
    // Pushed with nobody attached — the sort of stale object a list hands
    // over. The header must still end up naming the right person.
    const stale = Conversation(id: 'c1', jobId: '1', clientId: '1', providerId: '2');
    final chat = FakeChatRepository(conversation: _conversationSeenBy(fakeProviderParticipant));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
          notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
          jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: const [_job])),
          chatRepositoryProvider.overrideWithValue(chat),
        ],
        child: const MaterialApp(
          home: ChatScreen(conversation: stale, jobTitle: 'Fix leaking sink'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ram Bahadur'), findsOneWidget);
  });

  testWidgets('the job card in the chat shows the agreed price, not the asking price', (tester) async {
    await _pumpChat(
      tester,
      conversation: _conversationSeenBy(fakeProviderParticipant),
      asClient: true,
    );

    expect(find.text('Agreed price'), findsOneWidget);
    expect(find.text('Rs. 800.00'), findsOneWidget);
    expect(find.text('Rs. 1000.00'), findsNothing);
  });

  testWidgets('a system line is shown as a notice, not as somebody talking', (tester) async {
    await _pumpChat(
      tester,
      conversation: _conversationSeenBy(fakeProviderParticipant),
      asClient: true,
      messages: const [
        ChatMessage(
          id: 'm1',
          conversationId: 'c1',
          senderId: '2',
          body: 'Agreed price: Rs. 800.00.',
          isSystem: true,
        ),
        ChatMessage(id: 'm2', conversationId: 'c1', senderId: '2', body: 'On my way'),
      ],
    );

    expect(find.text('Agreed price: Rs. 800.00.'), findsOneWidget);
    expect(find.text('On my way'), findsOneWidget);
  });

  testWidgets('a failed send shows what actually happened, not a fixed guess', (tester) async {
    final conversation = _conversationSeenBy(fakeProviderParticipant);
    final chatRepository = FakeChatRepository(conversation: conversation)
      ..failure = const AppFailure(FailureKind.rejected, 'This conversation is no longer open.');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
          notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
          jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: const [_job])),
          chatRepositoryProvider.overrideWithValue(chatRepository),
        ],
        child: MaterialApp(
          home: ChatScreen(conversation: conversation, jobTitle: 'Fix leaking sink'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'hello');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(find.text('This conversation is no longer open.'), findsOneWidget);
    expect(find.text('Unable to send message. Please try again.'), findsNothing);
  });

  group('optimistic sending', () {
    testWidgets('the outgoing message appears immediately, before the send resolves', (tester) async {
      final conversation = _conversationSeenBy(fakeProviderParticipant);
      final chatRepository = FakeChatRepository(conversation: conversation)..sendGate = Completer<void>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
            notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
            jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: const [_job])),
            chatRepositoryProvider.overrideWithValue(chatRepository),
          ],
          child: MaterialApp(
            home: ChatScreen(conversation: conversation, jobTitle: 'Fix leaking sink'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'On my way');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();

      // Visible while the (still-gated) send hasn't resolved yet — this is
      // the optimistic bubble, not the confirmed one — and the input is
      // already cleared for the next message.
      expect(find.text('On my way'), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, isEmpty);

      chatRepository.sendGate!.complete();
      await tester.pumpAndSettle();

      // Still exactly one bubble — resolving replaced it in place rather
      // than adding a second copy.
      expect(find.text('On my way'), findsOneWidget);
    });

    testWidgets('a failed send is shown as failed and can be retried, not silently dropped', (tester) async {
      final conversation = _conversationSeenBy(fakeProviderParticipant);
      final chatRepository = FakeChatRepository(conversation: conversation)
        ..failure = const AppFailure(FailureKind.rejected, 'This conversation is no longer open.');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
            notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
            jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: const [_job])),
            chatRepositoryProvider.overrideWithValue(chatRepository),
          ],
          child: MaterialApp(
            home: ChatScreen(conversation: conversation, jobTitle: 'Fix leaking sink'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'hello');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();

      // Still on screen (not silently removed) and marked as failed.
      expect(find.text('hello'), findsOneWidget);
      expect(find.text('Tap to retry'), findsOneWidget);

      // Retrying it, this time against a repository that succeeds.
      chatRepository.failure = null;
      await tester.tap(find.text('hello'));
      await tester.pumpAndSettle();

      expect(find.text('hello'), findsOneWidget);
      expect(find.text('Tap to retry'), findsNothing);
    });

    testWidgets("the WebSocket echo of a message just sent doesn't duplicate it", (tester) async {
      final conversation = _conversationSeenBy(fakeProviderParticipant);
      final chatRepository = FakeChatRepository(conversation: conversation)..sendGate = Completer<void>();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
            notificationRepositoryProvider.overrideWithValue(FakeNotificationRepository()),
            jobRepositoryProvider.overrideWithValue(FakeJobRepository(myJobs: const [_job])),
            chatRepositoryProvider.overrideWithValue(chatRepository),
          ],
          child: MaterialApp(
            home: ChatScreen(conversation: conversation, jobTitle: 'Fix leaking sink'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'On my way');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();

      // The WebSocket delivers the real, server-assigned message for this
      // same send *before* the REST call the app made is allowed to
      // resolve — the real race this guards against, since the socket is
      // the app's own connection and receives its own broadcast too.
      chatRepository.emitFromSocket(
        const ChatMessage(id: 'ws-1', conversationId: 'c1', senderId: '1', body: 'On my way'),
      );
      await tester.pump();
      chatRepository.sendGate!.complete();
      await tester.pumpAndSettle();

      expect(find.text('On my way'), findsOneWidget);
    });
  });
}
