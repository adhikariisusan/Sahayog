import 'package:sahayog_mobile/domain/entities/category.dart';

List<Category> topLevelCategories(List<Category> all) =>
    all.where((c) => c.parentCategoryId == null).toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

List<Category> childCategories(List<Category> all, String parentId) =>
    all.where((c) => c.parentCategoryId == parentId).toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

Category? findParent(List<Category> all, Category category) {
  if (category.parentCategoryId == null) return null;
  for (final c in all) {
    if (c.id == category.parentCategoryId) return c;
  }
  return null;
}
