import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/common/provider_cache.dart';
import 'package:sahayog_mobile/data/datasources/location_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/location_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/job_route.dart';
import 'package:sahayog_mobile/domain/repositories/location_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final locationRemoteDataSourceProvider = Provider<LocationRemoteDataSource>((ref) {
  return LocationRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final locationRepositoryProvider = Provider<LocationRepository>((ref) {
  return LocationRepositoryImpl(ref.watch(locationRemoteDataSourceProvider));
});

/// Distance/ETA from the current user to one job — see the backend's
/// GET /jobs/{id}/route for what this actually computes.
final jobRouteProvider = FutureProvider.autoDispose.family<JobRoute, String>((ref, jobId) {
  cacheFor(ref);
  return ref.watch(locationRepositoryProvider).getRoute(jobId);
});
