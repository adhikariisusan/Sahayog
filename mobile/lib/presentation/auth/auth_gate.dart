import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/home/home_screen.dart';

/// Root of the app's widget tree, below `ProviderScope`. Shows `HomeScreen`
/// once a token is stored, `AuthScreen` otherwise. Rebuilds automatically
/// whenever `isLoggedInProvider` is invalidated (login, register, logout).
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoggedInAsync = ref.watch(isLoggedInProvider);

    return isLoggedInAsync.when(
      data: (isLoggedIn) => isLoggedIn ? const HomeScreen() : const AuthScreen(),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (error, stackTrace) => const AuthScreen(),
    );
  }
}
