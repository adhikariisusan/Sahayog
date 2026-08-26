import 'package:sahayog_mobile/data/datasources/location_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/job_route.dart';
import 'package:sahayog_mobile/domain/repositories/location_repository.dart';

class LocationRepositoryImpl implements LocationRepository {
  LocationRepositoryImpl(this._remoteDataSource);

  final LocationRemoteDataSource _remoteDataSource;

  @override
  Future<void> updateMyLocation({required double latitude, required double longitude}) =>
      _remoteDataSource.updateMyLocation(latitude: latitude, longitude: longitude);

  @override
  Future<JobRoute> getRoute(String jobId) => _remoteDataSource.fetchRoute(jobId);
}
