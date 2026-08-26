import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';
import 'package:sahayog_mobile/domain/entities/coin_wallet.dart';
import 'package:sahayog_mobile/domain/entities/reward.dart';

abstract class RewardRepository {
  Future<CoinWallet> getWallet();

  Future<List<CoinTransaction>> getTransactions();

  Future<List<Reward>> getRewards();

  Future<CoinTransaction> redeem(String rewardId);
}
