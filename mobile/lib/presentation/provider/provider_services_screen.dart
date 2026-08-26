import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/categories/category_providers.dart';
import 'package:sahayog_mobile/presentation/categories/category_tree.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/common/category_icons.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Unable to save your services. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final myCategoriesAsync = ref.watch(myCategoriesProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('My Services')),
      body: SafeArea(
        child: categoriesAsync.when(
          data: (all) => myCategoriesAsync.when(
            data: (mine) {
              _selected ??= mine.map((c) => c.id).toSet();
              final leaves = all.where((c) => childCategories(all, c.id).isEmpty).toList();

              return Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: AppTheme.screenPadding.copyWith(top: 12, bottom: 12),
                      children: [
                        for (final leaf in leaves)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            secondary: Icon(iconForCategorySlug(leaf.slug), color: AppColors.accentBlue),
                            title: Text(leaf.name),
                            value: _selected!.contains(leaf.id),
                            onChanged: (checked) => setState(() {
                              if (checked == true) {
                                _selected!.add(leaf.id);
                              } else {
                                _selected!.remove(leaf.id);
                              }
                            }),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: AppTheme.screenPadding.add(const EdgeInsets.symmetric(vertical: 12)),
                    child: SahayogPrimaryButton(label: 'Save', isLoading: _isSaving, onPressed: _save),
                  ),
                ],
              );
            },
            loading: () => const SahayogLoadingState(),
            error: (error, stackTrace) => SahayogErrorState(
              message: 'Unable to load your services.',
              onRetry: () => ref.invalidate(myCategoriesProvider),
            ),
          ),
          loading: () => const SahayogLoadingState(),
          error: (error, stackTrace) => SahayogErrorState(
            message: 'Unable to load categories.',
            onRetry: () => ref.invalidate(categoriesProvider),
          ),
        ),
      ),
    );
  }
}
