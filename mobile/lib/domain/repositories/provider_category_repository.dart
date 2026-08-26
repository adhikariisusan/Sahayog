import 'package:sahayog_mobile/domain/entities/category.dart';

abstract class ProviderCategoryRepository {
  Future<List<Category>> getMyCategories();

  Future<List<Category>> updateMyCategories(List<String> categoryIds);
}
