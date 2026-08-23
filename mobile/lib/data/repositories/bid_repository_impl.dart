import 'package:sahayog_mobile/data/datasources/bid_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/repositories/bid_repository.dart';

class BidRepositoryImpl implements BidRepository {
  BidRepositoryImpl(this._remoteDataSource);

  final BidRemoteDataSource _remoteDataSource;

  @override
  Future<Bid> submitBid({required String jobId, required String amount}) =>
      _remoteDataSource.submitBid(jobId: jobId, amount: amount);

  @override
  Future<List<Bid>> getBids({required String jobId}) => _remoteDataSource.fetchBids(jobId: jobId);

  @override
  Future<Bid> acceptBid({required String jobId, required String bidId}) =>
      _remoteDataSource.acceptBid(jobId: jobId, bidId: bidId);
}
