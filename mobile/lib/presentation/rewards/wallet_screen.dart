import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';
import 'package:sahayog_mobile/presentation/rewards/rewards_screen.dart';

/// Sahayog Coins are an internal reward/points system — never real money,
/// never withdrawable. This screen shows the balance and full ledger
/// (CoinTransaction history), never a value the app itself invented.
class WalletScreen extends ConsumerWidget {
  const WalletScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final walletAsync = ref.watch(coinWalletProvider);
    final transactionsAsync = ref.watch(coinTransactionsProvider);

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SahayogAppBar(title: 'Sahayog Coins'),
            Expanded(
              child: ListView(
                padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xxl),
                children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: context.colors.brandGradient,
                      ),
                      borderRadius: BorderRadius.circular(AppRadius.xl),
                      boxShadow: AppShadows.card(context),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'Your balance',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12.5),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        walletAsync.when(
                          data: (wallet) => Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.monetization_on_rounded, color: context.colors.coin, size: 28),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                '${wallet.balance}',
                                style: const TextStyle(
                                  fontSize: 34,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.5,
                                ),
                              ),
                            ],
                          ),
                          loading: () => const SizedBox(
                            height: 42,
                            child: Center(
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              ),
                            ),
                          ),
                          error: (error, stackTrace) =>
                              const Text('—', style: TextStyle(fontSize: 34, color: Colors.white)),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Earned by completing jobs. Not real money.',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11.5),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        SizedBox(
                          width: double.infinity,
                          child: SahayogSecondaryButton(
                            label: 'View Rewards',
                            compact: true,
                            onPressed: () =>
                                Navigator.of(context)
                                    .push(MaterialPageRoute(builder: (_) => const RewardsScreen())),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  Text('History', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  transactionsAsync.when(
                    data: (transactions) {
                      if (transactions.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: SahayogEmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: 'No activity yet',
                            message: 'Start completing jobs to earn Sahayog Coins.',
                          ),
                        );
                      }
                      return Column(
                        children: [
                          for (final transaction in transactions) _TransactionTile(transaction: transaction),
                        ],
                      );
                    },
                    loading: () => const SahayogLoadingState(),
                    error: (error, stackTrace) => SahayogErrorState.forError(
                      error,
                      fallback: 'Unable to load your coin history.',
                      onRetry: () => ref.invalidate(coinTransactionsProvider),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction});

  final CoinTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final isCredit = transaction.amount > 0;
    final color = isCredit ? context.colors.success : context.colors.error;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppSurface(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.11), borderRadius: AppRadius.smAll),
              child: Icon(
                isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                color: color,
                size: 16,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: Text(transaction.description, style: Theme.of(context).textTheme.bodyLarge)),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '${isCredit ? '+' : ''}${transaction.amount}',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
