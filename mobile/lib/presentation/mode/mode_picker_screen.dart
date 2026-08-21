import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/domain/entities/marketplace_mode.dart';
import 'package:sahayog_mobile/presentation/mode/mode_providers.dart';

/// Shown once, right after login/register, whenever no mode is stored yet
/// for this device. A mode switcher on [HomeScreen] handles changing it
/// afterward, so this screen never needs to be revisited by that flow.
class ModePickerScreen extends ConsumerWidget {
  const ModePickerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sahayog')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('What do you want to do?', style: TextStyle(fontSize: 20)),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => ref.read(activeModeProvider.notifier).setMode(MarketplaceMode.buy),
                child: const Text('Buy — post a job'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => ref.read(activeModeProvider.notifier).setMode(MarketplaceMode.sell),
                child: const Text('Sell — find work'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
