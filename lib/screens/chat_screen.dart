import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/chat_conversation.dart';
import '../models/id_generator.dart';
import '../models/chat_message.dart';
import '../models/study_mode.dart';
import '../services/ai_service.dart';
import '../widgets/message_bubble.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.isDarkMode,
    required this.onThemeChanged,
  });

  final bool isDarkMode;
  final ValueChanged<bool> onThemeChanged;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  static const _conversationKey = 'saved_conversations';
  static const _favoritesKey = 'saved_favorites';

  final _controller = TextEditingController();
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _aiService = AiService();
  final List<ChatConversation> _conversations = [];
  final List<ChatMessage> _favorites = [];

  String? _activeConversationId;
  String? _editingMessageId;
  String _subject = 'Mathematics';
  String _searchQuery = '';
  double _fontSize = 16;
  StudyMode _studyMode = StudyMode.explain;
  bool _isLoading = false;
  bool _isReady = false;
  bool _searchVisible = false;
  Timer? _streamUiTimer;
  DateTime _lastStreamUiUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  ChatConversation? get _activeConversation {
    for (final conversation in _conversations) {
      if (conversation.id == _activeConversationId) return conversation;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadSavedData();
  }

  @override
  void dispose() {
    _streamUiTimer?.cancel();
    _controller.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedData() async {
    String? loadError;
    var recoveredInterruptedRequest = false;
    var recoveredDuplicateMessageIds = false;
    try {
      final preferences = await SharedPreferences.getInstance();
      final conversationJson = preferences.getString(_conversationKey);
      if (conversationJson != null) {
        final savedConversations =
            jsonDecode(conversationJson) as List<dynamic>;
        _conversations.addAll(
          savedConversations.map(
            (item) => ChatConversation.fromJson(item as Map<String, dynamic>),
          ),
        );
        for (final conversation in _conversations) {
          final seenMessageIds = <String>{};
          for (var index = 0; index < conversation.messages.length; index++) {
            var message = conversation.messages[index];
            if (!seenMessageIds.add(message.id)) {
              message = ChatMessage(
                id: IdGenerator.next(),
                text: message.text,
                isUser: message.isUser,
                timestamp: message.timestamp,
                isStreaming: message.isStreaming,
                error: message.error,
              );
              conversation.messages[index] = message;
              recoveredDuplicateMessageIds = true;
            }
            if (message.isStreaming) {
              conversation.messages[index] = message.copyWith(
                isStreaming: false,
                error: 'The response was interrupted. Retry to continue.',
              );
              recoveredInterruptedRequest = true;
            }
          }
        }
      }

      final favoriteJson = preferences.getString(_favoritesKey);
      if (favoriteJson != null) {
        final savedFavorites = jsonDecode(favoriteJson) as List<dynamic>;
        _favorites.addAll(
          savedFavorites.map(
            (item) => ChatMessage.fromJson(item as Map<String, dynamic>),
          ),
        );
      }

      _activeConversationId = preferences.getString('active_conversation_id');
      _subject = preferences.getString('chat_subject') ?? _subject;
      final savedMode = preferences.getString('study_mode');
      _studyMode = StudyMode.values.firstWhere(
        (mode) => mode.name == savedMode,
        orElse: () => StudyMode.explain,
      );
      _fontSize = preferences.getDouble('chat_font_size') ?? _fontSize;
    } catch (error, stackTrace) {
      loadError = 'Saved chat data could not be loaded: $error';
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
    }

    if (_conversations.isEmpty) {
      final conversation = ChatConversation();
      _conversations.add(conversation);
      _activeConversationId = conversation.id;
    } else if (_activeConversation == null) {
      _activeConversationId = _conversations.first.id;
    }

    if (mounted) {
      setState(() => _isReady = true);
      if (recoveredInterruptedRequest || recoveredDuplicateMessageIds) {
        await _persistData();
      }
      if (loadError != null) _showError(loadError);
      if (recoveredDuplicateMessageIds) {
        _showError(
          'An older chat had a message ID conflict and may be incorrect. '
          'Start a new chat for a clean conversation.',
        );
      }
    }
  }

  Future<void> _persistData() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final conversationsSaved = await preferences.setString(
        _conversationKey,
        jsonEncode(_conversations.map((item) => item.toJson()).toList()),
      );
      final favoritesSaved = await preferences.setString(
        _favoritesKey,
        jsonEncode(_favorites.map((item) => item.toJson()).toList()),
      );
      if (!conversationsSaved || !favoritesSaved) {
        throw StateError('The browser did not save the chat data.');
      }
      final activeId = _activeConversationId;
      if (activeId != null) {
        final activeIdSaved = await preferences.setString(
          'active_conversation_id',
          activeId,
        );
        if (!activeIdSaved) {
          throw StateError('The browser did not save the selected chat.');
        }
      }
    } catch (error) {
      _showError('Could not save your chats on this device: $error');
    }
  }

  Future<void> _persistSettings() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final subjectSaved = await preferences.setString(
        'chat_subject',
        _subject,
      );
      final modeSaved = await preferences.setString(
        'study_mode',
        _studyMode.name,
      );
      final fontSizeSaved = await preferences.setDouble(
        'chat_font_size',
        _fontSize,
      );
      if (!subjectSaved || !modeSaved || !fontSizeSaved) {
        throw StateError('The browser did not save your study settings.');
      }
    } catch (error) {
      _showError('Could not save your study settings: $error');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _createConversation() async {
    final conversation = ChatConversation();
    setState(() {
      _conversations.add(conversation);
      _activeConversationId = conversation.id;
      _editingMessageId = null;
      _controller.clear();
    });
    await _persistData();
  }

  Future<void> _clearConversation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear this conversation?'),
        content: const Text(
          'This will remove all messages in the active chat.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final conversation = _activeConversation;
    if (conversation == null) return;
    setState(() {
      conversation.messages.clear();
      conversation.title = 'New chat';
      conversation.updatedAt = DateTime.now();
      _editingMessageId = null;
    });
    await _persistData();
  }

  Future<void> _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading) return;

    final conversation = _activeConversation;
    if (conversation == null) return;

    int userIndex;
    final editingId = _editingMessageId;
    if (editingId != null) {
      userIndex = conversation.messages.indexWhere(
        (message) => message.id == editingId && message.isUser,
      );
      if (userIndex < 0) {
        setState(() => _editingMessageId = null);
        _showError('That message is no longer available to edit.');
        return;
      }
      final previous = conversation.messages[userIndex];
      conversation.messages[userIndex] = ChatMessage(
        id: previous.id,
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
      );
      conversation.messages.removeRange(
        userIndex + 1,
        conversation.messages.length,
      );
      _editingMessageId = null;
    } else {
      conversation.messages.add(ChatMessage(text: text, isUser: true));
      userIndex = conversation.messages.length - 1;
    }

    final assistantMessage = ChatMessage(
      text: '',
      isUser: false,
      isStreaming: true,
    );
    conversation.messages.add(assistantMessage);
    _prepareConversation(conversation, text, userIndex);
    final requestContext = _contextBefore(conversation, userIndex);

    _controller.clear();
    setState(() => _isLoading = true);
    _scrollToBottom();
    await _persistData();
    await _streamReply(
      conversation: conversation,
      assistantMessageId: assistantMessage.id,
      prompt: text,
      requestContext: requestContext,
    );
  }

  Future<void> _retryMessage(String assistantMessageId) async {
    if (_isLoading) return;
    final conversation = _activeConversation;
    if (conversation == null) return;

    final assistantIndex = conversation.messages.indexWhere(
      (message) => message.id == assistantMessageId && !message.isUser,
    );
    if (assistantIndex <= 0 ||
        !conversation.messages[assistantIndex - 1].isUser) {
      _showError('The original question for this response could not be found.');
      return;
    }

    final userMessage = conversation.messages[assistantIndex - 1];
    final requestContext = _contextBefore(conversation, assistantIndex - 1);
    final replacement = ChatMessage(
      id: assistantMessageId,
      text: '',
      isUser: false,
      isStreaming: true,
    );
    conversation.messages[assistantIndex] = replacement;
    setState(() => _isLoading = true);
    _scrollToBottom();
    await _persistData();
    await _streamReply(
      conversation: conversation,
      assistantMessageId: replacement.id,
      prompt: userMessage.text,
      requestContext: requestContext,
    );
  }

  List<Map<String, String>> _contextBefore(
    ChatConversation conversation,
    int messageIndex,
  ) {
    final previousMessages = conversation.messages
        .take(messageIndex)
        .where((message) => !message.isStreaming && message.error == null)
        .toList();
    final recent = previousMessages.skip(
      previousMessages.length > 6 ? previousMessages.length - 6 : 0,
    );
    return [
      for (final message in recent)
        {
          'role': message.isUser ? 'user' : 'assistant',
          'content': message.text,
        },
    ];
  }

  void _prepareConversation(
    ChatConversation conversation,
    String prompt,
    int userIndex,
  ) {
    conversation.updatedAt = DateTime.now();
    if (conversation.title == 'New chat' || userIndex == 0) {
      conversation.title = prompt.length > 36
          ? '${prompt.substring(0, 33)}...'
          : prompt;
    }
  }

  Future<void> _streamReply({
    required ChatConversation conversation,
    required String assistantMessageId,
    required String prompt,
    required List<Map<String, String>> requestContext,
  }) async {
    var responseText = '';
    try {
      await for (final chunk in _aiService.streamMessage(
        prompt,
        context: requestContext,
        subject: _subject,
        mode: _studyMode,
      )) {
        responseText += chunk;
        final index = conversation.messages.indexWhere(
          (message) => message.id == assistantMessageId,
        );
        if (index < 0) break;
        conversation.messages[index] = conversation.messages[index].copyWith(
          text: responseText,
          isStreaming: true,
          clearError: true,
        );
        if (mounted) {
          _scheduleStreamUiUpdate(conversation.id);
        }
      }
      _finishAssistantMessage(
        conversation,
        assistantMessageId,
        text: responseText,
      );
    } on AiException catch (error) {
      _finishAssistantMessage(
        conversation,
        assistantMessageId,
        text: responseText,
        error: error.message,
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
      _finishAssistantMessage(
        conversation,
        assistantMessageId,
        text: responseText,
        error: 'The response was interrupted. Check your connection and retry.',
      );
    } finally {
      _streamUiTimer?.cancel();
      _streamUiTimer = null;
      if (mounted) setState(() => _isLoading = false);
      conversation.updatedAt = DateTime.now();
      await _persistData();
    }
  }

  void _scheduleStreamUiUpdate(String conversationId) {
    final now = DateTime.now();
    final elapsed = now.difference(_lastStreamUiUpdate);
    if (elapsed >= const Duration(milliseconds: 32)) {
      _streamUiTimer?.cancel();
      _streamUiTimer = null;
      _lastStreamUiUpdate = now;
      setState(() {});
      if (_activeConversationId == conversationId) _scrollToBottom();
      return;
    }

    if (_streamUiTimer != null) return;
    _streamUiTimer = Timer(const Duration(milliseconds: 32) - elapsed, () {
      _streamUiTimer = null;
      if (!mounted) return;
      _lastStreamUiUpdate = DateTime.now();
      setState(() {});
      if (_activeConversationId == conversationId) _scrollToBottom();
    });
  }

  void _finishAssistantMessage(
    ChatConversation conversation,
    String messageId, {
    required String text,
    String? error,
  }) {
    final index = conversation.messages.indexWhere(
      (message) => message.id == messageId,
    );
    if (index < 0) return;
    conversation.messages[index] = conversation.messages[index].copyWith(
      text: text,
      isStreaming: false,
      error: error,
      clearError: error == null,
    );
    if (mounted) setState(() {});
  }

  void _editMessage(ChatMessage message) {
    setState(() {
      _editingMessageId = message.id;
      _controller.text = message.text;
    });
  }

  Future<void> _copyMessage(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Copied to clipboard')));
  }

  Future<void> _toggleFavorite(ChatMessage message) async {
    setState(() {
      final index = _favorites.indexWhere((item) => item.id == message.id);
      if (index >= 0) {
        _favorites.removeAt(index);
      } else {
        _favorites.add(message);
      }
    });
    await _persistData();
  }

  Future<void> _showHistory() async {
    final sortedConversations = [..._conversations]
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(sheetContext).size.height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Chat history',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: sortedConversations.length,
                  itemBuilder: (context, index) {
                    final conversation = sortedConversations[index];
                    return ListTile(
                      leading: const Icon(Icons.chat_bubble_outline),
                      title: Text(conversation.title),
                      subtitle: Text(_formatTime(conversation.updatedAt)),
                      selected: conversation.id == _activeConversationId,
                      onTap: () {
                        setState(() {
                          _activeConversationId = conversation.id;
                          _editingMessageId = null;
                        });
                        Navigator.pop(sheetContext);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showFavorites() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Favorite responses'),
        content: SizedBox(
          width: 520,
          child: _favorites.isEmpty
              ? const Text('Save a helpful assistant response to find it here.')
              : ListView.separated(
                  shrinkWrap: true,
                  itemCount: _favorites.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (context, index) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(_favorites[index].text),
                    subtitle: Text(_formatTime(_favorites[index].timestamp)),
                    trailing: IconButton(
                      tooltip: 'Remove favorite',
                      onPressed: () async {
                        setState(() => _favorites.removeAt(index));
                        await _persistData();
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                          _showFavorites();
                        }
                      },
                      icon: const Icon(Icons.bookmark_remove_outlined),
                    ),
                  ),
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _changeFontSize(double amount) async {
    setState(() => _fontSize = (_fontSize + amount).clamp(14, 24).toDouble());
    await _persistSettings();
  }

  void _toggleSearch() {
    setState(() {
      _searchVisible = !_searchVisible;
      _searchQuery = '';
      _searchController.clear();
    });
  }

  String _formatTime(DateTime time) {
    final local = time.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.school_rounded),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                MediaQuery.sizeOf(context).width < 400
                    ? 'Study Assistant'
                    : 'AI Student Assistant',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Chat history',
            onPressed: _isReady ? _showHistory : null,
            icon: const Icon(Icons.history),
          ),
          PopupMenuButton<String>(
            tooltip: 'More actions',
            onSelected: (action) {
              switch (action) {
                case 'new':
                  _createConversation();
                  break;
                case 'clear':
                  _clearConversation();
                  break;
                case 'favorites':
                  _showFavorites();
                  break;
                case 'theme':
                  widget.onThemeChanged(!widget.isDarkMode);
                  break;
                case 'font_down':
                  _changeFontSize(-1);
                  break;
                case 'font_up':
                  _changeFontSize(1);
                  break;
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'new',
                child: ListTile(
                  leading: Icon(Icons.add_comment_outlined),
                  title: Text('New chat'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'clear',
                child: ListTile(
                  leading: Icon(Icons.delete_outline),
                  title: Text('Clear conversation'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'theme',
                child: ListTile(
                  leading: Icon(Icons.brightness_6_outlined),
                  title: Text('Toggle theme'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'favorites',
                child: ListTile(
                  leading: Icon(Icons.bookmark_outline),
                  title: Text('Favorite responses'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'font_down',
                child: ListTile(
                  leading: Icon(Icons.text_decrease),
                  title: Text('Decrease chat text'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              PopupMenuItem(
                value: 'font_up',
                child: ListTile(
                  leading: Icon(Icons.text_increase),
                  title: Text('Increase chat text'),
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Column(
            children: [
              _buildStudyControls(),
              Expanded(child: _buildMessages()),
              _buildComposer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStudyControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          DropdownButton<String>(
            value: _subject,
            items: const ['Mathematics', 'Science', 'Programming', 'General']
                .map(
                  (subject) =>
                      DropdownMenuItem(value: subject, child: Text(subject)),
                )
                .toList(),
            onChanged: (subject) {
              if (subject == null) return;
              setState(() => _subject = subject);
              _persistSettings();
            },
          ),
          DropdownButton<StudyMode>(
            value: _studyMode,
            items: StudyMode.values
                .map(
                  (mode) =>
                      DropdownMenuItem(value: mode, child: Text(mode.label)),
                )
                .toList(),
            onChanged: (mode) {
              if (mode == null) return;
              setState(() => _studyMode = mode);
              _persistSettings();
            },
          ),
          if (_searchVisible)
            SizedBox(
              width: 230,
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search this chat',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: IconButton(
                    tooltip: 'Close search',
                    onPressed: _toggleSearch,
                    icon: const Icon(Icons.close),
                  ),
                  isDense: true,
                ),
              ),
            )
          else
            IconButton(
              tooltip: 'Search this conversation',
              onPressed: _toggleSearch,
              icon: const Icon(Icons.search),
            ),
        ],
      ),
    );
  }

  Widget _buildMessages() {
    if (!_isReady) {
      return const Center(child: CircularProgressIndicator());
    }
    final conversation = _activeConversation;
    if (conversation == null || conversation.messages.isEmpty) {
      return _emptyState();
    }

    final query = _searchQuery.trim().toLowerCase();
    final visibleMessages = conversation.messages
        .where(
          (message) =>
              query.isEmpty || message.text.toLowerCase().contains(query),
        )
        .toList();
    if (visibleMessages.isEmpty) {
      return const Center(child: Text('No messages match your search.'));
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      itemCount: visibleMessages.length,
      itemBuilder: (context, index) {
        final message = visibleMessages[index];
        final isFavorite = _favorites.any((item) => item.id == message.id);
        return MessageBubble(
          key: ValueKey(message.id),
          message: message,
          fontSize: _fontSize,
          isFavorite: isFavorite,
          onCopy: message.isUser || message.text.isEmpty
              ? null
              : () => _copyMessage(message.text),
          onFavorite: message.isUser || message.text.isEmpty
              ? null
              : () => _toggleFavorite(message),
          onEdit: message.isUser && !_isLoading
              ? () => _editMessage(message)
              : null,
          onRetry: message.error == null || _isLoading
              ? null
              : () => _retryMessage(message.id),
        );
      },
    );
  }

  Widget _emptyState() {
    const suggestions = [
      'Explain photosynthesis in simple terms',
      'Quiz me on algebra basics',
      'Summarize the water cycle',
    ];
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.chat_bubble_outline_rounded,
              size: 60,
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
              'Choose a suggestion or ask a question in your own words.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final suggestion in suggestions)
                  ActionChip(
                    label: Text(suggestion),
                    onPressed: () {
                      _controller.text = suggestion;
                      FocusScope.of(context).unfocus();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_editingMessageId != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _editingMessageId = null;
                      _controller.clear();
                    });
                  },
                  icon: const Icon(Icons.close),
                  label: const Text('Cancel editing'),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 5,
                    textInputAction: TextInputAction.send,
                    autofillHints: const <String>[],
                    onSubmitted: (_) => _sendMessage(),
                    decoration: InputDecoration(
                      hintText: _editingMessageId == null
                          ? 'Ask a study question...'
                          : 'Edit your question...',
                      prefixIcon: const Icon(Icons.edit_outlined),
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
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            _editingMessageId == null
                                ? Icons.send_rounded
                                : Icons.refresh_rounded,
                          ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
