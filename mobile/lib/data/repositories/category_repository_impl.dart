import 'package:sahayog_mobile/data/datasources/category_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/repositories/category_repository.dart';

class CategoryRepositoryImpl implements CategoryRepository {
  CategoryRepositoryImpl(this._remoteDataSource);

  final CategoryRemoteDataSource _remoteDataSource;

  @override
  Future<List<Category>> getCategories() => _remoteDataSource.fetchCategories();

  @override
  Future<Category> getCategory(String categoryId) => _remoteDataSource.fetchCategory(categoryId);
}
