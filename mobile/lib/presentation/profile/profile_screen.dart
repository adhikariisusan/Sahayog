import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/presentation/admin/admin_disputes_screen.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/session_reset.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/domain/entities/participant.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/wallet_screen.dart';
import 'package:sahayog_mobile/presentation/settings/appearance_tile.dart';
import 'package:sahayog_mobile/presentation/settings/settings_group.dart';

/// Profile, organised as grouped sections rather than one long list, so
/// account details, provider tools and support stay visually separate.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _showSetLocationDialog(BuildContext context, WidgetRef ref) async {
    final latController = TextEditingController();
    final lngController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Where are you working from?'),
        // Scrollable so the keyboard can never overflow the dialog: with
        // three fields there is not enough room left on a small phone.
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Used to show how far each job is from you. Enter your device GPS coordinates, or any point while testing.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.lg),
                SahayogTextField(
                  labelText: 'Latitude',
                  controller: latController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  validator: (value) => double.tryParse(value ?? '') == null ? 'Enter a valid number' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                SahayogTextField(
                  labelText: 'Longitude',
                  controller: lngController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  validator: (value) => double.tryParse(value ?? '') == null ? 'Enter a valid number' : null,
                ),
              ],
            ),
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

    if (confirmed == true) {
      await ref
          .read(locationRepositoryProvider)
          .updateMyLocation(
            latitude: double.parse(latController.text),
            longitude: double.parse(lngController.text),
          );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Location updated.')));
      }
    }
  }

  /// Sets the picture other people see next to your name.
  ///
  /// A URL rather than a file picker: there is no object-storage upload
  /// pipeline yet (the same reason job photo uploads are inert), and
  /// pretending otherwise would be a control that looks like it works and
  /// doesn't. The field it writes is real and is what the chat header reads.
  Future<void> _showEditPictureDialog(
    BuildContext context,
    WidgetRef ref,
    String? currentUrl,
  ) async {
    final controller = TextEditingController(text: currentUrl ?? '');

    final result = await showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your profile picture'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This is what clients and providers see next to your name in chat. '
                'Leave it empty to show your initials instead.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              SahayogTextField(
                labelText: 'Link to a picture',
                hintText: 'https://...',
                controller: controller,
                keyboardType: TextInputType.url,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          SahayogPrimaryButton(
            label: 'Save',
            onPressed: () => Navigator.of(context).pop(controller.text.trim()),
          ),
        ],
      ),
    );

    if (result == null) return;
    try {
      await ref.read(userRepositoryProvider).updateMe(
            avatarUrl: result.isEmpty ? null : result,
            clearAvatar: result.isEmpty,
          );
      ref.invalidate(currentUserProvider);
      // Anywhere the other side sees this person is served by the backend,
      // so those refetch on their own next time they load.
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Profile picture updated.')));
      }
    } catch (error) {
      if (context.mounted) {
        final message =
            error is AppFailure ? error.message : 'Unable to update your picture. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  Future<void> _logout(WidgetRef ref) async {
    await ref.read(authRepositoryProvider).logout();
    // The token is gone, but most of these providers are plain
    // (non-autoDispose) and would happily keep serving this account's
    // cached profile, jobs, offers and — most visibly — its notifications
    // and red dots to whoever signs in next. Same shared list as the
    // login/register path, so the two can't drift apart.
    resetSessionScopedProviders(ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final isRoot = !Navigator.of(context).canPop();

    return SahayogScaffold(
      gradient: true,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SahayogAppBar(title: 'Profile', showBack: !isRoot),
            Expanded(
              child: userAsync.when(
                data: (user) => ListView(
                  padding: AppSpacing.page.copyWith(
                    top: AppSpacing.sm,
                    bottom: AppSpacing.navBarClearance(context),
                  ),
                  children: [
                    AppSurface(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: Row(
                        children: [
                          // The same avatar the other party sees in a chat
                          // header, shown here so a person can tell what they
                          // look like to the people they work with.
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => _showEditPictureDialog(context, ref, user.avatarUrl),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                SahayogAvatar(
                                  participant: Participant(
                                    id: user.id,
                                    fullName: user.fullName,
                                    role: user.role,
                                    avatarUrl: user.avatarUrl,
                                  ),
                                  size: 60,
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: context.colors.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: context.colors.surface, width: 2),
                                    ),
                                    child: Icon(
                                      Icons.edit_rounded,
                                      size: 11,
                                      color: context.colors.onPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.lg),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.fullName,
                                  style: Theme.of(context).textTheme.titleLarge,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  user.email,
                                  style: Theme.of(context).textTheme.bodySmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: context.colors.primarySoft,
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                  ),
                                  child: Text(
                                    user.isProvider ? 'Provider' : 'Client',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: context.colors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (user.isProvider) ...[
                      const SettingsGroupLabel('Your work'),
                      SettingsGroup(
                        children: [
                          SettingsTile(
                            icon: Icons.handyman_outlined,
                            title: 'My services',
                            subtitle: 'The work you take on — puts matching jobs first',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const ProviderServicesScreen()),
                            ),
                          ),
                          SettingsTile(
                            icon: Icons.monetization_on_outlined,
                            title: 'Sahayog Coins',
                            subtitle: 'Coins you have earned, and what to spend them on',
                            onTap: () => Navigator.of(context)
                                .push(MaterialPageRoute(builder: (_) => const WalletScreen())),
                          ),
                          SettingsTile(
                            icon: Icons.my_location_outlined,
                            title: 'My location',
                            subtitle: 'Used to show how far jobs are from you',
                            onTap: () => _showSetLocationDialog(context, ref),
                          ),
                        ],
                      ),
                    ],
                    if (user.isAdmin) ...[
                      const SettingsGroupLabel('Admin'),
                      SettingsGroup(
                        children: [
                          SettingsTile(
                            icon: Icons.gavel_rounded,
                            title: 'Disputed jobs',
                            subtitle: 'Review and resolve open disputes',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const AdminDisputesScreen()),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SettingsGroupLabel('Appearance'),
                    const SettingsGroup(children: [AppearanceTile()]),
                    const SettingsGroupLabel('Support'),
                    SettingsGroup(
                      children: [
                        SettingsTile(
                          icon: Icons.help_outline_rounded,
                          title: 'Help / Report a Problem',
                          onTap: () => ScaffoldMessenger.of(context)
                              .showSnackBar(const SnackBar(content: Text('Help isn\'t available yet.'))),
                        ),
                        SettingsTile(
                          icon: Icons.privacy_tip_outlined,
                          title: 'Privacy Policy',
                          onTap: () => ScaffoldMessenger.of(context)
                              .showSnackBar(const SnackBar(content: Text('Privacy Policy isn\'t available yet.'))),
                        ),
                        SettingsTile(
                          icon: Icons.description_outlined,
                          title: 'Terms & Conditions',
                          onTap: () => ScaffoldMessenger.of(context)
                              .showSnackBar(const SnackBar(content: Text('Terms aren\'t available yet.'))),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    SahayogDestructiveButton(
                      label: 'Log out',
                      icon: Icons.logout_rounded,
                      onPressed: () => _logout(ref),
                    ),
                  ],
                ),
                loading: () => const SahayogLoadingState(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load your profile.',
                  onRetry: () => ref.invalidate(currentUserProvider),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
