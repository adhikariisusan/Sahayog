import 'package:sahayog_mobile/domain/entities/category.dart';

abstract class CategoryRepository {
  Future<List<Category>> getCategories();

  Future<Category> getCategory(String categoryId);
}
