/// One entry in a client's own address book — "Home", "Office" — so a
/// request's location can be picked instead of re-searched every time.
class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.label,
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String id;
  final String label;
  final String address;
  final double latitude;
  final double longitude;
}
