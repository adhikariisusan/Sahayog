import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/categories/categories_screen.dart';
import 'package:sahayog_mobile/presentation/categories/category_detail_screen.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_tree.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_chip.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_section_header.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/notifications/notifications_screen.dart';
import 'package:sahayog_mobile/presentation/requests/create_request_screen.dart';

/// The Client's primary screen — answers "what service do you need?"
/// immediately, rather than an empty list waiting for a floating-action
/// button. See categories_screen.dart for the full category browser this
/// links out to.
class ClientHomeScreen extends ConsumerWidget {
  const ClientHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(categoriesProvider),
          child: ListView(
            padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 24),
            children: [
              _Header(onNotificationsTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              )),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
                child: const AbsorbPointer(child: SahayogSearchBar(hintText: 'Search for services...')),
              ),
              const SizedBox(height: 22),
              categoriesAsync.when(
                data: (all) => _CategoriesSection(categories: topLevelCategories(all), allCategories: all),
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: SahayogLoadingState(),
                ),
                error: (error, stackTrace) => SahayogErrorState(
                  message: 'Unable to load categories.',
                  onRetry: () => ref.invalidate(categoriesProvider),
                ),
              ),
              const SizedBox(height: 24),
              _PromoBanner(
                onBookNow: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
              ),
              const SizedBox(height: 28),
              categoriesAsync.maybeWhen(
                data: (all) {
                  final top = topLevelCategories(all);
                  if (top.isEmpty) return const SizedBox.shrink();
                  final popular = top.take(6).toList();
                  return _ServiceCardsSection(
                    title: 'Popular Services',
                    categories: popular,
                    allCategories: all,
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),
              const SizedBox(height: 28),
              const _TrustBanner(),
              const SizedBox(height: 28),
              categoriesAsync.maybeWhen(
                data: (all) {
                  final top = topLevelCategories(all);
                  if (top.length <= 6) return const SizedBox.shrink();
                  final recommended = top.skip(6).take(6).toList();
                  return _ServiceCardsSection(
                    title: 'Recommended For You',
                    categories: recommended,
                    allCategories: all,
                  );
                },
                orElse: () => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _openCategory(BuildContext context, List<Category> all, Category category) {
  final children = childCategories(all, category.id);
  if (children.isNotEmpty) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CategoryDetailScreen(category: category)));
  } else {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateRequestScreen(category: category)));
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onNotificationsTap});

  final VoidCallback onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.menu, color: AppColors.textPrimary),
        const Spacer(),
        Text('Sahayog', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primaryBlue)),
        const Spacer(),
        IconButton(
          onPressed: onNotificationsTap,
          icon: const Icon(Icons.notifications_none, color: AppColors.textPrimary),
        ),
      ],
    );
  }
}

class _CategoriesSection extends StatelessWidget {
  const _CategoriesSection({required this.categories, required this.allCategories});

  final List<Category> categories;
  final List<Category> allCategories;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SahayogSectionHeader(
          title: 'Categories',
          onViewAll: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 92,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final category = categories[index];
              return SahayogCategoryChip(
                category: category,
                onTap: () => _openCategory(context, allCategories, category),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ServiceCardsSection extends StatelessWidget {
  const _ServiceCardsSection({required this.title, required this.categories, required this.allCategories});

  final String title;
  final List<Category> categories;
  final List<Category> allCategories;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SahayogSectionHeader(
          title: title,
          onViewAll: () =>
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 128,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final category = categories[index];
              return SizedBox(
                width: 140,
                child: SahayogCategoryCard(
                  category: category,
                  onTap: () => _openCategory(context, allCategories, category),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PromoBanner extends StatelessWidget {
  const _PromoBanner({required this.onBookNow});

  final VoidCallback onBookNow;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.surfaceTint, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reliable Services\nRight at Your Doorstep',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.primaryBlue),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Book trusted professionals for your home and personal needs.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                ),
                const SizedBox(height: 14),
                SizedBox(width: 120, child: SahayogPrimaryButton(label: 'Book Now', onPressed: onBookNow)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          const Icon(Icons.home_repair_service, size: 64, color: AppColors.gold),
        ],
      ),
    );
  }
}

class _TrustBanner extends StatelessWidget {
  const _TrustBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surfaceTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(Icons.shield_outlined, color: AppColors.accentBlue, size: 28),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Trusted Professionals', style: TextStyle(fontWeight: FontWeight.w700)),
                SizedBox(height: 2),
                Text(
                  'Find reliable service providers for your home.',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: AppColors.textMuted),
        ],
      ),
    );
  }
}
