import 'package:sahayog_mobile/domain/entities/bid.dart';

class BidModel extends Bid {
  const BidModel({
    required super.id,
    required super.jobId,
    required super.providerId,
    required super.amount,
    required super.status,
  });

  factory BidModel.fromJson(Map<String, dynamic> json) {
    return BidModel(
      id: json['id'].toString(),
      jobId: json['job_id'].toString(),
      providerId: json['provider_id'].toString(),
      amount: json['amount'] as String,
      status: json['status'] as String,
    );
  }
}
