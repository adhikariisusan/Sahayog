import 'package:sahayog_mobile/domain/entities/bid.dart';

abstract class BidRepository {
  /// Submits or revises this provider's offer on a job, with an optional
  /// note explaining the price. Never accepts anything: a counter-offer is
  /// a proposal, and the job stays open until somebody explicitly agrees.
  Future<Bid> submitBid({required String jobId, required String amount, String? note});

  Future<List<Bid>> getJobBids(String jobId);

  /// The raw history of every offer this provider has made, superseded ones
  /// included. For the provider's actual work list use
  /// [JobRepository.getMyEngagements], which collapses this to one row per
  /// job and says what stage each is at.
  Future<List<Bid>> getMyBids();

  /// A provider agreeing to the job's offered amount directly, without
  /// submitting a counter-offer first.
  Future<Bid> acceptOffer(String jobId);

  Future<Bid> acceptBid({required String jobId, required String bidId});

  Future<Bid> rejectBid({required String jobId, required String bidId});

  /// The provider retracting their own pending offer.
  Future<Bid> withdrawBid({required String jobId, required String bidId});
}
