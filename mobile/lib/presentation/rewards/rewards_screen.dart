import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';

class RewardsScreen extends ConsumerWidget {
  const RewardsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(coinWalletProvider);
    final rewardsAsync = ref.watch(rewardsProvider);

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(title: 'Rewards', subtitle: 'Spend your Sahayog Coins'),
            Expanded(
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
                      padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xxl),
                      itemCount: rewards.length,
                      separatorBuilder: (context, index) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          _RewardCard(reward: rewards[index], balance: wallet.balance),
                    );
                  },
                  loading: () => const SahayogLoadingState(),
                  error: (error, stackTrace) => SahayogErrorState.forError(
                    error,
                    fallback: 'Unable to load rewards.',
                    onRetry: () => ref.invalidate(rewardsProvider),
                  ),
                ),
                loading: () => const SahayogLoadingState(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load your balance.',
                  onRetry: () => ref.invalidate(coinWalletProvider),
                ),
              ),
            ),
          ],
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
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Redeemed: ${widget.reward.name}')));
      }
    } catch (error) {
      if (mounted) {
        // A redeem can genuinely fail for a specific, actionable reason
        // (not enough coins) — showing a fixed "try again" hides exactly
        // the thing the person needs to know.
        final message =
            error is AppFailure ? error.message : 'Unable to redeem this reward. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isRedeeming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.colors.coin.withValues(alpha: 0.13),
                  borderRadius: AppRadius.mdAll,
                ),
                child: Icon(Icons.card_giftcard_outlined, color: context.colors.coin, size: 21),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.reward.name, style: Theme.of(context).textTheme.titleSmall),
                    if (widget.reward.description != null) ...[
                      const SizedBox(height: 2),
                      Text(widget.reward.description!, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Divider(height: 1, color: context.colors.borderSoft),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Icon(Icons.monetization_on_rounded, size: 17, color: context.colors.coin),
              const SizedBox(width: 5),
              Text('${widget.reward.cost} coins', style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              SizedBox(
                width: 120,
                child: SahayogPrimaryButton(
                  label: 'Redeem',
                  compact: true,
                  isLoading: _isRedeeming,
                  // Kept visible but disabled when unaffordable, so the
                  // reward still reads as something you can work towards.
                  onPressed: _canAfford ? _redeem : null,
                ),
              ),
            ],
          ),
          if (!_canAfford) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'You need ${widget.reward.cost - widget.balance} more coins for this reward.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
