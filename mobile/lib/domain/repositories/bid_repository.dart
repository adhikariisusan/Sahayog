import 'package:sahayog_mobile/domain/entities/bid.dart';

abstract class BidRepository {
  Future<Bid> submitBid({required String jobId, required String amount});
}
