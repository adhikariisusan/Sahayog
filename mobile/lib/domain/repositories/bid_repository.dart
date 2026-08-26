import 'package:sahayog_mobile/domain/entities/bid.dart';

abstract class BidRepository {
  Future<Bid> submitBid({required String jobId, required String amount});

  Future<List<Bid>> getBids({required String jobId});

  /// A provider agreeing to the job's offered amount directly, without
  /// submitting a counter-offer first.
  Future<Bid> acceptOffer(String jobId);

  Future<Bid> acceptBid({required String jobId, required String bidId});

  Future<Bid> rejectBid({required String jobId, required String bidId});
}
