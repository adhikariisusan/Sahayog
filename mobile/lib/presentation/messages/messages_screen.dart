import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';

/// The conversation list — one entry per job that has an accepted provider.
///
/// Every row is now a person: their picture, their name, and what the
/// conversation is about. The backend resolves who that is from the accepted
/// job, so a row can't show the wrong party, and the list no longer needs to
/// cross-reference a separate jobs request to say anything useful.
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversationsAsync = ref.watch(myConversationsProvider);
    final isRoot = !Navigator.of(context).canPop();

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SahayogAppBar(title: 'Messages', subtitle: 'Your job conversations', showBack: !isRoot),
            Expanded(
              child: conversationsAsync.when(
                data: (conversations) {
                  if (conversations.isEmpty) {
                    return const SahayogEmptyState(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'No conversations yet',
                      message: 'Once a job is accepted, you can message each other here.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async => ref.invalidate(myConversationsProvider),
                    child: ListView.separated(
                      padding: EdgeInsets.only(
                        top: AppSpacing.sm,
                        bottom: AppSpacing.navBarClearance(context),
                      ),
                      itemCount: conversations.length,
                      separatorBuilder: (context, index) => Padding(
                        padding: const EdgeInsets.only(left: 78),
                        child: Divider(height: 1, color: context.colors.borderSoft),
                      ),
                      itemBuilder: (context, index) => RepaintBoundary(
                        child: _ConversationRow(
                          conversation: conversations[index],
                          onTap: () => _openChat(context, ref, conversations[index]),
                        ),
                      ),
                    ),
                  );
                },
                loading: () => const SahayogListSkeleton(itemCount: 3),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load conversations.',
                  onRetry: () => ref.invalidate(myConversationsProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openChat(BuildContext context, WidgetRef ref, Conversation conversation) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          conversation: conversation,
          jobTitle: conversation.jobTitle ?? 'Job #${conversation.jobId}',
        ),
      ),
    );
    // Coming back from a thread, its unread count has changed server-side.
    ref.invalidate(myConversationsProvider);
  }
}

/// One inbox row: who it's with, what job, and whether anything is waiting.
///
/// A flat row with a divider rather than a floating card — an inbox is a
/// list, and a page of identical elevated cards both wastes vertical space
/// and flattens the read/unread hierarchy that actually matters here.
class _ConversationRow extends StatelessWidget {
  const _ConversationRow({required this.conversation, required this.onTap});

  final Conversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final person = conversation.otherParticipant;
    final title = person?.fullName ?? conversation.jobTitle ?? 'Job #${conversation.jobId}';
    final amount = conversation.agreedAmount;
    final subtitle = [
      if (conversation.jobTitle != null) conversation.jobTitle!,
      if (amount != null) 'Agreed Rs. $amount',
    ].join(' · ');

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Row(
            children: [
              person == null
                  ? const SahayogAvatar.loading(size: 46)
                  : SahayogAvatar(participant: person, size: 46),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight:
                                conversation.hasUnread ? FontWeight.w700 : FontWeight.w600,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (conversation.jobStatus != null)
                    SahayogStatusChip(status: conversation.jobStatus!, compact: true)
                  else
                    Icon(Icons.chevron_right_rounded, color: c.textMuted, size: 20),
                  // A real count of messages this person hasn't read, from
                  // the server — not a decoration.
                  if (conversation.hasUnread) ...[
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      constraints: const BoxConstraints(minWidth: 18),
                      decoration: BoxDecoration(
                        color: c.primary,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        '${conversation.unreadCount}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: c.onPrimary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
