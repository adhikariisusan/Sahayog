import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(coinWalletProvider);
    final rewardsAsync = ref.watch(rewardsProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Rewards')),
      body: SafeArea(
        child: walletAsync.when(
          data: (wallet) => rewardsAsync.when(
            data: (rewards) {
              if (rewards.isEmpty) {
                return const SahayogEmptyState(
                  icon: Icons.card_giftcard_outlined,
                  title: 'No rewards available yet',
                );
              }
              return ListView.separated(
                padding: AppTheme.screenPadding.copyWith(top: 16, bottom: 16),
                itemCount: rewards.length,
                separatorBuilder: (context, index) => const SizedBox(height: 10),
                itemBuilder: (context, index) =>
                    _RewardCard(reward: rewards[index], balance: wallet.balance),
              );
            },
            loading: () => const SahayogLoadingState(),
            error: (error, stackTrace) => SahayogErrorState(
              message: 'Unable to load rewards.',
              onRetry: () => ref.invalidate(rewardsProvider),
            ),
          ),
          loading: () => const SahayogLoadingState(),
          error: (error, stackTrace) => SahayogErrorState(
            message: 'Unable to load your balance.',
            onRetry: () => ref.invalidate(coinWalletProvider),
          ),
        ),
      ),
    );
  }
}

class _RewardCard extends ConsumerStatefulWidget {
  const _RewardCard({required this.reward, required this.balance});

  final Reward reward;
  final int balance;

  @override
  ConsumerState<_RewardCard> createState() => _RewardCardState();
}

class _RewardCardState extends ConsumerState<_RewardCard> {
  bool _isRedeeming = false;

  bool get _canAfford => widget.balance >= widget.reward.cost;

  Future<void> _redeem() async {
    setState(() => _isRedeeming = true);
    try {
      await ref.read(rewardRepositoryProvider).redeem(widget.reward.id);
      ref.invalidate(coinWalletProvider);
      ref.invalidate(coinTransactionsProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Redeemed: ${widget.reward.name}')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to redeem this reward. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isRedeeming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(color: AppColors.surfaceTint, shape: BoxShape.circle),
              child: const Icon(Icons.card_giftcard_outlined, color: AppColors.gold),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.reward.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (widget.reward.description != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      widget.reward.description!,
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    '🪙 ${widget.reward.cost} coins',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.accentBlue),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 96,
              child: SahayogPrimaryButton(
                label: 'Redeem',
                isLoading: _isRedeeming,
                onPressed: _canAfford ? _redeem : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
