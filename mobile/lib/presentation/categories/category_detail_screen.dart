import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_tree.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/requests/create_request_screen.dart';

/// Shows a category's children as tappable service options. If a child has
/// children of its own, drills down again; otherwise it's a leaf and opens
/// the guided request flow directly. Recursive and data-driven — no
/// category name is ever hardcoded here.
class CategoryDetailScreen extends ConsumerWidget {
  const CategoryDetailScreen({super.key, required this.category});

  final Category category;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: Text(category.name)),
      body: SafeArea(
        child: categoriesAsync.when(
          data: (all) {
            final children = childCategories(all, category.id);
            if (children.isEmpty) {
              // No subcategories — this screen is only reached for a
              // category with children, but guard anyway.
              return const SahayogEmptyState(icon: Icons.category_outlined, title: 'No options available');
            }
            return GridView.builder(
              padding: AppTheme.screenPadding.copyWith(top: 16, bottom: 16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.1,
              ),
              itemCount: children.length,
              itemBuilder: (context, index) {
                final child = children[index];
                return SahayogCategoryCard(
                  category: child,
                  onTap: () => _openChild(context, all, child),
                );
              },
            );
          },
          loading: () => const SahayogLoadingState(),
          error: (error, stackTrace) => SahayogErrorState(
            message: 'Unable to load categories.',
            onRetry: () => ref.invalidate(categoriesProvider),
          ),
        ),
      ),
    );
  }

  void _openChild(BuildContext context, List<Category> all, Category child) {
    final grandchildren = childCategories(all, child.id);
    if (grandchildren.isNotEmpty) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryDetailScreen(category: child)));
    } else {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => CreateRequestScreen(category: child, parentSlug: category.slug)),
      );
    }
  }
}
