import 'chat_message.dart';
import 'id_generator.dart';

class ChatConversation {
  ChatConversation({
    String? id,
    this.title = 'New chat',
    DateTime? updatedAt,
    List<ChatMessage>? messages,
  }) : id = id ?? IdGenerator.next(),
       updatedAt = updatedAt ?? DateTime.now(),
       messages = messages ?? [];

  final String id;
  String title;
  DateTime updatedAt;
  final List<ChatMessage> messages;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'updatedAt': updatedAt.toIso8601String(),
    'messages': messages.map((message) => message.toJson()).toList(),
  };

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    return ChatConversation(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'New chat',
      updatedAt: DateTime.parse(json['updatedAt'] as String),
      messages: (json['messages'] as List<dynamic>? ?? [])
          .map(
            (message) => ChatMessage.fromJson(message as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}
