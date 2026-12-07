import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';
import '../widgets/message_bubble.dart';

class ChatScreen extends StatelessWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const messages = [
      ChatMessage(text: "Example message 1", isUser: true),
      ChatMessage(text: "Example message 2", isUser: false),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Student Assistant')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: messages.length,
        itemBuilder: (context, index) {
          return MessageBubble(message: messages[index]);
        },
      ),
    );
  }
}
