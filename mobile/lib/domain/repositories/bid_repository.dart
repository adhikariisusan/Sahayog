import 'package:sahayog_mobile/domain/entities/bid.dart';

abstract class BidRepository {
  Future<Bid> submitBid({required String jobId, required String amount});

  Future<List<Bid>> getBids({required String jobId});

  Future<Bid> acceptBid({required String jobId, required String bidId});
}
