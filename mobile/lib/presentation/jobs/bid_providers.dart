import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/bid_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/bid_repository_impl.dart';
import 'package:sahayog_mobile/domain/repositories/bid_repository.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final bidRemoteDataSourceProvider = Provider<BidRemoteDataSource>((ref) {
  return BidRemoteDataSource(tokenStorage: ref.watch(tokenStorageProvider));
});

final bidRepositoryProvider = Provider<BidRepository>((ref) {
  return BidRepositoryImpl(ref.watch(bidRemoteDataSourceProvider));
});
