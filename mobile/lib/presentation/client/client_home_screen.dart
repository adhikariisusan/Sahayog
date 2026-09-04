import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/categories_screen.dart';
import 'package:sahayog_mobile/presentation/categories/category_detail_screen.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_tree.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_category_card.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notifications_screen.dart';
import 'package:sahayog_mobile/presentation/requests/create_request_screen.dart';

/// The Client's primary screen — service discovery.
///
/// Answers "what do you need done?" immediately: a large request affordance
/// first, then categories, then service rails. Deliberately airy — the
/// headline and the ask-card carry the screen, and content sections are
/// spaced generously rather than packed edge to edge.
class ClientHomeScreen extends ConsumerWidget {
  const ClientHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(categoriesProvider);
            ref.invalidate(notificationsProvider);
          },
          child: ListView(
            padding: EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.navBarClearance(context)),
            children: [
              const Padding(padding: AppSpacing.page, child: _HomeHeader()),
              const SizedBox(height: AppSpacing.xl),
              const Padding(padding: AppSpacing.page, child: _AskCard()),
              const SizedBox(height: AppSpacing.xxl),
              categoriesAsync.when(
                data: (all) => _CategoriesRail(categories: topLevelCategories(all), allCategories: all),
                loading: () => _RailSkeleton(height: _chipRailHeight(context)),
                error: (error, stackTrace) => Padding(
                  padding: AppSpacing.page,
                  child: SahayogErrorState.forError(
                    error,
                    fallback: 'Unable to load services right now.',
                    onRetry: () => ref.invalidate(categoriesProvider),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xxl),
              categoriesAsync.maybeWhen(
                data: (all) {
                  final top = topLevelCategories(all);
                  if (top.isEmpty) return const SizedBox.shrink();
                  return _ServiceRail(
                    title: 'Popular services',
                    categories: top.take(6).toList(),
                    allCategories: all,
                  );
                },
                orElse: () => _RailSkeleton(height: _serviceRailHeight(context)),
              ),
              const SizedBox(height: AppSpacing.xxl),
              const Padding(padding: AppSpacing.page, child: _TrustBanner()),
              categoriesAsync.maybeWhen(
                data: (all) {
                  final top = topLevelCategories(all);
                  if (top.length <= 6) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xxl),
                    child: _ServiceRail(
                      title: 'Recommended for you',
                      categories: top.skip(6).take(6).toList(),
                      allCategories: all,
                    ),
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

/// Opens a category: drills into subcategories if it has any, otherwise
/// straight into the guided request flow.
void openCategory(BuildContext context, List<Category> all, Category category) {
  final children = childCategories(all, category.id);
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => children.isNotEmpty
          ? CategoryDetailScreen(category: category)
          : CreateRequestScreen(category: category),
    ),
  );
}

/// Height of the category chip rail, derived from the current text scale.
///
/// A horizontal [ListView] needs a bounded height, so it cannot simply be
/// intrinsic — but a constant only fits at 1.0x and clips the two-line
/// labels as soon as the system font grows. This measures instead.
double _chipRailHeight(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  const circle = 60.0, labelSize = 11.5, lineHeight = 1.25, maxLines = 2;
  return circle + AppSpacing.sm + (scaler.scale(labelSize) * lineHeight * maxLines) + 4;
}

/// Height of the popular/recommended service rail, likewise measured.
double _serviceRailHeight(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  const glyph = 46.0;
  return (AppSpacing.lg * 2) +
      glyph +
      AppSpacing.md +
      (scaler.scale(14.5) * 1.35) +
      (scaler.scale(12) * 1.4) +
      6;
}

class _HomeHeader extends ConsumerWidget {
  const _HomeHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final theme = Theme.of(context);

    // Only the first name — "Hi, Ram" reads like a greeting; the full legal
    // name reads like a database record.
    final firstName = userAsync.maybeWhen(
      data: (user) => user.fullName.trim().split(' ').first,
      orElse: () => null,
    );

    final hasUnread = ref
        .watch(notificationsProvider)
        .maybeWhen(data: (notifications) => notifications.any((n) => !n.isRead), orElse: () => false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                firstName == null ? 'Welcome back' : 'Hi, $firstName',
                style: theme.textTheme.titleMedium?.copyWith(color: context.colors.textSecondary),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SahayogCircleButton(
              icon: Icons.notifications_none_rounded,
              badge: hasUnread,
              semanticLabel: 'Notifications',
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text('What do you need\ndone today?', style: theme.textTheme.displaySmall),
        const SizedBox(height: AppSpacing.sm),
        Text('Find trusted help for your home and everyday needs.', style: theme.textTheme.bodyMedium),
      ],
    );
  }
}

/// The screen's primary action. Deliberately a large tappable card rather
/// than a plain text field — this is the main thing a client comes here to
/// do, and it should look like it.
class _AskCard extends StatelessWidget {
  const _AskCard();

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      radius: AppRadius.xl,
      level: SurfaceLevel.elevated,
      padding: const EdgeInsets.all(AppSpacing.xl),
      onTap: () =>
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const CategoriesScreen(autofocusSearch: true))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 19, color: context.colors.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  'Ask for any service...',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: context.colors.textMuted),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Flexible so a narrow screen or a larger system font shrinks
              // the pill rather than pushing the arrow off the card.
              Flexible(
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: context.colors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.grid_view_rounded, size: 14, color: context.colors.textSecondary),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Browse services',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: context.colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoriesRail extends StatelessWidget {
  const _CategoriesRail({required this.categories, required this.allCategories});

  final List<Category> categories;
  final List<Category> allCategories;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: AppSpacing.page,
          child: SahayogSectionHeader(
            title: 'Categories',
            onViewAll: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: _chipRailHeight(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: AppSpacing.page,
            itemCount: categories.length,
            separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) => SahayogCategoryChip(
              category: categories[index],
              onTap: () => openCategory(context, allCategories, categories[index]),
            ),
          ),
        ),
      ],
    );
  }
}

