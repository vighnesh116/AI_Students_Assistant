import 'dart:convert';

import 'package:http/http.dart' as http;

class AiService {
  AiService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;
  static const String _url = 'https://openrouter.ai/api/v1/chat/completions';

  Future<String> sendMessage(
    String message, {
    List<Map<String, String>>? context,
  }) async {
    const apiKey = String.fromEnvironment('OPENROUTER_API_KEY');
    if (apiKey.isEmpty) {
      throw const AiException('OPENROUTER_API_KEY is missing.');
    }

    final messages = <Map<String, String>>[
      const {
        'role': 'system',
        'content': 'You are a helpful assistant. Explain TOC in simple terms to a student.',
      },
      ...?context,
      {'role': 'user', 'content': message},
    ];

    final response = await _client.post(
      Uri.parse(_url),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $apiKey',
        'Http-Referer': 'https://localhost:3000',
        'X-Title':
            'AI Student Assistant', // OpenRouter uses X-Title for app names
      },
      body: jsonEncode({
        'model': 'openrouter/free',
        'messages': messages,
        'temperature': 0.7,
      }),
    );

    if (response.statusCode != 200) {
      throw AiException(
        'Failed to get AI response: ${response.statusCode} ${response.reasonPhrase}',
      );
    }

    final jsonResponse = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = jsonResponse['choices'] as List<dynamic>?;

    if (choices == null || choices.isEmpty) {
      throw const AiException('AI response is empty or malformed.');
    }

    final firstChoice = choices.first as Map<String, dynamic>;
    final messageMap = firstChoice['message'] as Map<String, dynamic>?;
    final text = messageMap?['content']?.toString().trim();

    if (text == null || text.isEmpty) {
      throw const AiException('AI response content is empty.');
    }

    return text;
  }
}

/// Describes an AI request failure that can be shown to the student.
class AiException implements Exception {
  const AiException(this.message);

  final String message;

  @override
  String toString() => message;
}
