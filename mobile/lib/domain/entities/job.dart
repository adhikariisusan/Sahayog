class Job {
  const Job({
    required this.id,
    required this.title,
    required this.description,
    required this.categoryId,
    required this.offeredAmount,
    required this.status,
    this.latitude,
    this.longitude,
    this.address,
  });

  final String id;
  final String title;
  final String description;
  final String categoryId;

  /// Kept as the raw decimal string the backend returns (e.g. "3000.00")
  /// rather than a double, to avoid floating-point precision drift on a
  /// money value — mirrors how [Bid.amount] is already handled.
  final String offeredAmount;
  final String status;
  final double? latitude;
  final double? longitude;
  final String? address;
}
