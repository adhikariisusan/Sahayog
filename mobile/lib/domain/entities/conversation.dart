import 'package:sahayog_mobile/domain/entities/participant.dart';

class Conversation {
  const Conversation({
    required this.id,
    required this.jobId,
    required this.clientId,
    required this.providerId,
    this.otherParticipant,
    this.jobTitle,
    this.jobStatus,
    this.agreedAmount,
    this.unreadCount = 0,
  });

  final String id;
  final String jobId;
  final String clientId;
  final String providerId;

  /// The person on the other side, resolved by the backend from the accepted
  /// job — so it is right in both directions (a client sees the provider who
  /// took the job, a provider sees the client) and no screen has to work out
  /// who it is talking to.
  final Participant? otherParticipant;

  final String? jobTitle;
  final String? jobStatus;

  /// The price that was actually agreed for this job.
  final String? agreedAmount;

  final int unreadCount;

  bool get hasUnread => unreadCount > 0;
}
