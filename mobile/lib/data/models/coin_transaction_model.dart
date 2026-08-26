import 'package:sahayog_mobile/domain/entities/coin_transaction.dart';

class CoinTransactionModel extends CoinTransaction {
  const CoinTransactionModel({
    required super.id,
    required super.amount,
    required super.type,
    required super.description,
    super.referenceType,
    super.referenceId,
  });

  factory CoinTransactionModel.fromJson(Map<String, dynamic> json) {
    return CoinTransactionModel(
      id: json['id'].toString(),
      amount: json['amount'] as int,
      type: json['type'] as String,
      referenceType: json['reference_type'] as String?,
      referenceId: json['reference_id']?.toString(),
      description: json['description'] as String,
    );
  }
}
