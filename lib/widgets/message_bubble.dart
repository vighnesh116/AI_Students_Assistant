import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';

class MessageBubble extends StatelessWidget {
  final ChatMessage message;

  const MessageBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final alignment = message.isUser
        ? Alignment.centerRight
        : Alignment.centerLeft;

    final colors = Theme.of(context).colorScheme;
    final color = message.isUser
        ? colors.primaryContainer
        : colors.secondaryContainer;
    final textColor = message.isUser
        ? colors.onPrimaryContainer
        : colors.onSecondaryContainer;

    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width > 700 ? 620 : 300,
        ),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(12),
              topRight: const Radius.circular(12),
              bottomLeft: message.isUser
                  ? const Radius.circular(12)
                  : Radius.zero,
              bottomRight: message.isUser
                  ? Radius.zero
                  : const Radius.circular(12),
            ),
          ),
          child: Text(
            message.text, // Update if your property is named differently
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: message.isUser
                  ? colors.onPrimaryContainer
                  : colors.onSecondaryContainer,
            ),
          ),
        ),
      ),
    );
  }
}
