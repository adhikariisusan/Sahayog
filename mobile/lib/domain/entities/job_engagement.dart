import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/entities/job.dart';

/// What stage one of a provider's jobs is at, as the backend computes it.
///
/// The stage is decided server-side from the real bid and job state, so the
/// app never has to infer "am I hired?" by combining two status strings —
/// which is how the two sides ended up describing the same job differently.
enum EngagementStage {
  offerSent,
  notSelected,
  hired,
  working,
  awaitingPayment,
  disputed,
  closed;

  static EngagementStage fromApi(String raw) {
    switch (raw) {
      case 'OFFER_SENT':
        return EngagementStage.offerSent;
      case 'NOT_SELECTED':
        return EngagementStage.notSelected;
      case 'HIRED':
        return EngagementStage.hired;
      case 'WORKING':
        return EngagementStage.working;
      case 'AWAITING_PAYMENT':
        return EngagementStage.awaitingPayment;
      case 'DISPUTED':
        return EngagementStage.disputed;
      case 'CLOSED':
        return EngagementStage.closed;
      default:
        return EngagementStage.offerSent;
    }
  }

  /// The words a provider would use, not the state machine's.
  String get label {
    switch (this) {
      case EngagementStage.offerSent:
        return 'Waiting for a reply';
      case EngagementStage.notSelected:
        return 'Not selected';
      case EngagementStage.hired:
        return 'Ready to start';
      case EngagementStage.working:
        return 'Working on it';
      case EngagementStage.awaitingPayment:
        return 'Waiting to be paid';
      case EngagementStage.disputed:
        return 'Under review';
      case EngagementStage.closed:
        return 'Finished and paid';
    }
  }
}

/// One job a provider has acted on, with the offer that represents them on
/// it. A provider who revised their price three times appears once, at their
/// current price.
class JobEngagement {
  const JobEngagement({required this.job, required this.myOffer, required this.stage});

  final Job job;
  final Bid myOffer;
  final EngagementStage stage;

  /// The amount to show the provider: what was agreed if they were hired,
  /// otherwise what they are currently asking.
  String get amount => job.agreedAmount ?? myOffer.amount;
}
