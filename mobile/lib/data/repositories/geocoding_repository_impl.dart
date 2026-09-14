import 'package:sahayog_mobile/data/datasources/geocoding_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/geocode_suggestion.dart';
import 'package:sahayog_mobile/domain/repositories/geocoding_repository.dart';

class GeocodingRepositoryImpl implements GeocodingRepository {
  GeocodingRepositoryImpl(this._remoteDataSource);

  final GeocodingRemoteDataSource _remoteDataSource;

  @override
  Future<List<GeocodeSuggestion>> search(String query, {double? nearLatitude, double? nearLongitude}) =>
      _remoteDataSource.search(query, nearLatitude: nearLatitude, nearLongitude: nearLongitude);

  @override
  Future<GeocodeSuggestion> reverseGeocode({required double latitude, required double longitude}) =>
      _remoteDataSource.reverseGeocode(latitude: latitude, longitude: longitude);
}
