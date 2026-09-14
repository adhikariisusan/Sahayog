import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';
import 'package:sahayog_mobile/presentation/rewards/rewards_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/wallet_screen.dart';

import 'fakes.dart';

const _reward = Reward(id: '1', name: 'Priority Job Alerts', cost: 50, isActive: true);

void main() {
  testWidgets('WalletScreen shows the real balance, not a hardcoded value', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rewardRepositoryProvider.overrideWithValue(FakeRewardRepository(balance: 120))],
        child: const MaterialApp(home: WalletScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('120'), findsOneWidget);
  });

  testWidgets('WalletScreen shows an empty-history state when there are no transactions', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rewardRepositoryProvider.overrideWithValue(FakeRewardRepository(balance: 0))],
        child: const MaterialApp(home: WalletScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No activity yet'), findsOneWidget);
  });

  testWidgets('redeeming with sufficient balance succeeds and updates the balance', (
    WidgetTester tester,
  ) async {
    final fakeRepository = FakeRewardRepository(balance: 50, rewards: const [_reward]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rewardRepositoryProvider.overrideWithValue(fakeRepository)],
        child: const MaterialApp(home: RewardsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Redeem'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Redeemed: Priority Job Alerts'), findsOneWidget);
    expect(fakeRepository.balance, 0);
  });

  testWidgets('the redeem button is disabled when the balance is insufficient', (WidgetTester tester) async {
    final fakeRepository = FakeRewardRepository(balance: 10, rewards: const [_reward]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rewardRepositoryProvider.overrideWithValue(fakeRepository)],
        child: const MaterialApp(home: RewardsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Redeem'));
    expect(button.onPressed, isNull);
  });

  testWidgets('a failed redeem shows what actually happened, not a fixed guess', (
    WidgetTester tester,
  ) async {
    final fakeRepository = FakeRewardRepository(balance: 50, rewards: const [_reward])
      ..failure = const AppFailure(FailureKind.rejected, 'This reward is no longer available.');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rewardRepositoryProvider.overrideWithValue(fakeRepository)],
        child: const MaterialApp(home: RewardsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Redeem'));
    await tester.pumpAndSettle();

    expect(find.text('This reward is no longer available.'), findsOneWidget);
    expect(find.text('Unable to redeem this reward. Please try again.'), findsNothing);
  });
}
