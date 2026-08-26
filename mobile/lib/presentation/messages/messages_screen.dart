import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_screen.dart';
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

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Messages')),
      body: SafeArea(
        child: conversationsAsync.when(
          data: (conversations) => jobsAsync.when(
            data: (jobs) {
              if (conversations.isEmpty) {
                return const SahayogEmptyState(
                  icon: Icons.chat_bubble_outline,
                  title: 'No conversations yet',
                  message: 'Conversations with clients and providers will appear here.',
                );
              }
              final jobsById = {for (final job in jobs) job.id: job};
              return ListView.separated(
                padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 12),
                itemCount: conversations.length,
                separatorBuilder: (context, index) => const Divider(height: 1, color: AppColors.border),
                itemBuilder: (context, index) {
                  final conversation = conversations[index];
                  final job = jobsById[conversation.jobId];
                  final title = job?.title ?? 'Job #${conversation.jobId}';
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: AppColors.surfaceTint,
                      child: Icon(Icons.person_outline, color: AppColors.accentBlue),
                    ),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: const Text('Tap to view conversation', style: TextStyle(fontSize: 12.5)),
                    trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                    onTap: () => _openChat(context, conversation, title),
                  );
                },
              );
            },
            loading: () => const SahayogLoadingState(),
            error: (error, stackTrace) => const SahayogErrorState(message: 'Unable to load conversations.'),
          ),
          loading: () => const SahayogLoadingState(),
          error: (error, stackTrace) => SahayogErrorState(
            message: 'Unable to load conversations.',
            onRetry: () => ref.invalidate(myConversationsProvider),
          ),
        ),
      ),
    );
  }

  void _openChat(BuildContext context, Conversation conversation, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChatScreen(conversation: conversation, jobTitle: title)),
    );
  }
}
