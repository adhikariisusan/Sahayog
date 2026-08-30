import 'package:flutter/material.dart';
import 'package:sahayog_mobile/presentation/categories/categories_screen.dart';
import 'package:sahayog_mobile/presentation/client/client_home_screen.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_bottom_nav.dart';
import 'package:sahayog_mobile/presentation/messages/messages_screen.dart';
import 'package:sahayog_mobile/presentation/profile/profile_screen.dart';
import 'package:sahayog_mobile/presentation/requests/my_requests_screen.dart';

/// The CLIENT's top-level navigation: Home, Categories, Requests, Messages,
/// Profile. No Buy/Sell concept anywhere — a Client only ever requests
/// services.
class ClientShell extends StatefulWidget {
  const ClientShell({super.key});

  @override
  State<ClientShell> createState() => _ClientShellState();
}

class _ClientShellState extends State<ClientShell> {
  int _index = 0;

  // Built lazily (one screen at a time) rather than via IndexedStack, so
  // switching tabs doesn't fire every tab's network requests up front —
  // the underlying Riverpod providers still cache normally regardless of
  // which widget is currently watching them.
  static const _screens = [
    ClientHomeScreen(),
    CategoriesScreen(),
    MyRequestsScreen(),
    MessagesScreen(),
    ProfileScreen(),
  ];

  static const _items = [
    SahayogNavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
    SahayogNavItem(icon: Icons.grid_view_outlined, activeIcon: Icons.grid_view_rounded, label: 'Categories'),
    SahayogNavItem(icon: Icons.receipt_long_outlined, activeIcon: Icons.receipt_long_rounded, label: 'Requests'),
    SahayogNavItem(icon: Icons.chat_bubble_outline_rounded, activeIcon: Icons.chat_bubble_rounded, label: 'Messages'),
    SahayogNavItem(icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The nav bar floats above the content, so screens pad their scrollables
      // by AppSpacing.navBarClearance rather than being inset by the Scaffold.
      extendBody: true,
      body: _screens[_index],
      bottomNavigationBar: SahayogBottomNavigation(
        items: _items,
        currentIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),
      ),
    );
  }
}
