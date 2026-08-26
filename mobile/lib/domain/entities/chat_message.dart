class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.body,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String body;
}
