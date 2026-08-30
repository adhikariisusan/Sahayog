import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/categories/provider_category_providers.dart';
import 'package:sahayog_mobile/presentation/chat/chat_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/jobs/bid_providers.dart';
import 'package:sahayog_mobile/presentation/jobs/job_providers.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/reward_providers.dart';
import 'package:sahayog_mobile/presentation/rewards/wallet_screen.dart';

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
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Used to estimate distance/travel time to jobs. Enter your device GPS coordinates, or any point for testing.',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              SahayogTextField(
                labelText: 'Latitude',
                controller: latController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                validator: (value) => double.tryParse(value ?? '') == null ? 'Enter a valid number' : null,
              ),
              const SizedBox(height: 12),
              SahayogTextField(
                labelText: 'Longitude',
                controller: lngController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                validator: (value) => double.tryParse(value ?? '') == null ? 'Enter a valid number' : null,
              ),
            ],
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: userAsync.when(
          data: (user) => ListView(
            padding: AppTheme.screenPadding.copyWith(top: 24, bottom: 24),
            children: [
              CircleAvatar(
                radius: 36,
                backgroundColor: AppColors.surfaceTint,
                child: Text(
                  user.fullName.isNotEmpty ? user.fullName[0].toUpperCase() : '?',
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: AppColors.accentBlue),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(user.fullName, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(height: 4),
              Center(child: Text(user.email, style: const TextStyle(color: AppColors.textMuted))),
              const SizedBox(height: 6),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceTint,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    user.isProvider ? 'Provider' : 'Client',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.accentBlue),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              if (user.isProvider) ...[
                ListTile(
                  leading: const Icon(Icons.handyman_outlined, color: AppColors.accentBlue),
                  title: const Text('Manage Services'),
                  trailing: const Icon(Icons.chevron_right),
                  contentPadding: EdgeInsets.zero,
                  onTap: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const ProviderServicesScreen())),
                ),
                ListTile(
                  leading: const Icon(Icons.monetization_on_outlined, color: AppColors.accentBlue),
                  title: const Text('Sahayog Coins'),
                  trailing: const Icon(Icons.chevron_right),
                  contentPadding: EdgeInsets.zero,
                  onTap: () =>
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WalletScreen())),
                ),
                ListTile(
                  leading: const Icon(Icons.my_location_outlined, color: AppColors.accentBlue),
                  title: const Text('Set My Location'),
                  trailing: const Icon(Icons.chevron_right),
                  contentPadding: EdgeInsets.zero,
                  onTap: () => _showSetLocationDialog(context, ref),
                ),
              ],
              ListTile(
                leading: const Icon(Icons.help_outline, color: AppColors.accentBlue),
                title: const Text('Help / Report a Problem'),
                trailing: const Icon(Icons.chevron_right),
                contentPadding: EdgeInsets.zero,
                onTap: () => ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Help isn\'t available yet.'))),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(authRepositoryProvider).logout();
                  // Matches the invalidation list in auth_screen.dart's
                  // login/register success path — these are plain
                  // (non-autoDispose) providers, so without this the next
                  // account to log in would see this account's cached
                  // profile/jobs/bids/etc. until each one happened to be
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
                },
                icon: const Icon(Icons.logout),
                label: const Text('Log out'),
              ),
            ],
          ),
          loading: () => const SahayogLoadingState(),
          error: (error, stackTrace) => SahayogErrorState(
            message: 'Unable to load your profile.',
            onRetry: () => ref.invalidate(currentUserProvider),
          ),
        ),
      ),
    );
  }
}
