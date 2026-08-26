import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/categories/category_detail_screen.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_tree.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/requests/create_request_screen.dart';

class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key});

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Categories')),
      body: SafeArea(
        child: Padding(
          padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SahayogSearchBar(
                hintText: 'Search for services...',
                onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
              ),
              const SizedBox(height: 14),
              const _TrustBadgeRow(),
              const SizedBox(height: 18),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text('All Services', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: categoriesAsync.when(
                  data: (all) {
                    final top = topLevelCategories(all);
                    final filtered = _query.isEmpty
                        ? top
                        : all.where((c) => c.name.toLowerCase().contains(_query)).toList();

                    if (filtered.isEmpty) {
                      return const SahayogEmptyState(
                        icon: Icons.search_off,
                        title: 'No services found',
                        message: 'Try a different search term.',
                      );
                    }

                    return GridView.builder(
                      padding: const EdgeInsets.only(bottom: 16),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.1,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final category = filtered[index];
                        return SahayogCategoryCard(
                          category: category,
                          onTap: () => _open(all, category),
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
            ],
          ),
        ),
      ),
    );
  }

  void _open(List<Category> all, Category category) {
    final children = childCategories(all, category.id);
    if (children.isNotEmpty) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryDetailScreen(category: category)));
    } else {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateRequestScreen(category: category)));
    }
  }
}

class _TrustBadgeRow extends StatelessWidget {
  const _TrustBadgeRow();

  @override
  Widget build(BuildContext context) {
    Widget badge(IconData icon, String label) => Expanded(
      child: Column(
        children: [
          Icon(icon, color: AppColors.accentBlue, size: 22),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10.5, color: AppColors.textMuted)),
        ],
      ),
    );

    return Row(
      children: [
        badge(Icons.verified_user_outlined, 'Trusted\nProfessionals'),
        badge(Icons.sell_outlined, 'Fair\nPricing'),
        badge(Icons.schedule_outlined, 'On-time\nService'),
        badge(Icons.thumb_up_outlined, 'Quality\nAssured'),
      ],
    );
  }
}
