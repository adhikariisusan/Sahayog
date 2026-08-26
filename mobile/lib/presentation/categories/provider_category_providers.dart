import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/data/datasources/provider_category_remote_data_source.dart';
import 'package:sahayog_mobile/data/repositories/provider_category_repository_impl.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/domain/repositories/provider_category_repository.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/shared_providers.dart';

final providerCategoryRemoteDataSourceProvider = Provider<ProviderCategoryRemoteDataSource>((ref) {
  return ProviderCategoryRemoteDataSource(
    client: ref.watch(sessionHttpClientProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

final providerCategoryRepositoryProvider = Provider<ProviderCategoryRepository>((ref) {
  return ProviderCategoryRepositoryImpl(ref.watch(providerCategoryRemoteDataSourceProvider));
});

final myCategoriesProvider = FutureProvider<List<Category>>((ref) {
  return ref.watch(providerCategoryRepositoryProvider).getMyCategories();
});
