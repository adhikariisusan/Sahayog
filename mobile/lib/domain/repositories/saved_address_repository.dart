import 'package:sahayog_mobile/domain/entities/saved_address.dart';

abstract class SavedAddressRepository {
  Future<List<SavedAddress>> getAddresses();

  Future<SavedAddress> createAddress({
    required String label,
    required String address,
    required double latitude,
    required double longitude,
  });

  Future<void> deleteAddress(String addressId);
}
