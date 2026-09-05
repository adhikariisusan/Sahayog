import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_status_chip.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';

/// Real conversation list — one entry per job that has reached ACCEPTED
/// (chat only ever exists for a legitimate accepted-job relationship, see
/// the backend's bid_service.accept_bid).
class MessagesScreen extends ConsumerWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversationsAsync = ref.watch(myConversationsProvider);
    final jobsAsync = ref.watch(jobsProvider);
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
                data: (conversations) => jobsAsync.when(
                  data: (jobs) {
                    if (conversations.isEmpty) {
                      return const SahayogEmptyState(
                        icon: Icons.chat_bubble_outline_rounded,
                        title: 'No conversations yet',
                        message: 'Once a job is accepted, you can message each other here.',
                      );
                    }
                    final jobsById = {for (final job in jobs) job.id: job};
                    return RefreshIndicator(
                      onRefresh: () async {
                        ref.invalidate(myConversationsProvider);
                        ref.invalidate(jobsProvider);
                      },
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
                        itemBuilder: (context, index) {
                          final conversation = conversations[index];
                          final job = jobsById[conversation.jobId];
                          final title = job?.title ?? 'Job #${conversation.jobId}';
                          return RepaintBoundary(
                            child: _ConversationRow(
                              title: title,
                              subtitle: job == null
                                  ? 'Tap to view conversation'
                                  : 'Rs. ${job.offeredAmount}',
                              status: job?.status,
                              onTap: () => _openChat(context, conversation, title, job),
                            ),
                          );
                        },
                      ),
                    );
                  },
                  loading: () => const SahayogListSkeleton(itemCount: 3),
                  error: (error, stackTrace) =>
                      SahayogErrorState.forError(error, fallback: 'Unable to load conversations.'),
                ),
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

  void _openChat(BuildContext context, Conversation conversation, String title, Job? job) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(conversation: conversation, jobTitle: title, job: job),
      ),
    );
  }
}

/// One inbox row.
///
/// A flat row with a divider rather than a floating card: an inbox is a list,
/// and a page of identical elevated cards both wastes vertical space and
/// flattens the read/unread hierarchy that actually matters here.
///
/// The backend's [Conversation] carries no last-message preview, timestamp or
/// unread count, so this shows what genuinely exists — the job and its live
/// status — rather than inventing a message preview to fill the row.
class _ConversationRow extends StatelessWidget {
  const _ConversationRow({
    required this.title,
    required this.subtitle,
    required this.status,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String? status;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
                child: Icon(Icons.person_outline_rounded, color: c.primary, size: 22),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              if (status != null)
                SahayogStatusChip(status: status!, compact: true)
              else
                Icon(Icons.chevron_right_rounded, color: c.textMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
