import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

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
              if (user.isProvider)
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
                  ref.invalidate(isLoggedInProvider);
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
