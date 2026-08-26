import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/reward_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/reward_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';
import 'package:sahayog_mobile/domain/entities/coin_wallet.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';
import 'package:sahayog_mobile/domain/repositories/reward_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final rewardRemoteDataSourceProvider = Provider<RewardRemoteDataSource>((ref) {
  return RewardRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final rewardRepositoryProvider = Provider<RewardRepository>((ref) {
  return RewardRepositoryImpl(ref.watch(rewardRemoteDataSourceProvider));
});

final coinWalletProvider = FutureProvider<CoinWallet>((ref) {
  return ref.watch(rewardRepositoryProvider).getWallet();
});

final coinTransactionsProvider = FutureProvider<List<CoinTransaction>>((ref) {
  return ref.watch(rewardRepositoryProvider).getTransactions();
});

final rewardsProvider = FutureProvider<List<Reward>>((ref) {
  return ref.watch(rewardRepositoryProvider).getRewards();
});
