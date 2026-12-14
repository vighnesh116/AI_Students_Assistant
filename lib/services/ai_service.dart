import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/study_mode.dart';

class AiService {
  AiService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  static const String _url = 'https://openrouter.ai/api/v1/chat/completions';

  Stream<String> streamMessage(
    String message, {
    List<Map<String, String>>? context,
    required String subject,
    required StudyMode mode,
  }) async* {
    const apiKey = String.fromEnvironment('OPENROUTER_API_KEY');
    if (apiKey.isEmpty) {
      throw const AiException('OPENROUTER_API_KEY is missing.');
    }

    final messages = <Map<String, String>>[
      {
        'role': 'system',
        'content':
            'You are a helpful AI study assistant. The student is studying '
            '$subject. ${mode.instruction} Keep responses age-appropriate, '
            'accurate, and encouraging.',
      },
      ...?context,
      {'role': 'user', 'content': message},
    ];

    final request = http.Request('POST', Uri.parse(_url))
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
        'Http-Referer': Uri.base.origin,
        'X-Title': 'AI Student Assistant',
      })
      ..body = jsonEncode({
        'model': 'openrouter/free',
        'messages': messages,
        'temperature': 0.7,
        'stream': true,
      });

    final response = await _client.send(request);
    if (response.statusCode != 200) {
      final details = await response.stream.bytesToString();
      throw AiException(
        'Failed to get AI response: ${response.statusCode} '
        '${response.reasonPhrase}${details.isEmpty ? '' : ' — $details'}',
      );
    }

    var receivedContent = false;
    await for (final line
        in response.stream
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (!line.startsWith('data:')) continue;
      final data = line.substring(5).trim();
      if (data == '[DONE]') break;

      final decoded = jsonDecode(data) as Map<String, dynamic>;
      final choices = decoded['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) continue;

      final choice = choices.first as Map<String, dynamic>;
      final delta = choice['delta'] as Map<String, dynamic>?;
      final content = delta?['content'];
      if (content is String && content.isNotEmpty) {
        receivedContent = true;
        yield content;
      }
    }

    if (!receivedContent) {
      throw const AiException('AI response is empty or malformed.');
    }
  }
}

/// Describes an AI request failure that can be shown to the student.
class AiException implements Exception {
  const AiException(this.message);

  final String message;

  @override
  String toString() => message;
}
