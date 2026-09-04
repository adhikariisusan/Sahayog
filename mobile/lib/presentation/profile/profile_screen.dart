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
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: AppColors.brandGradient,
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
                                    color: AppColors.surfaceTint,
                                    borderRadius: BorderRadius.circular(AppRadius.pill),
                                  ),
                                  child: Text(
                                    user.isProvider ? 'Provider' : 'Client',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.accentBlue,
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
                      const SizedBox(height: AppSpacing.xl),
                      const _GroupLabel('Your work'),
                      _SettingsGroup(
                        tiles: [
                          _SettingsTile(
                            icon: Icons.handyman_outlined,
                            title: 'Manage Services',
                            onTap: () =>
                                Navigator.of(context)
                                    .push(MaterialPageRoute(builder: (_) => const ProviderServicesScreen())),
                          ),
                          _SettingsTile(
                            icon: Icons.monetization_on_outlined,
                            title: 'Sahayog Coins',
                            onTap: () =>
                                Navigator.of(context)
                                    .push(MaterialPageRoute(builder: (_) => const WalletScreen())),
                          ),
                          _SettingsTile(
                            icon: Icons.my_location_outlined,
                            title: 'Set My Location',
                            onTap: () => _showSetLocationDialog(context, ref),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    const _GroupLabel('Support'),
                    _SettingsGroup(
                      tiles: [
                        _SettingsTile(
                          icon: Icons.help_outline_rounded,
                          title: 'Help / Report a Problem',
                          onTap: () =>
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(const SnackBar(content: Text('Help isn\'t available yet.'))),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxl),
                    SahayogSecondaryButton(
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

class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.7,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.tiles});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return AppSurface(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            tiles[i],
            if (i != tiles.length - 1)
              const Padding(
                padding: EdgeInsets.only(left: 62),
                child: Divider(height: 1, color: AppColors.borderSoft),
              ),
          ],
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({required this.icon, required this.title, required this.onTap});

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.lg),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(color: AppColors.surfaceTint, borderRadius: AppRadius.smAll),
                child: Icon(icon, color: AppColors.accentBlue, size: 17),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.bodyLarge)),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
