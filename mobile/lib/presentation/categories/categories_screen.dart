import 'package:flutter/material.dart';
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
              padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.lg),
              child: Focus(
                focusNode: _searchFocus,
                child: SahayogSearchBar(
                  hintText: 'Search for a service...',
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                ),
              ),
            ),
            Expanded(
              child: categoriesAsync.when(
                data: (all) => RefreshIndicator(
                  onRefresh: () async => ref.invalidate(categoriesProvider),
                  child: _CategoryGrid(all: all, query: _query),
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

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.all, required this.query});

  final List<Category> all;
  final String query;

  @override
  Widget build(BuildContext context) {
    // An empty query browses the top level; typing searches the whole tree,
    // so a leaf like "Tap repair" is reachable without drilling down.
    final results = query.isEmpty
        ? topLevelCategories(all)
        : all.where((c) => c.name.toLowerCase().contains(query)).toList();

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
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                query.isEmpty ? 'All Services' : '${results.length} result${results.length == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.navBarClearance(context)),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: AppSpacing.md,
              crossAxisSpacing: AppSpacing.md,
              childAspectRatio: 1.15,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) => RepaintBoundary(
                child: SahayogCategoryCard(
                  category: results[index],
                  onTap: () => _open(context, all, results[index]),
                ),
              ),
              childCount: results.length,
            ),
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context, List<Category> all, Category category) {
    final children = childCategories(all, category.id);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => children.isNotEmpty
            ? CategoryDetailScreen(category: category)
            : CreateRequestScreen(category: category),
      ),
    );
  }
}
