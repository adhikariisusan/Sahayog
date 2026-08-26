import 'package:flutter/material.dart';
import 'package:sahayog_mobile/presentation/common/sahayog_state_views.dart';

/// Architecture placeholder — there is no messaging backend yet (no model,
/// no endpoint, no real-time transport). Per the "don't fake data" rule,
/// this shows an honest empty state rather than invented conversations.
class MessagesScreen extends StatelessWidget {
  const MessagesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Messages')),
      body: const SafeArea(
        child: SahayogEmptyState(
          icon: Icons.chat_bubble_outline,
          title: 'No messages yet',
          message: 'Conversations with clients and providers will appear here.',
        ),
      ),
    );
  }
}
