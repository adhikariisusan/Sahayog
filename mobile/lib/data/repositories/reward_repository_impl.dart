import 'package:sahayog_mobile/data/datasources/reward_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';
import 'package:sahayog_mobile/domain/entities/coin_wallet.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';
import 'package:sahayog_mobile/domain/repositories/reward_repository.dart';

class RewardRepositoryImpl implements RewardRepository {
  RewardRepositoryImpl(this._remoteDataSource);

  final RewardRemoteDataSource _remoteDataSource;

  @override
  Future<CoinWallet> getWallet() => _remoteDataSource.fetchWallet();

  @override
  Future<List<CoinTransaction>> getTransactions() => _remoteDataSource.fetchTransactions();

  @override
  Future<List<Reward>> getRewards() => _remoteDataSource.fetchRewards();

  @override
  Future<CoinTransaction> redeem(String rewardId) => _remoteDataSource.redeem(rewardId);
}
