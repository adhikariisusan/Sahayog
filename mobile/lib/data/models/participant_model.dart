import 'package:sahayog_mobile/domain/entities/participant.dart';

class ParticipantModel extends Participant {
  const ParticipantModel({
    required super.id,
    required super.fullName,
    required super.role,
    super.avatarUrl,
    super.ratingAvg,
    super.ratingCount,
  });

  factory ParticipantModel.fromJson(Map<String, dynamic> json) {
    return ParticipantModel(
      id: json['id'].toString(),
      fullName: json['full_name'] as String,
      role: json['role'] as String,
      avatarUrl: json['avatar_url'] as String?,
      ratingAvg: (json['rating_avg'] as num?)?.toDouble(),
      ratingCount: json['rating_count'] as int? ?? 0,
    );
  }

  static ParticipantModel? maybeFromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    return ParticipantModel.fromJson(json);
  }
}
