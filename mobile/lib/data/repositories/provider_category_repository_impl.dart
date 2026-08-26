import 'package:sahayog_mobile/data/datasources/provider_category_remote_data_source.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/repositories/provider_category_repository.dart';

class ProviderCategoryRepositoryImpl implements ProviderCategoryRepository {
  ProviderCategoryRepositoryImpl(this._remoteDataSource);

  final ProviderCategoryRemoteDataSource _remoteDataSource;

  @override
  Future<List<Category>> getMyCategories() => _remoteDataSource.fetchMyCategories();

  @override
  Future<List<Category>> updateMyCategories(List<String> categoryIds) =>
      _remoteDataSource.updateMyCategories(categoryIds);
}
