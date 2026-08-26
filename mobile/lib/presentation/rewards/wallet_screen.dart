import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';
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

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Sahayog Coins')),
      body: SafeArea(
        child: ListView(
          padding: AppTheme.screenPadding.copyWith(top: 16, bottom: 16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.surfaceTint, borderRadius: BorderRadius.circular(20)),
              child: Column(
                children: [
                  const Text('Your Balance', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                  const SizedBox(height: 8),
                  walletAsync.when(
                    data: (wallet) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('🪙', style: TextStyle(fontSize: 26)),
                        const SizedBox(width: 8),
                        Text(
                          '${wallet.balance}',
                          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.primaryBlue),
                        ),
                      ],
                    ),
                    loading: () => const SizedBox(height: 40, child: SahayogLoadingState()),
                    error: (error, stackTrace) => const Text('—'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () =>
                          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RewardsScreen())),
                      child: const Text('View Rewards'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text('History', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 10),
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
              error: (error, stackTrace) => SahayogErrorState(
                message: 'Unable to load your coin history.',
                onRetry: () => ref.invalidate(coinTransactionsProvider),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(
            isCredit ? Icons.add_circle_outline : Icons.remove_circle_outline,
            color: isCredit ? const Color(0xFF2E9E5B) : AppColors.error,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(transaction.description, style: const TextStyle(fontSize: 13.5))),
          Text(
            '${isCredit ? '+' : ''}${transaction.amount}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isCredit ? const Color(0xFF2E9E5B) : AppColors.error,
            ),
          ),
        ],
      ),
    );
  }
}
