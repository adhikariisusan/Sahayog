import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_dimens.dart';
import 'package:sahayog_mobile/domain/entities/user.dart';
import 'package:sahayog_mobile/domain/failures/app_failure.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_attachment_gallery.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_text_field.dart';
import 'package:sahayog_mobile/presentation/settings/appearance_tile.dart';
import 'package:sahayog_mobile/presentation/settings/change_password_screen.dart';
import 'package:sahayog_mobile/presentation/settings/location_permission_tile.dart';
import 'package:sahayog_mobile/presentation/settings/notification_permission_tile.dart';
import 'package:sahayog_mobile/presentation/settings/settings_group.dart';

/// Everything that changes the account itself, one level below Profile —
/// Profile stays "who you are and what you've done"; this is "how the app
/// behaves for you."
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _showEditNameDialog(BuildContext context, WidgetRef ref, User user) async {
    final controller = TextEditingController(text: user.fullName);
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change name'),
        content: Form(
          key: formKey,
          child: SahayogTextField(
            labelText: 'Full name',
            controller: controller,
            icon: Icons.person_outline,
            validator: (value) => (value == null || value.trim().isEmpty) ? 'Name is required' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          SahayogPrimaryButton(
            label: 'Save',
            size: SahayogButtonSize.compact,
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(context).pop(controller.text.trim());
              }
            },
          ),
        ],
      ),
    );
    if (result == null) return;

    try {
      await ref.read(userRepositoryProvider).updateMe(fullName: result);
      ref.invalidate(currentUserProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name updated.')));
      }
    } catch (error) {
      if (context.mounted) {
        final message = error is AppFailure ? error.message : 'Unable to update your name. Please try again.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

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
            SahayogAppBar(title: 'Settings', showBack: !isRoot),
            Expanded(
              child: userAsync.when(
                data: (user) => ListView(
                  padding: AppSpacing.page.copyWith(
                    top: AppSpacing.sm,
                    bottom: AppSpacing.navBarClearance(context),
                  ),
                  children: [
                    const SettingsGroupLabel('Account'),
                    SettingsGroup(
                      children: [
                        SettingsTile(
                          icon: Icons.badge_outlined,
                          title: 'Change name',
                          subtitle: user.fullName,
                          onTap: () => _showEditNameDialog(context, ref, user),
                        ),
                        SettingsTile(
                          icon: Icons.image_outlined,
                          title: 'Change profile picture',
                          subtitle: 'Update the picture others see',
                          onTap: () => _pickAndUploadAvatar(context, ref),
                        ),
                        SettingsTile(
                          icon: Icons.lock_outline,
                          title: 'Change password',
                          subtitle: 'Requires your current password',
                          onTap: () => Navigator.of(context)
                              .push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
                        ),
                      ],
                    ),
                    const SettingsGroupLabel('Notifications'),
                    const SettingsGroup(children: [NotificationPermissionTile()]),
                    const SettingsGroupLabel('Privacy'),
                    const SettingsGroup(children: [LocationPermissionTile()]),
                    const SettingsGroupLabel('Appearance'),
                    const SettingsGroup(children: [AppearanceTile()]),
                  ],
                ),
                loading: () => const SahayogLoadingState(),
                error: (error, stackTrace) => SahayogErrorState.forError(
                  error,
                  fallback: 'Unable to load settings.',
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