class _ServiceRail extends StatelessWidget {
  const _ServiceRail({required this.title, required this.categories, required this.allCategories});

  final String title;
  final List<Category> categories;
  final List<Category> allCategories;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: AppSpacing.page,
          child: SahayogSectionHeader(
            title: title,
            onViewAll: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        SizedBox(
          height: _serviceRailHeight(context),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: AppSpacing.page,
            itemCount: categories.length,
            separatorBuilder: (context, index) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) => SahayogServiceCard(
              category: categories[index],
              onTap: () => openCategory(context, allCategories, categories[index]),
            ),
          ),
        ),
      ],
    );
  }
}

class _RailSkeleton extends StatelessWidget {
  const _RailSkeleton({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return SahayogShimmerScope(
      child: Padding(
        padding: AppSpacing.page,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SahayogSkeletonBox(width: 130, height: 18),
            const SizedBox(height: AppSpacing.lg),
            SizedBox(
              height: height - 40,
              // Expanded rather than a fixed 78pt: four fixed boxes plus gaps
              // are wider than a 360pt screen's content area.
              child: Row(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    const Expanded(
                      child: SahayogSkeletonBox(radius: AppRadius.lg, height: double.infinity),
                    ),
                    if (i != 3) const SizedBox(width: AppSpacing.md),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A quiet reassurance strip. Static copy — it makes a promise about the
/// marketplace, not a claim about data the backend doesn't have.
class _TrustBanner extends StatelessWidget {
  const _TrustBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: context.colors.brandGradient,
        ),
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: AppShadows.card(context),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Trusted local help',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Describe the job, agree a price, get it done.',
                  style: TextStyle(fontSize: 12.5, height: 1.4, color: Colors.white.withValues(alpha: 0.82)),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: AppRadius.mdAll,
            ),
            child: Icon(Icons.verified_user_rounded, color: context.colors.coin, size: 26),
          ),
        ],
      ),
    );
  }
}
