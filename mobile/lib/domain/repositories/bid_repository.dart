import 'package:sahayog_mobile/domain/entities/bid.dart';

abstract class BidRepository {
  Future<Bid> submitBid({required String jobId, required String amount});

  /// A provider agreeing to the job's offered amount directly, without
  /// submitting a counter-offer first.
  Future<Bid> acceptOffer(String jobId);

  Future<Bid> acceptBid({required String jobId, required String bidId});

  Future<Bid> rejectBid({required String jobId, required String bidId});
}
