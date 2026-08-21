import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/home/home_screen.dart';
import 'package:sahayog_mobile/presentation/mode/mode_picker_screen.dart';
import 'package:sahayog_mobile/presentation/mode/mode_providers.dart';

/// Root of the app's widget tree, below `ProviderScope`. Shows `AuthScreen`
/// until a token is stored, then `ModePickerScreen` until a buy/sell mode
/// is chosen for this device, then `HomeScreen`. Rebuilds automatically
/// whenever `isLoggedInProvider` is invalidated (login, register, logout).
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoggedInAsync = ref.watch(isLoggedInProvider);

    return isLoggedInAsync.when(
      data: (isLoggedIn) => isLoggedIn ? const _ModeGate() : const AuthScreen(),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stackTrace) => const AuthScreen(),
    );
  }
}

class _ModeGate extends ConsumerWidget {
  const _ModeGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modeAsync = ref.watch(activeModeProvider);

    return modeAsync.when(
      data: (mode) => mode == null ? const ModePickerScreen() : const HomeScreen(),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stackTrace) => const ModePickerScreen(),
    );
  }
}
