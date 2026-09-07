import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sahayog_mobile/presentation/common/lazy_indexed_stack.dart';
import 'package:sahayog_mobile/presentation/common/responsive.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_bottom_nav.dart';
import 'package:sahayog_mobile/presentation/messages/messages_screen.dart';
import 'package:sahayog_mobile/presentation/notifications/notification_providers.dart';
import 'package:sahayog_mobile/presentation/profile/profile_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_home_screen.dart';
import 'package:sahayog_mobile/presentation/provider/provider_jobs_screen.dart';

/// The PROVIDER's top-level navigation: Find Work, My Jobs, Messages,
/// Profile.
///
/// Finding work and tracking work are separate destinations, because they
/// answer different questions — "what could I take?" and "what do I have to
/// do?". They previously shared one screen behind a Jobs/Pending/Accepted/
/// Completed strip, which made a provider carry the state machine in their
/// head just to find the job they were in the middle of.
///
/// My Jobs and Messages carry a dot when there is something unseen, driven
/// by the server's per-account unread summary.
class ProviderShell extends ConsumerStatefulWidget {
  const ProviderShell({super.key});

  @override
  ConsumerState<ProviderShell> createState() => _ProviderShellState();
}

class _ProviderShellState extends ConsumerState<ProviderShell> {
  int _index = 0;

  // Built lazily on first visit, then kept alive — see LazyIndexedStack.
  static const _screens = [
    ProviderHomeScreen(),
    ProviderJobsScreen(),
    MessagesScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(notificationSummaryProvider).value;
    final hasJobUpdates = (summary?.unreadByJob.isNotEmpty ?? false);
    final hasMessages = summary?.hasUnreadMessages ?? false;

    final items = [
      const SahayogNavItem(
        icon: Icons.search_rounded,
        activeIcon: Icons.saved_search_rounded,
        label: 'Find Work',
      ),
      SahayogNavItem(
        icon: Icons.work_outline_rounded,
        activeIcon: Icons.work_rounded,
        label: 'My Jobs',
        showBadge: hasJobUpdates,
      ),
      SahayogNavItem(
        icon: Icons.chat_bubble_outline_rounded,
        activeIcon: Icons.chat_bubble_rounded,
        label: 'Messages',
        showBadge: hasMessages,
      ),
      const SahayogNavItem(
        icon: Icons.person_outline_rounded,
        activeIcon: Icons.person_rounded,
        label: 'Profile',
      ),
    ];

    return Scaffold(
      extendBody: true,
      body: Responsive.constrain(LazyIndexedStack(index: _index, children: _screens)),
      bottomNavigationBar: Responsive.constrainBar(
        SahayogBottomNavigation(
          items: items,
          currentIndex: _index,
          onDestinationSelected: (index) {
            setState(() => _index = index);
            // Arriving at a list is a good moment to re-check what is
            // actually outstanding, rather than trusting a summary fetched
            // when the app started.
            ref.invalidate(notificationSummaryProvider);
          },
        ),
      ),
    );
  }
}
