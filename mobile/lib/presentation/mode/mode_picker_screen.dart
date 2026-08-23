import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_theme.dart';
import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_button.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_logo.dart';
import 'package:sahayog_mobile/presentation/mode/mode_providers.dart';

/// Shown once, right after login/register, whenever no mode is stored yet
/// for this device. A mode switcher on [HomeScreen] handles changing it
/// afterward, so this screen never needs to be revisited by that flow.
class ModePickerScreen extends ConsumerWidget {
  const ModePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: AppTheme.screenPadding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SahayogLogo(size: 72),
                const SizedBox(height: 40),
                Text('What do you want to do?', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: SahayogPrimaryButton(
                    label: 'Buy — post a job',
                    onPressed: () => ref.read(activeModeProvider.notifier).setMode(MarketplaceMode.buy),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => ref.read(activeModeProvider.notifier).setMode(MarketplaceMode.sell),
                    child: const Text('Sell — find work'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
