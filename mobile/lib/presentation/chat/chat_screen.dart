import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/chat_message.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';

/// A polished, minimal chat screen for one job's conversation. Loads
/// history over REST, then opens a WebSocket for real-time updates — see
/// ChatRepository.connect and the backend's /ws/conversations endpoint.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversation, required this.jobTitle});

  final Conversation conversation;
  final String jobTitle;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  StreamSubscription<ChatMessage>? _subscription;
  bool _isLoading = true;
  bool _isSending = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final history = await ref.read(chatRepositoryProvider).getMessages(widget.conversation.id);
      if (!mounted) return;
      setState(() {
        _messages.addAll(history);
        _isLoading = false;
      });
      _subscription = ref
          .read(chatRepositoryProvider)
          .connect(widget.conversation.id)
          .listen((message) {
            if (!mounted) return;
            // The REST send already adds our own message locally — avoid
            // showing it twice when the WS broadcast for it arrives back.
            if (_messages.any((m) => m.id == message.id)) return;
            setState(() => _messages.add(message));
            _scrollToBottom();
          });
      _scrollToBottom();
    } catch (error) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Unable to load messages.';
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _send() async {
    final body = _messageController.text.trim();
    if (body.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    _messageController.clear();
    try {
      final message = await ref
          .read(chatRepositoryProvider)
          .sendMessage(conversationId: widget.conversation.id, body: body);
      if (!mounted) return;
      setState(() => _messages.add(message));
      _scrollToBottom();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to send message. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    ref.read(chatRepositoryProvider).disconnect();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserAsync = ref.watch(currentUserProvider);
    final myId = currentUserAsync.value?.id;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(widget.jobTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _isLoading
                  ? const SahayogLoadingState()
                  : _errorMessage != null
                  ? SahayogErrorState(message: _errorMessage!, onRetry: _load)
                  : _messages.isEmpty
                  ? const SahayogEmptyState(
                      icon: Icons.chat_bubble_outline,
                      title: 'No messages yet',
                      message: 'Say hello to get started.',
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 12),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        return _MessageBubble(message: message, isMine: message.senderId == myId);
                      },
                    ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        decoration: const InputDecoration(hintText: 'Type a message...'),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _isSending ? null : _send,
                      icon: const Icon(Icons.send),
                      style: IconButton.styleFrom(backgroundColor: AppColors.accentBlue),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message, required this.isMine});

  final ChatMessage message;
  final bool isMine;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
        decoration: BoxDecoration(
          color: isMine ? AppColors.accentBlue : AppColors.fieldFill,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMine ? 16 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 16),
          ),
        ),
        child: Text(
          message.body,
          style: TextStyle(color: isMine ? Colors.white : AppColors.textPrimary, fontSize: 14),
        ),
      ),
    );
  }
}
