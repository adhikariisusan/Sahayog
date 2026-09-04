import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/category.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_tree.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_search_bar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';

/// Lets a PROVIDER pick which leaf categories they offer work in — the
/// many-to-many provider_categories relationship from the backend. Only
/// leaf categories are selectable (matching a real service, not a broad
/// grouping like "House Help").
class ProviderServicesScreen extends ConsumerStatefulWidget {
  const ProviderServicesScreen({super.key});

  @override
  ConsumerState<ProviderServicesScreen> createState() => _ProviderServicesScreenState();
}

class _ProviderServicesScreenState extends ConsumerState<ProviderServicesScreen> {
  Set<String>? _selected;
  bool _isSaving = false;
  String _query = '';

  Future<void> _save() async {
    if (_selected == null) return;
    setState(() => _isSaving = true);
    try {
      await ref.read(providerCategoryRepositoryProvider).updateMyCategories(_selected!.toList());
      ref.invalidate(myCategoriesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Services updated.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Unable to save your services. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final myCategoriesAsync = ref.watch(myCategoriesProvider);

    return SahayogScaffold(
      gradient: true,
      gradientColors: context.colors.headerWash,
      body: SafeArea(
        bottom: false,
        child: categoriesAsync.when(
          data: (all) => myCategoriesAsync.when(
            data: (mine) {
              _selected ??= mine.map((c) => c.id).toSet();
              final leaves = all.where((c) => childCategories(all, c.id).isEmpty).toList();
              final visible = _query.isEmpty
                  ? leaves
                  : leaves.where((c) => c.name.toLowerCase().contains(_query)).toList();

              return Column(
                children: [
                  SahayogAppBar(title: 'My Services', subtitle: '${_selected!.length} selected'),
                  Padding(
                    padding: AppSpacing.page.copyWith(top: AppSpacing.sm, bottom: AppSpacing.lg),
                    child: SahayogSearchBar(
                      hintText: 'Search services...',
                      onChanged: (value) => setState(() => _query = value.trim().toLowerCase()),
                    ),
                  ),
                  Expanded(
                    child: visible.isEmpty
                        ? const SahayogEmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'No services found',
                            message: 'Try a different search term.',
                          )
                        : ListView.separated(
                            padding: AppSpacing.page.copyWith(bottom: AppSpacing.lg),
                            itemCount: visible.length,
                            separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.sm),
                            itemBuilder: (context, index) {
                              final leaf = visible[index];
                              return _ServiceToggle(
                                category: leaf,
                                selected: _selected!.contains(leaf.id),
                                onChanged: (checked) => setState(() {
                                  if (checked) {
                                    _selected!.add(leaf.id);
                                  } else {
                                    _selected!.remove(leaf.id);
                                  }
                                }),
                              );
                            },
                          ),
                  ),
                  Container(
                    padding: AppSpacing.page.copyWith(top: AppSpacing.md, bottom: AppSpacing.md),
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      border: Border(top: BorderSide(color: context.colors.borderSoft)),
                    ),
                    child: SafeArea(
                      top: false,
                      child: SahayogPrimaryButton(label: 'Save', isLoading: _isSaving, onPressed: _save),
                    ),
                  ),
                ],
              );
            },
            loading: () => const SahayogListSkeleton(),
            error: (error, stackTrace) => SahayogErrorState.forError(
              error,
              fallback: 'Unable to load your services.',
              onRetry: () => ref.invalidate(myCategoriesProvider),
            ),
          ),
          loading: () => const SahayogListSkeleton(),
          error: (error, stackTrace) => SahayogErrorState.forError(
            error,
            fallback: 'Unable to load services.',
            onRetry: () => ref.invalidate(categoriesProvider),
          ),
        ),
      ),
    );
  }
}

/// A whole-row tappable service toggle — a much larger target than a bare
/// checkbox, which matters on a screen where providers select many items.
class _ServiceToggle extends StatelessWidget {
  const _ServiceToggle({required this.category, required this.selected, required this.onChanged});

  final Category category;
  final bool selected;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      onTap: () => onChanged(!selected),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      color: selected ? context.colors.primarySoft : context.colors.surface,
      border: Border.all(
        color: selected ? context.colors.primary.withValues(alpha: 0.35) : context.colors.borderSoft,
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: selected ? context.colors.primary.withValues(alpha: 0.12) : context.colors.surfaceSubtle,
              borderRadius: AppRadius.smAll,
            ),
            child: Icon(iconForCategorySlug(category.slug), color: context.colors.primary, size: 18),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              category.name,
              style: Theme.of(context).textTheme.bodyLarge,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Checkbox(value: selected, onChanged: (v) => onChanged(v ?? false)),
        ],
      ),
    );
  }
}
