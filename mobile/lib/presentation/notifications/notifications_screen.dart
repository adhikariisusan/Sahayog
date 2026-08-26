import 'package:flutter/material.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';

/// Architecture placeholder — there is no notifications backend yet (no
/// model, no endpoint, no push infrastructure). Per the "don't fake data"
/// rule, this shows an honest empty state rather than invented alerts.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Notifications')),
      body: const SafeArea(
        child: SahayogEmptyState(
          icon: Icons.notifications_none,
          title: 'No notifications yet',
          message: 'Updates about your requests and offers will appear here.',
        ),
      ),
    );
  }
}
