import 'package:sahayog_mobile/domain/entities/job_payment.dart';

class JobPaymentModel extends JobPayment {
  const JobPaymentModel({
    required super.id,
    required super.jobId,
    required super.amount,
    super.method,
    super.clientConfirmedAt,
    super.providerConfirmedAt,
    super.externalReference,
  });

  factory JobPaymentModel.fromJson(Map<String, dynamic> json) {
    return JobPaymentModel(
      id: json['id'].toString(),
      jobId: json['job_id'].toString(),
      amount: json['amount'] as String,
      method: json['method'] as String?,
      clientConfirmedAt: json['client_confirmed_at'] == null
          ? null
          : DateTime.parse(json['client_confirmed_at'] as String),
      providerConfirmedAt: json['provider_confirmed_at'] == null
          ? null
          : DateTime.parse(json['provider_confirmed_at'] as String),
      externalReference: json['external_reference'] as String?,
    );
  }
}
