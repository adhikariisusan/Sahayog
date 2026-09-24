import 'package:sahayog_mobile/domain/entities/participant.dart';

class Job {
  const Job({
    required this.id,
    required this.title,
    required this.description,
    required this.categoryId,
    required this.offeredAmount,
    required this.status,
    this.agreedAmount,
    this.acceptedProvider,
    this.client,
    this.matchesMyServices = false,
    this.openOfferCount = 0,
    this.jobDoneConfirmed = false,
    this.paymentReceivedConfirmed = false,
    this.ratingStars,
    this.latitude,
    this.longitude,
    this.address,
  });

  final String id;
  final String title;
  final String description;
  final String categoryId;

  /// What the client asked to pay when they posted the request. Kept as the
  /// raw decimal string the backend returns (e.g. "3000.00") rather than a
  /// double, to avoid floating-point drift on a money value.
  ///
  /// This is NOT what an accepted job costs — see [agreedAmount]. Showing
  /// this on a settled job is what made an accepted counter-offer display
  /// as the original asking price.
  final String offeredAmount;

  /// The price both sides are actually bound to: the accepted offer's
  /// amount, or null while nothing has been accepted.
  final String? agreedAmount;

  /// The price to show for this job: what was agreed if anything was, and
  /// otherwise what is being asked. One accessor so no screen has to
  /// remember the rule.
  String get effectiveAmount => agreedAmount ?? offeredAmount;

  bool get isSettled => agreedAmount != null;

  final String status;

  /// Who is doing this job, once someone is.
  final Participant? acceptedProvider;

  /// Who posted it.
  final Participant? client;

  /// Whether this job's category is one the signed-in provider registered.
  /// A ranking and labelling hint — never a reason to hide a job.
  final bool matchesMyServices;

  /// Live offers awaiting the client's decision. Only meaningful on the
  /// client's own requests.
  final int openOfferCount;

  /// The two independent halves of the Dual-Handshake settlement — see
  /// `payment_service.py`. The job only reaches CLOSED once both are true;
  /// either alone means it is COMPLETED and waiting on the other party.
  final bool jobDoneConfirmed;
  final bool paymentReceivedConfirmed;

  /// Set once the client has rated the provider on this job — null before
  /// that, including for every non-CLOSED job.
  final int? ratingStars;

  final double? latitude;
  final double? longitude;
  final String? address;

  bool get isOpenForOffers => status == 'PUBLISHED' || status == 'BIDS_RECEIVED';
  bool get isClosed => status == 'CLOSED';

  /// The work is finished but the job hasn't closed, so at least one side
  /// still has to confirm.
  bool get isAwaitingPayment => status == 'COMPLETED';

  bool get isDisputed => status == 'DISPUTED';
}
