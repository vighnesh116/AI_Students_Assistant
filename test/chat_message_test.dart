import 'package:flutter_test/flutter_test.dart';
import 'package:sample_app/models/chat_conversation.dart';
import 'package:sample_app/models/chat_message.dart';

void main() {
  test('generates distinct IDs for consecutive chat entries', () {
    final question = ChatMessage(text: 'Question', isUser: true);
    final answer = ChatMessage(text: '', isUser: false);
    final conversation = ChatConversation();

    expect(question.id, isNot(answer.id));
    expect(question.id, isNot(conversation.id));
    expect(answer.id, isNot(conversation.id));
  });
}
