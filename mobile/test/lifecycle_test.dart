// Guards the lifecycle bugs that made the app look like it had logged the
// user out: a Riverpod `ref` touched after unmount, and an auth gate that
// treated any transient error as "signed out".
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/chat_message.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/domain/repositories/chat_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_gate.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/client/client_shell.dart';

import 'fakes.dart';

const _conversation = Conversation(id: 'c1', jobId: '1', clientId: '1', providerId: '2');

class _FakeChatRepository implements ChatRepository {
  bool disconnected = false;
  final _controller = StreamController<ChatMessage>.broadcast();

  @override
  Future<List<ChatMessage>> getMessages(String conversationId) async => const [];

  @override
  Stream<ChatMessage> connect(String conversationId) => _controller.stream;

  @override
  void disconnect() => disconnected = true;

  @override
  Future<ChatMessage> sendMessage({required String conversationId, required String body}) async =>
      ChatMessage(id: 'm1', conversationId: conversationId, senderId: 'u1', body: body);

  @override
  Future<List<Conversation>> getMyConversations() async => const [];

  @override
  Future<Conversation?> getConversationForJob(String jobId) async => _conversation;

  @override
  Future<Conversation> getConversation(String conversationId) async => _conversation;
}

void main() {
  testWidgets('leaving chat tears down cleanly without touching ref after unmount', (tester) async {
    final chat = _FakeChatRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRepositoryProvider.overrideWithValue(chat),
          userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
        ],
        child: const MaterialApp(
          home: ChatScreen(conversation: _conversation, jobTitle: 'Cooking'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Replacing the whole tree unmounts ChatScreen and runs dispose. Before
    // the fix this threw "Using 'ref' when a widget is about to or has been
    // unmounted", which surfaced as a red screen on back-navigation.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(chat.disconnected, isTrue, reason: 'the socket must still be closed on teardown');
  });

  testWidgets('a transient session-check failure does not dump the user on the login screen',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => throw const AppFailure.offline()),
          userRepositoryProvider.overrideWithValue(FakeUserRepository(fakeClientUser)),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsNothing, reason: 'offline is not the same as logged out');
    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.text('Try Again'), findsOneWidget);
  });

  testWidgets('a transient profile failure keeps the session too', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isLoggedInProvider.overrideWith((ref) async => true),
          userRepositoryProvider.overrideWithValue(FailingUserRepository()),
        ],
        child: const MaterialApp(home: AuthGate()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AuthScreen), findsNothing);
    expect(find.byType(ClientShell), findsNothing);
    expect(find.text('Try Again'), findsOneWidget);
  });
}
