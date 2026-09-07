import 'package:sahayog_mobile/data/models/participant_model.dart';
import 'package:sahayog_mobile/domain/entities/conversation.dart';

class ConversationModel extends Conversation {
  const ConversationModel({
    required super.id,
    required super.jobId,
    required super.clientId,
    required super.providerId,
    super.otherParticipant,
    super.jobTitle,
    super.jobStatus,
    super.agreedAmount,
    super.unreadCount,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    return ConversationModel(
      id: json['id'].toString(),
      jobId: json['job_id'].toString(),
      clientId: json['client_id'].toString(),
      providerId: json['provider_id'].toString(),
      otherParticipant: ParticipantModel.maybeFromJson(json['other_participant']),
      jobTitle: json['job_title'] as String?,
      jobStatus: json['job_status'] as String?,
      agreedAmount: json['agreed_amount'] as String?,
      unreadCount: json['unread_count'] as int? ?? 0,
    );
  }
}
