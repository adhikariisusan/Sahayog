class Job {
  const Job({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.askingPrice,
    required this.status,
  });

  final String id;
  final String title;
  final String description;
  final String category;

  /// Kept as the raw decimal string the backend returns (e.g. "150.00")
  /// rather than a double, to avoid floating-point precision drift on a
  /// money value — mirrors Bid.amount's handling.
  final String askingPrice;
  final String status;
}
