import 'package:sahayog_mobile/domain/entities/job_payment.dart';

class JobPaymentModel extends JobPayment {
  const JobPaymentModel({
    required super.id,
    required super.jobId,
    required super.amount,
    required super.method,
    super.externalReference,
  });

  factory JobPaymentModel.fromJson(Map<String, dynamic> json) {
    return JobPaymentModel(
      id: json['id'].toString(),
      jobId: json['job_id'].toString(),
      amount: json['amount'] as String,
      method: json['method'] as String,
      externalReference: json['external_reference'] as String?,
    );
  }
}
