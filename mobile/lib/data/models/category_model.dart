import 'package:sahayog_mobile/domain/entities/category.dart';

class CategoryModel extends Category {
  const CategoryModel({
    required super.id,
    required super.name,
    required super.slug,
    required super.isActive,
    required super.sortOrder,
    super.description,
    super.parentCategoryId,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'].toString(),
      name: json['name'] as String,
      slug: json['slug'] as String,
      description: json['description'] as String?,
      parentCategoryId: json['parent_category_id']?.toString(),
      isActive: json['is_active'] as bool,
      sortOrder: json['sort_order'] as int,
    );
  }
}
