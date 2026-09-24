import 'package:flutter/material.dart';
import 'package:sahayog_mobile/presentation/common/responsive.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/categories/category_detail_screen.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_tree.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/requests/create_request_screen.dart';

/// UI-only grouping of the real top-level categories into a handful of
/// scannable sections — purely presentational, the backend has no concept
/// of a category group. Every top-level slug from the real taxonomy
/// (`alembic/versions/a1c9f2e6b3d4_...`) appears in exactly one group here,
/// so browsing this way never hides a real category.
class _CategoryGroup {
  const _CategoryGroup({required this.title, required this.subtitle, required this.icon, required this.slugs});

  final String title;
  final String subtitle;
  final IconData icon;
  final List<String> slugs;
}

const _groups = <_CategoryGroup>[
  _CategoryGroup(
    title: 'Home & Household',
    subtitle: 'Everyday help around the house',
    icon: Icons.home_rounded,
    slugs: ['house_help'],
  ),
  _CategoryGroup(
    title: 'Repairs & Maintenance',
    subtitle: 'Fix, install and maintain',
    icon: Icons.build_rounded,
    slugs: ['electrical', 'plumbing', 'carpentry', 'painting', 'appliance_repair'],
  ),
  _CategoryGroup(
    title: 'Moving & Transport',
    subtitle: 'Shifting, delivery and pickup',
    icon: Icons.local_shipping_rounded,
    slugs: ['house_shifting', 'moving_and_delivery'],
  ),
  _CategoryGroup(
    title: 'Personal Care',
    subtitle: 'Beauty, wellness and learning',
    icon: Icons.person_rounded,
    slugs: ['beauty_and_personal_care', 'tutoring'],
  ),
  _CategoryGroup(
    title: 'Outdoor & Pest Control',
    subtitle: 'Gardens and pest treatment',
    icon: Icons.yard_rounded,
    slugs: ['gardening', 'pest_control'],
  ),
];

/// The full service browser. Doubles as the app's search surface — the Home
/// "Ask for any service" card lands here with the field focused.
class CategoriesScreen extends ConsumerStatefulWidget {
  const CategoriesScreen({super.key, this.autofocusSearch = false});

  /// Set when arriving from Home's ask-card, so the keyboard is already up.
  final bool autofocusSearch;

  @override
  ConsumerState<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends ConsumerState<CategoriesScreen> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  String _query = '';

