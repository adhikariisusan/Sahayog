import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/common/provider_cache.dart';
import 'package:sahayog_mobile/core/location_access.dart';
import 'package:sahayog_mobile/data/datasources/geocoding_remote_data_source.dart';
import 'package:sahayog_mobile/data/datasources/location_remote_data_source.dart';
import 'package:sahayog_mobile/data/datasources/saved_address_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/geocoding_repository_impl.dart';
import 'package:sahayog_mobile/data/repositories/location_repository_impl.dart';
import 'package:sahayog_mobile/data/repositories/saved_address_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/job_route.dart';
import 'package:sahayog_mobile/domain/entities/saved_address.dart';
import 'package:sahayog_mobile/domain/repositories/geocoding_repository.dart';
import 'package:sahayog_mobile/domain/repositories/location_repository.dart';
import 'package:sahayog_mobile/domain/repositories/saved_address_repository.dart';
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

final geocodingRemoteDataSourceProvider = Provider<GeocodingRemoteDataSource>((ref) {
  return GeocodingRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final geocodingRepositoryProvider = Provider<GeocodingRepository>((ref) {
  return GeocodingRepositoryImpl(ref.watch(geocodingRemoteDataSourceProvider));
});

final savedAddressRemoteDataSourceProvider = Provider<SavedAddressRemoteDataSource>((ref) {
  return SavedAddressRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final savedAddressRepositoryProvider = Provider<SavedAddressRepository>((ref) {
  return SavedAddressRepositoryImpl(ref.watch(savedAddressRemoteDataSourceProvider));
});

/// The signed-in client's address book — backs the saved-addresses screen
/// and the "choose a saved address" option when setting a request's
/// location. Not autoDispose/cacheFor like the job-scoped providers above:
/// this is small, account-scoped, and cheap to keep warm across the app the
/// same way myJobsProvider is.
final savedAddressesProvider = FutureProvider<List<SavedAddress>>((ref) {
  return ref.watch(savedAddressRepositoryProvider).getAddresses();
});

final locationAccessProvider = Provider<LocationAccess>((ref) => const LocationAccess());
