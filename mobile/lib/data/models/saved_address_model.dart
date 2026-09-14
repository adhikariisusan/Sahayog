import 'package:sahayog_mobile/domain/entities/saved_address.dart';

class SavedAddressModel extends SavedAddress {
  const SavedAddressModel({
    required super.id,
    required super.label,
    required super.address,
    required super.latitude,
    required super.longitude,
  });

  factory SavedAddressModel.fromJson(Map<String, dynamic> json) {
    return SavedAddressModel(
      id: json['id'].toString(),
      label: json['label'] as String,
      address: json['address'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }
}
