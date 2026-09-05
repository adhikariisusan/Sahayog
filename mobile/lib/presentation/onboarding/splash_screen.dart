import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/core/theme/app_colors.dart';
import 'package:sahayog_mobile/presentation/auth/auth_gate.dart';
import 'package:sahayog_mobile/presentation/auth/auth_providers.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_logo.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_scaffold.dart';
import 'package:sahayog_mobile/presentation/onboarding/onboarding_screen.dart';

/// First screen on every cold start. Shows the Sahayog mark for a couple of
/// seconds, then hands off:
///  * already logged in -> straight into [AuthGate] (which resolves mode/
///    home on its own), so a returning user never sees onboarding again.
///  * logged out -> [OnboardingScreen], the "Get Started" flow.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _proceed();
  }

  Future<void> _proceed() async {
    final minimumDisplay = Future<void>.delayed(const Duration(seconds: 2));
    var isLoggedIn = false;
    try {
      isLoggedIn = await ref.read(isLoggedInProvider.future);
    } catch (_) {
      isLoggedIn = false;
    }
    await minimumDisplay;
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      isLoggedIn
          ? MaterialPageRoute(
              builder: (_) => const AuthGate(),
              settings: const RouteSettings(name: AuthGate.routeName),
            )
          : MaterialPageRoute(builder: (_) => const OnboardingScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const SahayogScaffold(
      gradient: true,
      body: SafeArea(
        child: Column(
          children: [
            Spacer(flex: 5),
            Center(child: SahayogLogo(size: 110)),
            Spacer(flex: 4),
            _SplashDots(),
            SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _SplashDots extends StatelessWidget {
  const _SplashDots();

  @override
  Widget build(BuildContext context) {
    Widget dot(double width, Color color) => Container(
      width: width,
      height: 8,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [dot(8, context.colors.border), dot(24, context.colors.primary), dot(8, context.colors.border)],
    );
  }
}
