import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';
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
        title: const Text('Set My Location'),
        // Scrollable so the keyboard can never overflow the dialog: with
        // three fields there is not enough room left on a small phone.
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Used to estimate distance and travel time to jobs. Enter your device GPS coordinates, or any point for testing.',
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

  Future<void> _logout(WidgetRef ref) async {
    await ref.read(authRepositoryProvider).logout();
    // Matches the invalidation list in auth_screen.dart's login/register
    // success path — these are plain (non-autoDispose) providers, so
    // without this the next account to log in would see this account's
    // cached profile/jobs/bids/etc. until each one happened to be
    // invalidated by some unrelated action.
    ref.invalidate(isLoggedInProvider);
    ref.invalidate(currentUserProvider);
    ref.invalidate(myJobsProvider);
    ref.invalidate(providerFeedJobsProvider);
    ref.invalidate(myBidsProvider);
    ref.invalidate(myCategoriesProvider);
    ref.invalidate(myConversationsProvider);
    ref.invalidate(jobConversationProvider);
    ref.invalidate(notificationsProvider);
    ref.invalidate(coinWalletProvider);
    ref.invalidate(coinTransactionsProvider);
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
                          Container(
                            width: 60,
                            height: 60,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: context.colors.brandGradient,
                              ),
                              borderRadius: AppRadius.lgAll,
                            ),
                            child: Text(
                              user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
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
                            title: 'Manage Services',
                            subtitle: 'Choose the work you take on',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const ProviderServicesScreen()),
                            ),
                          ),
                          SettingsTile(
                            icon: Icons.monetization_on_outlined,
                            title: 'Sahayog Coins',
                            subtitle: 'Earnings and rewards',
                            onTap: () => Navigator.of(context)
                                .push(MaterialPageRoute(builder: (_) => const WalletScreen())),
                          ),
                          SettingsTile(
                            icon: Icons.my_location_outlined,
                            title: 'Set My Location',
                            subtitle: 'Used to estimate distance to jobs',
                            onTap: () => _showSetLocationDialog(context, ref),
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
