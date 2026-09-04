import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_tree.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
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

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SahayogAppBar(title: category.name, subtitle: 'Choose what you need'),
            Expanded(
              child: categoriesAsync.when(
                data: (all) {
                  final children = childCategories(all, category.id);
                  if (children.isEmpty) {
                    // This screen is only reached for a category with
                    // children, but guard anyway.
                    return const SahayogEmptyState(
                      icon: Icons.category_outlined,
                      title: 'No options available',
                    );
                  }
                  return GridView.builder(
                    padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.xxl),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: AppSpacing.md,
                      crossAxisSpacing: AppSpacing.md,
                      childAspectRatio: 1.15,
                    ),
                    itemCount: children.length,
                    itemBuilder: (context, index) => SahayogCategoryCard(
                      category: children[index],
                      onTap: () => _openChild(context, all, children[index]),
                    ),
                  );
                },
                loading: () => const SahayogCardGridSkeleton(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load these services.',
                  onRetry: () => ref.invalidate(categoriesProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openChild(BuildContext context, List<Category> all, Category child) {
    final grandchildren = childCategories(all, child.id);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => grandchildren.isNotEmpty
            ? CategoryDetailScreen(category: child)
            : CreateRequestScreen(category: child, parentSlug: category.slug),
      ),
    );
  }
}
