import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/client/client_shell.dart';
import 'package:sahayog_mobile/presentation/provider/provider_shell.dart';

/// Root of the app's widget tree, below `ProviderScope`. Shows `AuthScreen`
/// until a token is stored, then routes into the CLIENT or PROVIDER
/// experience based on the account's real backend role — there is no
/// separate device-level "mode" to choose. Rebuilds automatically whenever
/// `isLoggedInProvider` is invalidated (login, register, logout).
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoggedInAsync = ref.watch(isLoggedInProvider);

    // Falls back to CLIENT wording if we land here without having gone
    // through RoleSelectionScreen (e.g. a session expiring mid-use) —
    // harmless, since login itself doesn't use the role at all.
    return isLoggedInAsync.when(
      data: (isLoggedIn) => isLoggedIn ? const _RoleGate() : const AuthScreen(role: 'CLIENT'),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stackTrace) => const AuthScreen(role: 'CLIENT'),
    );
  }
}

class _RoleGate extends ConsumerWidget {
  const _RoleGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);

    return userAsync.when(
      data: (user) => user.isProvider ? const ProviderShell() : const ClientShell(),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stackTrace) => const AuthScreen(role: 'CLIENT'),
    );
  }
}
