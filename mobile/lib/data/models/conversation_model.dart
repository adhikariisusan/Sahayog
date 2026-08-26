import 'package:sahayog_mobile/domain/entities/conversation.dart';

class ConversationModel extends Conversation {
  const ConversationModel({
    required super.id,
    required super.jobId,
    required super.clientId,
    required super.providerId,
  });

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    return ConversationModel(
      id: json['id'].toString(),
      jobId: json['job_id'].toString(),
      clientId: json['client_id'].toString(),
      providerId: json['provider_id'].toString(),
    );
  }
}
