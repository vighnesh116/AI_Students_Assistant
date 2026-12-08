import 'package:material_ui/material_ui.dart';

import '../models/chat_message.dart';
import '../services/ai_service.dart';
import '../widgets/message_bubble.dart';

/// Displays the current conversation and the message composer.
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

// Keeps messages and request state in memory until the screen is closed.
class _ChatScreenState extends State<ChatScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _aiService = AiService();
  final List<ChatMessage> _messages = [];
  bool _isLoading = false;

  // Releases the input and scroll controllers when the screen is removed.
  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // Sends the question with recent context and displays the reply or an error.
  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading) return;

    final recent = _messages.skip(
      _messages.length > 6 ? _messages.length - 6 : 0,
    );
    final context = [
      for (final message in recent)
        {
          'role': message.isUser ? 'user' : 'assistant',
          'content': message.text,
        },
    ];

    _controller.clear();
    final userMessage = ChatMessage(text: text, isUser: true);

    setState(() {
      _isLoading = true;
      _messages.add(userMessage);
    });
    _scrollToBottom();

    try {
      final reply = await _aiService.sendMessage(text, context: context);
      final assistantMessage = ChatMessage(text: reply, isUser: false);

      if (mounted) setState(() => _messages.add(assistantMessage));
    } on AiException catch (error) {
      await _showError(error.message);
    } catch (_) {
      await _showError('Could not reach the AI. Check your connection.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
      _scrollToBottom();
    }
  }

  // Shows a request error when the screen is still visible.
  Future<void> _showError(String message) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Scrolls to the newest message after the updated list is laid out.
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // Builds the chat screen with its message list and composer.
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.school_rounded),
            SizedBox(width: 8),
            Text('AI Student Assistant'),
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Expanded(child: _buildMessages()),
              _buildComposer(),
            ],
          ),
        ),
      ),
    );
  }

  // Displays messages, an empty state, or an extra loading indicator.
  Widget _buildMessages() {
    if (_messages.isEmpty) return _emptyState();
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      itemCount: _messages.length + (_isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _messages.length) {
          return const Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 3),
              ),
            ),
          );
        }
        return MessageBubble(message: _messages[index]);
      },
    );
  }

  // Suggests what the student can ask before any messages are sent.
  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'How can I help you learn today?',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Ask me to explain a concept, solve a problem, or make a study plan.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // Builds the text input and send button.
  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                decoration: const InputDecoration(
                  hintText: 'Ask a study question...',
                  prefixIcon: Icon(Icons.edit_outlined),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 52,
              width: 52,
              child: FilledButton(
                onPressed: _isLoading ? null : _sendMessage,
                style: FilledButton.styleFrom(
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
