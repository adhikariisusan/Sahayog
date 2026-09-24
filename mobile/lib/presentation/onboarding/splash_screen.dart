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

/// A quiet pulse across the three dots — the splash otherwise sits
/// completely still for its full ~2 second minimum display, which reads as
/// frozen rather than loading.
class _SplashDots extends StatefulWidget {
  const _SplashDots();

  @override
  State<_SplashDots> createState() => _SplashDotsState();
}

class _SplashDotsState extends State<_SplashDots> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Each dot pulses through the same curve, offset in time from the next —
  /// a wave passing left to right rather than three dots blinking in unison.
  Animation<double> _opacityFor(double phase) {
    return CurvedAnimation(
      parent: _controller,
      curve: Interval(phase, (phase + 0.6).clamp(0.0, 1.0), curve: Curves.easeInOut),
    ).drive(Tween(begin: 0.35, end: 1.0));
  }

  @override
  Widget build(BuildContext context) {
    late final phases = [0.0, 0.15, 0.3];

    Widget dot(double width, Color color, double phase) => AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Opacity(opacity: _opacityFor(phase).value, child: child),
      child: Container(
        width: width,
        height: 8,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
      ),
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        dot(8, context.colors.border, phases[0]),
        dot(24, context.colors.primary, phases[1]),
        dot(8, context.colors.border, phases[2]),
      ],
    );
  }
}