  @override
  void initState() {
    super.initState();
    if (widget.autofocusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    // Inside the shell's Categories tab there is nothing to pop back to, so
    // the header hides its back button there and shows it when pushed.
    final isRoot = !Navigator.of(context).canPop();

    return SahayogScaffold(
      gradient: true,
      gradientColors: context.colors.headerWash,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SahayogAppBar(title: 'Services', subtitle: 'Browse everything Sahayog offers', showBack: !isRoot),
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: 0),
              child: Focus(
                focusNode: _searchFocus,
                child: SahayogSearchBar(
                  hintText: 'Search for a service...',
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                ),
              ),
            ),
            Padding(
              padding: AppSpacing.page.copyWith(top: AppSpacing.xs, bottom: AppSpacing.lg),
              child: Text(
                'e.g. plumber, house cleaning, moving, electrician',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(
              child: categoriesAsync.when(
                data: (all) => RefreshIndicator(
                  onRefresh: () async => ref.invalidate(categoriesProvider),
                  child: _CategoryBrowser(all: all, query: _query),
                ),
                loading: () => const SahayogCardGridSkeleton(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load services right now.',
                  onRetry: () => ref.invalidate(categoriesProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryBrowser extends StatelessWidget {
  const _CategoryBrowser({required this.all, required this.query});

  final List<Category> all;
  final String query;

  void _open(BuildContext context, Category category) {
    final children = childCategories(all, category.id);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => children.isNotEmpty
            ? CategoryDetailScreen(category: category)
            : CreateRequestScreen(category: category),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (query.isNotEmpty) {
      // Search reaches the whole tree, not just top-level categories, so a
      // leaf like "Tap repair" is reachable without drilling down first.
      final results = all.where((c) => c.name.toLowerCase().contains(query)).toList();

      if (results.isEmpty) {
        return const SahayogEmptyState(
          icon: Icons.search_off_rounded,
          title: 'No services found',
          message: 'Try a different word, or browse the categories instead.',
        );
      }

      return CustomScrollView(
        slivers: [
          SliverPadding(
            padding: AppSpacing.page.copyWith(bottom: AppSpacing.sm),
            sliver: SliverToBoxAdapter(
              child: Text(
                '${results.length} result${results.length == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
          SliverPadding(
            padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.navBarClearance(context)),
            sliver: SliverGrid(
              gridDelegate: Responsive.categoryGrid(),
              delegate: SliverChildBuilderDelegate(
                (context, index) => RepaintBoundary(
                  child: SahayogCategoryCard(category: results[index], onTap: () => _open(context, results[index])),
                ),
                childCount: results.length,
              ),
            ),
          ),
        ],
      );
    }

    final top = topLevelCategories(all);
    final grouped = <_CategoryGroup, List<Category>>{
      for (final g in _groups) g: [for (final slug in g.slugs) if (top.where((c) => c.slug == slug).isNotEmpty) top.firstWhere((c) => c.slug == slug)],
    };
    // Anything not placed in a named group above (new taxonomy entries this
    // list hasn't been updated for yet) still shows up, under "Other" —
    // browsing here can never hide a real category.
    final placedIds = grouped.values.expand((cs) => cs.map((c) => c.id)).toSet();
    final leftover = top.where((c) => !placedIds.contains(c.id)).toList();

    final featured = top.take(2).toList();

    return CustomScrollView(
      slivers: [
        if (featured.isNotEmpty) ...[
          SliverPadding(
            padding: AppSpacing.page.copyWith(top: AppSpacing.sm),
            sliver: SliverToBoxAdapter(
              child: SahayogCategoryGroupHeader(
                icon: Icons.local_fire_department_rounded,
                title: 'Popular Services',
                subtitle: 'Most requested services on Sahayog',
              ),
            ),
          ),
          SliverPadding(
            padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.xl),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  for (var i = 0; i < featured.length; i++) ...[
                    if (i != 0) const SizedBox(width: AppSpacing.md),
                    SahayogFeaturedServiceCard(category: featured[i], onTap: () => _open(context, featured[i])),
                  ],
                ],
              ),
            ),
          ),
        ],
        SliverPadding(
          padding: AppSpacing.page.copyWith(bottom: AppSpacing.sm),
          sliver: SliverToBoxAdapter(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('All Services', style: Theme.of(context).textTheme.titleMedium),
                  Text('Explore all categories', style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
        for (final group in _groups)
          if (grouped[group]!.isNotEmpty) _groupSliver(context, group.title, group.subtitle, group.icon, grouped[group]!),
        if (leftover.isNotEmpty) _groupSliver(context, 'Other', 'Everything else', Icons.more_horiz_rounded, leftover),
        SliverPadding(padding: EdgeInsets.only(bottom: AppSpacing.navBarClearance(context))),
      ],
    );
  }

  Widget _groupSliver(BuildContext context, String title, String subtitle, IconData icon, List<Category> categories) {
    return SliverPadding(
      padding: AppSpacing.page.copyWith(top: AppSpacing.lg, bottom: AppSpacing.sm),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: SahayogCategoryGroupHeader(icon: icon, title: title, subtitle: subtitle),
          ),
          SliverPadding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            sliver: SliverGrid(
              gridDelegate: Responsive.compactGrid(),
              delegate: SliverChildBuilderDelegate(
                (context, index) => RepaintBoundary(
                  child: SahayogCompactCategoryCard(category: categories[index], onTap: () => _open(context, categories[index])),
                ),
                childCount: categories.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
