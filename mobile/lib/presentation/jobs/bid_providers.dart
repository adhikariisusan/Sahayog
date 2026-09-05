import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/common/provider_cache.dart';
import 'package:sahayog_mobile/data/datasources/bid_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/bid_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/bid.dart';
import 'package:sahayog_mobile/domain/repositories/bid_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final bidRemoteDataSourceProvider = Provider<BidRemoteDataSource>((ref) {
  return BidRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final bidRepositoryProvider = Provider<BidRepository>((ref) {
  return BidRepositoryImpl(ref.watch(bidRemoteDataSourceProvider));
});

/// The current PROVIDER's own submitted bids — backs the Pending/Accepted/
/// Completed tabs, grouped client-side by bid/job status rather than a
/// dedicated backend concept.
final myBidsProvider = FutureProvider<List<Bid>>((ref) {
  return ref.watch(bidRepositoryProvider).getMyBids();
});

/// Offers received on one job — backs the Request Details screen.
final jobBidsProvider = FutureProvider.autoDispose.family<List<Bid>, String>((ref, jobId) {
  cacheFor(ref);
  return ref.watch(bidRepositoryProvider).getJobBids(jobId);
});
