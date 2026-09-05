import 'package:flutter/material.dart';
import 'package:sahayog_mobile/presentation/common/lazy_indexed_stack.dart';
import 'package:sahayog_mobile/presentation/common/responsive.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_bottom_nav.dart';
import 'package:sahayog_mobile/presentation/messages/messages_screen.dart';
import 'package:sahayog_mobile/presentation/profile/profile_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_home_screen.dart';

/// The PROVIDER's top-level navigation: Work (an inbox with an internal
/// Jobs/Pending/Accepted/Completed segmented view — see
/// provider_home_screen.dart), Messages, Profile. No Buy/Sell concept.
///
/// Pending/Accepted/Completed stay *inside* the work inbox rather than
/// becoming their own bottom-nav tabs: they're filters over the same list,
/// and promoting them would make the bar read as a dashboard.
class ProviderShell extends StatefulWidget {
  const ProviderShell({super.key});

  @override
  State<ProviderShell> createState() => _ProviderShellState();
}

class _ProviderShellState extends State<ProviderShell> {
  int _index = 0;

  // Built lazily on first visit, then kept alive — see LazyIndexedStack.
  static const _screens = [ProviderHomeScreen(), MessagesScreen(), ProfileScreen()];

  static const _items = [
    SahayogNavItem(icon: Icons.work_outline_rounded, activeIcon: Icons.work_rounded, label: 'Work'),
    SahayogNavItem(
      icon: Icons.chat_bubble_outline_rounded,
      activeIcon: Icons.chat_bubble_rounded,
      label: 'Messages',
    ),
    SahayogNavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Responsive.constrain(LazyIndexedStack(index: _index, children: _screens)),
      bottomNavigationBar: Responsive.constrainBar(
        SahayogBottomNavigation(
          items: _items,
          currentIndex: _index,
          onDestinationSelected: (index) => setState(() => _index = index),
        ),
      ),
    );
  }
}
