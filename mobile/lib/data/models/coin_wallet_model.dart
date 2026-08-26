import 'package:sahayog_mobile/domain/entities/coin_wallet.dart';

class CoinWalletModel extends CoinWallet {
  const CoinWalletModel({required super.balance});

  factory CoinWalletModel.fromJson(Map<String, dynamic> json) {
    return CoinWalletModel(balance: json['balance'] as int);
  }
}
