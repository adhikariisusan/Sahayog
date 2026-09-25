import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/push_notification_service.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/presentation/admin/admin_disputes_screen.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/session_reset.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/domain/entities/participant.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_attachment_gallery.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_avatar.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/location/location_picker_screen.dart';
import 'package:sahayog_mobile/presentation/location/location_providers.dart';
import 'package:sahayog_mobile/presentation/location/saved_addresses_screen.dart';
import 'package:sahayog_mobile/presentation/profile/profile_stats_section.dart';
import 'package:sahayog_mobile/presentation/profile/security_questions_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_services_screen.dart';
import 'package:sahayog_mobile/presentation/rewards/wallet_screen.dart';
import 'package:sahayog_mobile/presentation/settings/settings_group.dart';
import 'package:sahayog_mobile/presentation/settings/settings_screen.dart';

/// Profile, organised as grouped sections rather than one long list, so
/// account details, provider tools and support stay visually separate.
///
/// "Who you are and what you've done" — how the app *behaves* (password,
/// notifications, theme, permissions) lives one level down, on
/// [SettingsScreen], reached from the tile below.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _setMyLocation(BuildContext context, WidgetRef ref) async {
    final picked = await Navigator.of(context).push<PickedLocation>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (picked == null) return;

    try {
      await ref
          .read(locationRepositoryProvider)
          .updateMyLocation(latitude: picked.latitude, longitude: picked.longitude);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Location updated.')));
      }
    } catch (error) {
      if (context.mounted) {
        final message = error is AppFailure ? error.message : 'Unable to update your location. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  /// Sets the picture other people see next to your name — a real upload
  /// (camera/gallery, via the same picker Job attachments use) rather than
  /// pasting a URL, now that a real object-storage pipeline exists for it.
  Future<void> _pickAndUploadAvatar(BuildContext context, WidgetRef ref) async {
    final picked = await pickAttachmentSource(context);
    if (picked == null || !context.mounted) return;

    try {
      final bytes = await picked.readAsBytes();
      await ref.read(userRepositoryProvider).uploadAvatar(
            bytes: bytes,
            fileName: picked.name,
            mimeType: picked.mimeType ?? 'image/jpeg',
          );
      ref.invalidate(currentUserProvider);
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

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    // Every other consequential action in this app (cancel a request,
    // raise a dispute, withdraw an offer) is behind a confirm dialog — a
    // bare one-tap logout was the one exception, and the easiest of all of
    // them to hit by accident.
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text("You'll need to log in again to use Sahayog."),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
          SahayogDestructiveButton(
            label: 'Log out',
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    // Before the auth token is cleared below — unregistering needs it.
    await ref.read(pushNotificationServiceProvider).unregisterCurrentToken(ref);
    await ref.read(authRepositoryProvider).logout();
    // The token is gone, but most of these providers are plain
    // (non-autoDispose) and would happily keep serving this account's
    // cached profile, jobs, offers and — most visibly — its notifications
    // and red dots to whoever signs in next. Same shared list as the
    // login/register path, so the two can't drift apart.
    resetSessionScopedProviders(ref.container);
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
            SahayogAppBar(
              title: 'Profile',
              showBack: !isRoot,
              actions: [
                SahayogCircleButton(
                  icon: Icons.settings_outlined,
                  semanticLabel: 'Settings',
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                ),
              ],
            ),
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
                      child: Column(
                        children: [
                          Row(
                            children: [
                              // The same avatar the other party sees in a chat
                              // header, shown here so a person can tell what
                              // they look like to the people they work with.
                              InkWell(
                                borderRadius: BorderRadius.circular(999),
                                onTap: () => _pickAndUploadAvatar(context, ref),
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
                                      size: 72,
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
                                          Icons.camera_alt_rounded,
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
                                    const SizedBox(height: AppSpacing.xs),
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
                          const SizedBox(height: AppSpacing.lg),
                          Divider(height: 1, color: context.colors.borderSoft),
                          const SizedBox(height: AppSpacing.md),
                          Row(
                            children: [
                              Icon(Icons.email_outlined, size: 16, color: context.colors.textMuted),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  user.email,
                                  style: Theme.of(context).textTheme.bodyMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          if (user.phoneNumber.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Icon(Icons.phone_outlined, size: 16, color: context.colors.textMuted),
                                const SizedBox(width: AppSpacing.sm),
                                Text(user.phoneNumber, style: Theme.of(context).textTheme.bodyMedium),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SettingsGroupLabel('Your activity'),
                    const ProfileStatsSection(),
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
                            onTap: () => _setMyLocation(context, ref),
                          ),
                        ],
                      ),
                    ],
                    const SettingsGroupLabel('Requests'),
                    SettingsGroup(
                      children: [
                        SettingsTile(
                          icon: Icons.bookmark_border_rounded,
                          title: 'Saved addresses',
                          subtitle: 'Reuse a saved location when you post a request',
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => const SavedAddressesScreen())),
                        ),
                      ],
                    ),
                    const SettingsGroupLabel('Security'),
                    SettingsGroup(
                      children: [
                        SettingsTile(
                          icon: Icons.shield_outlined,
                          title: 'Account recovery',
                          subtitle: 'Set up security questions in case you forget your password',
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => const SecurityQuestionsScreen())),
                        ),
                      ],
                    ),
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
                    const SettingsGroupLabel('App'),
                    SettingsGroup(
                      children: [
                        SettingsTile(
                          icon: Icons.settings_outlined,
                          title: 'Settings',
                          subtitle: 'Password, notifications, permissions, theme',
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
                        ),
                      ],
                    ),
                    // Help/Privacy/Terms deliberately removed (2026-09-23):
                    // none had real content behind them — every tap just
                    // showed "isn't available yet." A settings row that
                    // does nothing reads as broken, not as upcoming; add
                    // this section back once there's something real to
                    // link to.
                    const SizedBox(height: AppSpacing.xxl),
                    SahayogDestructiveButton(
                      label: 'Log out',
                      icon: Icons.logout_rounded,
                      onPressed: () => _logout(context, ref),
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
