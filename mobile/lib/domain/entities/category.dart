class Category {
  const Category({
    required this.id,
    required this.name,
    required this.slug,
    required this.isActive,
    required this.sortOrder,
    this.description,
    this.parentCategoryId,
  });

  final String id;
  final String name;
  final String slug;
  final String? description;
  final String? parentCategoryId;
  final bool isActive;
  final int sortOrder;
}
