class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    this.isSystem = false,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;

  /// Written by the app, not typed by a person — the line recording the
  /// agreed price, or a status change. Rendered as a centred notice rather
  /// than a chat bubble, and never attributed to anybody.
  final bool isSystem;
}
