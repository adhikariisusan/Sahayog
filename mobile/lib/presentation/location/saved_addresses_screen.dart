import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/saved_address.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/location/location_picker_screen.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';

/// The client's address book: add (via the picker + a short label), list,
/// delete. Reached from Profile → Saved addresses, and offered as a
/// shortcut when setting a request's location.
class SavedAddressesScreen extends ConsumerStatefulWidget {
  const SavedAddressesScreen({super.key});

  @override
  ConsumerState<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends ConsumerState<SavedAddressesScreen> {
  bool _isBusy = false;

  Future<void> _addAddress() async {
    final picked = await Navigator.of(context).push<PickedLocation>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (picked == null || !mounted) return;

    final labelController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Name this address'),
        content: Form(
          key: formKey,
          child: SahayogTextField(
            labelText: 'Label',
            hintText: 'Home, Office, ...',
            controller: labelController,
            validator: (value) => (value == null || value.trim().isEmpty) ? 'Give it a name' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          SahayogPrimaryButton(
            label: 'Save',
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.of(context).pop(true);
            },
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isBusy = true);
    try {
      await ref.read(savedAddressRepositoryProvider).createAddress(
            label: labelController.text.trim(),
            address: picked.address,
            latitude: picked.latitude,
            longitude: picked.longitude,
          );
      ref.invalidate(savedAddressesProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Address saved.')));
      }
    } catch (error) {
      if (mounted) {
        final message = error is AppFailure ? error.message : 'Unable to save that address. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _deleteAddress(SavedAddress address) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete "${address.label}"?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Keep it')),
          SahayogDestructiveButton(label: 'Delete', onPressed: () => Navigator.of(context).pop(true)),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isBusy = true);
    try {
      await ref.read(savedAddressRepositoryProvider).deleteAddress(address.id);
      ref.invalidate(savedAddressesProvider);
    } catch (error) {
      if (mounted) {
        final message = error is AppFailure ? error.message : 'Unable to delete that address. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addressesAsync = ref.watch(savedAddressesProvider);

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SahayogAppBar(
              title: 'Saved addresses',
              actions: [
                IconButton(
                  onPressed: _isBusy ? null : _addAddress,
                  icon: Icon(Icons.add_rounded, color: context.colors.textPrimary),
                ),
              ],
            ),
            Expanded(
              child: addressesAsync.when(
                data: (addresses) {
                  if (addresses.isEmpty) {
                    return SahayogEmptyState(
                      icon: Icons.bookmark_border_rounded,
                      title: 'No saved addresses yet',
                      message: 'Save an address once to reuse it on any future request.',
                      actionLabel: 'Add an address',
                      onAction: _addAddress,
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () => ref.refresh(savedAddressesProvider.future),
                    child: ListView.separated(
                      padding: AppSpacing.page.copyWith(
                        top: AppSpacing.lg,
                        bottom: AppSpacing.navBarClearance(context),
                      ),
                      itemCount: addresses.length,
                      separatorBuilder: (context, index) => const SizedBox(height: AppSpacing.md),
                      itemBuilder: (context, index) {
                        final address = addresses[index];
                        return AppSurface(
                          child: Row(
                            children: [
                              Icon(Icons.place_outlined, color: context.colors.primary),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(address.label, style: Theme.of(context).textTheme.titleSmall),
                                    Text(
                                      address.address,
                                      style: Theme.of(context).textTheme.bodySmall,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: _isBusy ? null : () => _deleteAddress(address),
                                icon: Icon(Icons.delete_outline_rounded, color: context.colors.error, size: 20),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  );
                },
                loading: () => const SahayogListSkeleton(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load your saved addresses.',
                  onRetry: () => ref.invalidate(savedAddressesProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
