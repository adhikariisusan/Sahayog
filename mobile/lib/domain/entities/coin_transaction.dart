class CoinTransaction {
  const CoinTransaction({
    required this.id,
    required this.amount,
    required this.type,
    required this.description,
    this.referenceType,
    this.referenceId,
  });

  final String id;

  /// Signed: positive for a credit (e.g. job completed), negative for a
  /// debit (e.g. reward redemption).
  final int amount;

  /// Raw backend value ("JOB_COMPLETED", "REWARD_REDEMPTION").
  final String type;
  final String? referenceType;
  final String? referenceId;
  final String description;
}
