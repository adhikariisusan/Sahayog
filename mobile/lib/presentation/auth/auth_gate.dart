import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/auth/auth_screen.dart';
import 'package:sahayog_mobile/presentation/auth/user_providers.dart';
import 'package:sahayog_mobile/presentation/client/client_shell.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';
import 'package:sahayog_mobile/presentation/provider/provider_shell.dart';

/// Root of the app's widget tree, below `ProviderScope`. Shows `AuthScreen`
/// until a token is stored, then routes into the CLIENT or PROVIDER
/// experience based on the account's real backend role — there is no
/// separate device-level "mode" to choose. Rebuilds automatically whenever
/// `isLoggedInProvider` is invalidated (login, register, logout).
class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  /// Stable route name given to every `MaterialPageRoute` that pushes this
  /// widget (see `splash_screen.dart` and `auth_screen.dart`). Lets a deep
  /// push flow (e.g. the multi-step "create request" flow) pop back to the
  /// authenticated home with `Navigator.popUntil(ModalRoute.withName(...))`
  /// instead of `route.isFirst`, which pops past AuthGate entirely and back
  /// to the pre-login onboarding screen — the actual cause of what looked
  /// like an unexpected logout after posting a job.
  static const routeName = '/home';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoggedInAsync = ref.watch(isLoggedInProvider);

    // Falls back to CLIENT wording if we land here without having gone
    // through RoleSelectionScreen (e.g. a session expiring mid-use) —
    // harmless, since login itself doesn't use the role at all.
    return isLoggedInAsync.when(
      data: (isLoggedIn) => isLoggedIn ? const _RoleGate() : const AuthScreen(role: 'CLIENT'),
      // A bare Scaffold here (as this used to be) skips SahayogScaffold's
      // themed background and status-bar treatment — invisible in light
      // mode, but a visible flash of the wrong color in dark mode, on the
      // one screen every single app launch passes through.
      loading: () => const SahayogScaffold(
        gradient: true,
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      ),
      // Failing to *read* the stored token is not the same as having no
      // token. Secure storage can throw transiently (locked keychain, a
      // cold start race), and treating that as a logout drops a signed-in
      // user on the login screen with their session still perfectly valid.
      // A genuine logout arrives as `isLoggedIn == false`, or as a real 401
      // handled by SessionAwareHttpClient — not as an error here.
      error: (error, stackTrace) => SahayogScaffold(
        gradient: true,
        body: SafeArea(
          child: SahayogErrorState.forError(
            error,
            fallback: 'Unable to check your session.',
            onRetry: () => ref.invalidate(isLoggedInProvider),
          ),
        ),
      ),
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
      loading: () => const SahayogScaffold(
        gradient: true,
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      ),
      // A failed `GET /users/me` (a network hiccup, a slow/timed-out
      // request, a transient backend error — anything that isn't actually
      // an invalid/expired token) is NOT the same thing as being logged
      // out. A real 401 is already handled correctly, independently of
      // this widget, by SessionAwareHttpClient's onUnauthorized callback:
      // it clears the stored token and invalidates isLoggedInProvider,
      // which makes AuthGate itself (one level up) show AuthScreen for a
      // *genuine* logout. Falling back to AuthScreen here on ANY error —
      // as this used to do — made a merely transient failure look exactly
      // like being logged out, even though the token was still valid and
      // the user was never actually signed out. Offer a retry instead.
      error: (error, stackTrace) => SahayogScaffold(
        gradient: true,
        body: SafeArea(
          child: SahayogErrorState.forError(
            error,
            fallback: 'Unable to load your profile.',
            onRetry: () => ref.invalidate(currentUserProvider),
          ),
        ),
      ),
    );
  }
}
