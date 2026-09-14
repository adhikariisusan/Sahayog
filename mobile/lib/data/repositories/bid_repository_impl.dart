import 'package:sahayog_mobile/data/datasources/bid_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/repositories/bid_repository.dart';

class BidRepositoryImpl implements BidRepository {
  BidRepositoryImpl(this._remoteDataSource);

  final BidRemoteDataSource _remoteDataSource;

  @override
  Future<Bid> submitBid({required String jobId, required String amount, String? note}) =>
      _remoteDataSource.submitBid(jobId: jobId, amount: amount, note: note);

  @override
  Future<List<Bid>> getJobBids(String jobId) => _remoteDataSource.fetchJobBids(jobId);

  @override
  Future<List<Bid>> getMyBids() => _remoteDataSource.fetchMyBids();

  @override
  Future<Bid> acceptOffer(String jobId) => _remoteDataSource.acceptOffer(jobId);

  @override
  Future<Bid> acceptBid({required String jobId, required String bidId}) =>
      _remoteDataSource.acceptBid(jobId: jobId, bidId: bidId);

  @override
  Future<Bid> rejectBid({required String jobId, required String bidId}) =>
      _remoteDataSource.rejectBid(jobId: jobId, bidId: bidId);

  @override
  Future<Bid> withdrawBid({required String jobId, required String bidId}) =>
      _remoteDataSource.withdrawBid(jobId: jobId, bidId: bidId);
}
