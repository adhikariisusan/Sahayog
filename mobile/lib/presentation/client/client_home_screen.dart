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
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notifications_screen.dart';
import 'package:sahayog_mobile/presentation/requests/create_request_screen.dart';

/// The Client's primary screen — service discovery.
///
/// Answers "what do you need done?" immediately: a real search field right
/// under the headline, then categories, then service rails. Redesigned
/// 2026-09-24 against a supplied reference layout — larger category chips
/// and a real "Request Now" button on each service card (see
/// SahayogCategoryChip/SahayogServiceCard), a lighter trust strip, and a
/// new static "How it works" section. The previous sparkle-icon "Ask for
/// any service..." tappable card was replaced by an actual search bar
/// (`SahayogSearchBar` in read-only/navigate-on-tap mode) — that card was
/// the only thing on this screen that could plausibly read as an "AI"
/// affordance, so removing it satisfies both asks at once.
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
              Padding(
                padding: AppSpacing.page,
                child: SahayogSearchBar(
                  hintText: 'Search for a service (e.g. plumbing, cleaning...)',
                  readOnly: true,
                  trailingIcon: Icons.arrow_forward_rounded,
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const CategoriesScreen(autofocusSearch: true))),
                  onTrailingTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const CategoriesScreen(autofocusSearch: true))),
                ),
              ),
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
              const Padding(padding: AppSpacing.page, child: _TrustBanner()),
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
              const Padding(padding: AppSpacing.page, child: _HowItWorks()),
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
  const circle = 70.0, labelSize = 12.0, lineHeight = 1.25, maxLines = 2;
  return circle + AppSpacing.sm + (scaler.scale(labelSize) * lineHeight * maxLines) + 4;
}

/// Height of the popular/recommended service rail, likewise measured. Each
/// card is glyph + title + (optional) 2-line description + a real compact
/// button (44pt, see SahayogServiceCard), stacked vertically now rather
/// than in a row.
double _serviceRailHeight(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  const glyph = 48.0, buttonHeight = 44.0;
  return (AppSpacing.lg * 2) +
      glyph +
      AppSpacing.md +
      (scaler.scale(14.5) * 1.35) +
      2 +
      (scaler.scale(12) * 1.4 * 2) +
      AppSpacing.md +
      buttonHeight;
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
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: firstName == null ? 'Welcome back' : 'Hi, $firstName'),
                    const TextSpan(text: '  👋'),
                  ],
                ),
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
        // Wraps naturally at whatever width the device gives it, rather
        // than a hardcoded line break that only looks intentional at one
        // screen width.
        Text('What do you need done today?', style: theme.textTheme.displaySmall),
        const SizedBox(height: AppSpacing.sm),
        Text('Find trusted local people for your everyday needs.', style: theme.textTheme.bodyMedium),
      ],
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
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(color: c.primarySoft, borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: c.primary.withValues(alpha: 0.16), shape: BoxShape.circle),
            child: Icon(Icons.verified_user_rounded, color: c.primary, size: 22),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Trusted local help', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 2),
                Text(
                  'Verified providers. Safer homes. Stronger communities.',
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A short, static explanation of the marketplace loop — new to this
/// screen, purely informational (no navigation of its own), matching the
/// reference layout's "How it works" section.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const steps = [
      (Icons.description_outlined, '1. Post a request', 'Tell us what you need'),
      (Icons.groups_outlined, '2. Get proposals', 'Compare providers'),
      (Icons.check_circle_outline_rounded, '3. Get it done', 'Hire and complete'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('How it works', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.lg),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < steps.length; i++) ...[
              Expanded(
                child: Column(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
                      child: Icon(steps[i].$1, color: c.primary, size: 20),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      steps[i].$2,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      steps[i].$3,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (i != steps.length - 1) const SizedBox(width: AppSpacing.sm),
            ],
          ],
        ),
      ],
    );
  }
}
