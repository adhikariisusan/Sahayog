import 'package:sahayog_mobile/data/datasources/saved_address_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/saved_address.dart';
import 'package:sahayog_mobile/domain/repositories/saved_address_repository.dart';

class SavedAddressRepositoryImpl implements SavedAddressRepository {
  SavedAddressRepositoryImpl(this._remoteDataSource);

  final SavedAddressRemoteDataSource _remoteDataSource;

  @override
  Future<List<SavedAddress>> getAddresses() => _remoteDataSource.fetchAddresses();

  @override
  Future<SavedAddress> createAddress({
    required String label,
    required String address,
    required double latitude,
    required double longitude,
  }) => _remoteDataSource.createAddress(label: label, address: address, latitude: latitude, longitude: longitude);

  @override
  Future<void> deleteAddress(String addressId) => _remoteDataSource.deleteAddress(addressId);
}
