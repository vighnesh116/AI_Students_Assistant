// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:sample_app/main.dart';

void main() {
  testWidgets('recovers interrupted streamed replies after reload', (
    WidgetTester tester,
  ) async {
    final timestamp = DateTime.utc(2026, 12, 12).toIso8601String();
    SharedPreferences.setMockInitialValues({
      'saved_conversations': jsonEncode([
        {
          'id': 'saved-chat',
          'title': 'Saved chat',
          'updatedAt': timestamp,
          'messages': [
            {
              'id': 'question',
              'text': 'Explain this concept',
              'isUser': true,
              'timestamp': timestamp,
              'isStreaming': false,
            },
            {
              'id': 'question',
              'text': 'Here is the start of the answer',
              'isUser': false,
              'timestamp': timestamp,
              'isStreaming': true,
            },
          ],
        },
      ]),
      'active_conversation_id': 'saved-chat',
    });
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;

    await tester.pumpWidget(const StudentAssistantApp());
    await tester.pumpAndSettle();

    expect(find.text('Here is the start of the answer'), findsOneWidget);
    expect(
      find.text('The response was interrupted. Retry to continue.'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Assistant is thinking...'), findsNothing);

    final preferences = await SharedPreferences.getInstance();
    final savedChats = jsonDecode(
      preferences.getString('saved_conversations')!,
    ) as List<dynamic>;
    final savedMessages =
        (savedChats.single as Map<String, dynamic>)['messages']
            as List<dynamic>;
    expect(
      savedMessages
          .map((message) => (message as Map<String, dynamic>)['id'])
          .toSet(),
      hasLength(2),
    );

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('shows the study chat and empty-state suggestions', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 1;
    await tester.pumpWidget(const StudentAssistantApp());
    await tester.pumpAndSettle();

    expect(find.text('AI Student Assistant'), findsOneWidget);
    expect(find.text('Mathematics'), findsOneWidget);
    expect(find.text('Explain'), findsOneWidget);
    expect(find.text('Explain photosynthesis in simple terms'), findsOneWidget);
    expect(find.text('Quiz me on algebra basics'), findsOneWidget);
    expect(find.text('Summarize the water cycle'), findsOneWidget);

    await tester.tap(find.text('Quiz me on algebra basics'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller?.text,
      'Quiz me on algebra basics',
    );
    expect(
      tester.widget<TextField>(find.byType(TextField).last).autofillHints,
      isEmpty,
    );

    tester.view.physicalSize = const Size(360, 800);
    await tester.pump();
    expect(tester.takeException(), isNull);

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
