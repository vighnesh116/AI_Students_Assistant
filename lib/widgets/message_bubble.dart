import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.fontSize,
    required this.isFavorite,
    this.onCopy,
    this.onFavorite,
    this.onEdit,
    this.onRetry,
  });

  final ChatMessage message;
  final double fontSize;
  final bool isFavorite;
  final VoidCallback? onCopy;
  final VoidCallback? onFavorite;
  final VoidCallback? onEdit;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final alignment = message.isUser
        ? Alignment.centerRight
        : Alignment.centerLeft;

    final colors = Theme.of(context).colorScheme;
    final color = message.isUser
        ? colors.primaryContainer
        : colors.surfaceContainerHighest;

    final bubble = Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width > 700 ? 700 : 320,
        ),
        child: Column(
          crossAxisAlignment: message.isUser
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(message.isUser ? 18 : 4),
                  bottomRight: Radius.circular(message.isUser ? 4 : 18),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.text.isEmpty && message.isStreaming
                        ? 'Assistant is thinking...'
                        : message.text,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: message.isUser
                          ? colors.onPrimaryContainer
                          : colors.onSurfaceVariant,
                      fontSize: fontSize,
                    ),
                  ),
                  if (message.isStreaming && message.text.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    const LinearProgressIndicator(),
                  ],
                  if (message.error != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      message.error!,
                      style: TextStyle(
                        color: colors.error,
                        fontSize: fontSize * 0.85,
                      ),
                    ),
                    if (onRetry != null)
                      TextButton.icon(
                        onPressed: onRetry,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                  ],
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatTime(message.timestamp),
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                if (onCopy != null)
                  IconButton(
                    tooltip: 'Copy response',
                    visualDensity: VisualDensity.compact,
                    onPressed: onCopy,
                    icon: const Icon(Icons.copy_outlined, size: 18),
                  ),
                if (onFavorite != null)
                  IconButton(
                    tooltip: isFavorite ? 'Remove favorite' : 'Save favorite',
                    visualDensity: VisualDensity.compact,
                    onPressed: onFavorite,
                    icon: Icon(
                      isFavorite ? Icons.bookmark : Icons.bookmark_border,
                      size: 18,
                    ),
                  ),
                if (onEdit != null)
                  IconButton(
                    tooltip: 'Edit question',
                    visualDensity: VisualDensity.compact,
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                  ),
              ],
            ),
          ],
        ),
      ),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) => Opacity(
        opacity: value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - value)),
          child: child,
        ),
      ),
      child: bubble,
    );
  }

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }
}
