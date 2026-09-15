class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
    this.isSystem = false,
    this.createdAt,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;

  /// Written by the app, not typed by a person — the line recording the
  /// agreed price, or a status change. Rendered as a centred notice rather
  /// than a chat bubble, and never attributed to anybody.
  final bool isSystem;

  /// When this message was sent — the server's own `created_at` for
  /// anything the server has actually returned (REST or the WebSocket),
  /// or the device's local clock for a message this screen just sent
  /// optimistically and hasn't heard back about yet (see chat_screen.dart),
  /// replaced with the real value the moment the send confirms. Nullable
  /// only so old/malformed data can't crash rendering; in practice always set.
  final DateTime? createdAt;
}
