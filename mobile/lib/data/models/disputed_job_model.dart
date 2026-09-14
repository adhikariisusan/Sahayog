import 'package:sahayog_mobile/data/models/participant_model.dart';
import 'package:sahayog_mobile/domain/entities/disputed_job.dart';

class DisputedJobModel extends DisputedJob {
  const DisputedJobModel({
    required super.id,
    required super.title,
    required super.description,
    required super.offeredAmount,
    super.agreedAmount,
    super.client,
    super.acceptedProvider,
    super.createdAt,
  });

  factory DisputedJobModel.fromJson(Map<String, dynamic> json) {
    return DisputedJobModel(
      id: json['id'].toString(),
      title: json['title'] as String,
      description: json['description'] as String,
      offeredAmount: json['offered_amount'] as String,
      agreedAmount: json['agreed_amount'] as String?,
      client: ParticipantModel.maybeFromJson(json['client']),
      acceptedProvider: ParticipantModel.maybeFromJson(json['accepted_provider']),
      createdAt: json['created_at'] == null ? null : DateTime.parse(json['created_at'] as String),
    );
  }
}
