import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/chat_message.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/domain/repositories/chat_repository.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';

/// A polished, minimal chat screen for one job's conversation. Loads
/// history over REST, then opens a WebSocket for real-time updates — see
/// ChatRepository.connect and the backend's /ws/conversations endpoint.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, required this.conversation, required this.jobTitle, this.job});

  final Conversation conversation;
  final String jobTitle;

  /// The job this conversation belongs to, when the caller already has it.
  /// Drives the context card — a Sahayog conversation is always *about* a
  /// job, and without it the screen reads as generic messaging.
  final Job? job;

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
  Object? _loadError;

  /// Captured once, while the widget is definitely mounted.
  ///
  /// `dispose` has to close the WebSocket, but touching `ref` there throws
  /// "Using 'ref' when a widget is about to or has been unmounted" — by the
  /// time dispose runs, the element is already detached from the provider
  /// scope. Holding the repository instance means teardown needs no `ref`
  /// at all, which is the fix rather than guarding the symptom.
  late final ChatRepository _chatRepository;

  @override
  void initState() {
    super.initState();
    // Safe here: initState runs while mounted, and this is a read, not a
    // watch, so it creates no subscription that would outlive the widget.
    _chatRepository = ref.read(chatRepositoryProvider);
    _load();
  }

  Future<void> _load() async {
    try {
      final history = await _chatRepository.getMessages(widget.conversation.id);
      if (!mounted) return;
      setState(() {
        _messages.addAll(history);
        _isLoading = false;
      });
      _subscription = _chatRepository.connect(widget.conversation.id).listen((message) {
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
          _loadError = error;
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
      final message =
          await _chatRepository.sendMessage(conversationId: widget.conversation.id, body: body);
      if (!mounted) return;
      setState(() => _messages.add(message));
      _scrollToBottom();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to send message. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  void dispose() {
    // Order matters: drop the listener before closing the socket, so a
    // frame that arrives mid-teardown can't reach a setState on a widget
    // that is already going away.
    _subscription?.cancel();
    _subscription = null;
    _chatRepository.disconnect();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentUserAsync = ref.watch(currentUserProvider);
    final myId = currentUserAsync.value?.id;

    return SahayogScaffold(
      backgroundColor: context.colors.background,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // The backend's Conversation carries no participant name, so the
            // job leads and the subtitle explains what this screen is —
            // rather than inventing a person's name for the header.
            SahayogAppBar(title: widget.jobTitle, subtitle: 'Job conversation'),
            if (widget.job != null) _JobContextCard(job: widget.job!),
            Expanded(
              child: _isLoading
                  ? const SahayogLoadingState()
                  : _loadError != null
                  ? SahayogErrorState.forError(
                      _loadError,
                      fallback: 'Unable to load messages.',
                      onRetry: _load,
                    )
                  : _messages.isEmpty
                  ? const SahayogEmptyState(
                      icon: Icons.chat_bubble_outline,
                      title: 'No messages yet',
                      message: 'Say hello to get started.',
                    )
                  : ListView.builder(
                      controller: _scrollController,
                      padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.md),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        return _MessageBubble(message: message, isMine: message.senderId == myId);
                      },
                    ),
            ),
            Container(
              decoration: BoxDecoration(
                color: context.colors.surface,
                border: Border(top: BorderSide(color: context.colors.borderSoft)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          minLines: 1,
                          maxLines: 4,
                          style: const TextStyle(fontSize: 14.5),
                          decoration: InputDecoration(
                            hintText: 'Type a message...',
                            filled: true,
                            fillColor: context.colors.surfaceSubtle,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xl,
                              vertical: AppSpacing.md,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              borderSide: BorderSide(color: context.colors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              borderSide: BorderSide(color: context.colors.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              borderSide: BorderSide(color: context.colors.primary, width: 1.5),
                            ),
                          ),
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      SizedBox(
                        width: 46,
                        height: 46,
                        child: Material(
                          color: context.colors.primary,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: _isSending ? null : _send,
                            child: const Icon(Icons.send_rounded, color: Colors.white, size: 19),
                          ),
                        ),
                      ),
                    ],
                  ),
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
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMine ? context.colors.primary : context.colors.surface,
          border: isMine ? null : Border.all(color: context.colors.borderSoft),
          boxShadow: isMine ? null : AppShadows.card(context),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppRadius.lg),
            topRight: const Radius.circular(AppRadius.lg),
            bottomLeft: Radius.circular(isMine ? AppRadius.lg : AppRadius.sm),
            bottomRight: Radius.circular(isMine ? AppRadius.sm : AppRadius.lg),
          ),
        ),
        child: Text(
          message.body,
          style: TextStyle(color: isMine ? Colors.white : context.colors.textPrimary, fontSize: 14, height: 1.4),
        ),
      ),
    );
  }
}

/// A compact reminder of what the conversation is about.
///
/// Deliberately small: it anchors the chat to its job without pushing the
/// messages off screen. Uses only fields `Job` actually has — there is no
/// scheduled date on the model, so none is shown.
class _JobContextCard extends StatelessWidget {
  const _JobContextCard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      margin: AppSpacing.page.copyWith(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.md),
      decoration: BoxDecoration(
        color: c.surfaceSubtle,
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: c.borderSoft),
      ),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Text(
                  'Rs. ${job.offeredAmount}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
                if (job.address != null && job.address!.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.md),
                  Icon(Icons.place_outlined, size: 13, color: c.textMuted),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      job.address!,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          SahayogStatusChip(status: job.status, compact: true),
        ],
      ),
    );
  }
}
