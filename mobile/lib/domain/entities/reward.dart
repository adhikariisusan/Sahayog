class Reward {
  const Reward({
    required this.id,
    required this.name,
    required this.cost,
    required this.isActive,
    this.description,
  });

  final String id;
  final String name;
  final String? description;
  final int cost;
  final bool isActive;
}
