import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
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
                        padding: AppSpacing.page.copyWith(
                          top: AppSpacing.sm,
                          bottom: AppSpacing.navBarClearance(context),
                        ),
                        itemCount: conversations.length,
                        separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) {
                          final conversation = conversations[index];
                          final job = jobsById[conversation.jobId];
                          final title = job?.title ?? 'Job #${conversation.jobId}';
                          return RepaintBoundary(
                            child: _ConversationCard(
                              title: title,
                              onTap: () => _openChat(context, conversation, title),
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

  void _openChat(BuildContext context, Conversation conversation, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatScreen(conversation: conversation, jobTitle: title),
      ),
    );
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: AppColors.surfaceTint, borderRadius: AppRadius.mdAll),
            child: const Icon(Icons.person_outline_rounded, color: AppColors.accentBlue, size: 21),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text('Tap to view conversation', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted, size: 20),
        ],
      ),
    );
  }
}
