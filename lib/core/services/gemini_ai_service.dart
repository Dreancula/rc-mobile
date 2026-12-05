import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import '../database/hive_db.dart';

class GeminiAiService {
  static const String _apiKeyPref = 'gemini_api_key';
  static const String _defaultApiKey = String.fromEnvironment(
    'GEMINI_API_KEY',
    defaultValue: '',
  );
  static const String _model = 'gemini-2.5-flash';
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  static String getApiKey() {
    try {
      final saved = HiveDb.instance.authBox.get(_apiKeyPref) as String?;
      if (saved != null && saved.trim().isNotEmpty) {
        return saved.trim();
      }
    } catch (_) {}
    return _defaultApiKey;
  }

  static Future<void> saveApiKey(String key) async {
    await HiveDb.instance.authBox.put(_apiKeyPref, key.trim());
  }

  static Uri _endpoint() {
    return Uri.parse('$_baseUrl/$_model:generateContent?key=${getApiKey()}');
  }

  /// Generate plain text response from Gemini
  static Future<String> generateText({
    required String prompt,
    String? systemInstruction,
    double temperature = 0.7,
  }) async {
    final body = <String, dynamic>{
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'temperature': temperature,
      },
    };

    if (systemInstruction != null && systemInstruction.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [
          {'text': systemInstruction},
        ],
      };
    }

    final response = await http
        .post(
          _endpoint(),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));

    return _extractTextFromResponse(response);
  }

  /// Generate structured JSON object from Gemini
  static Future<Map<String, dynamic>> generateJson({
    required String prompt,
    String? systemInstruction,
    double temperature = 0.4,
  }) async {
    final body = <String, dynamic>{
      'contents': [
        {
          'role': 'user',
          'parts': [
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'temperature': temperature,
        'responseMimeType': 'application/json',
      },
    };

    if (systemInstruction != null && systemInstruction.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [
          {'text': systemInstruction},
        ],
      };
    }

    final response = await http
        .post(
          _endpoint(),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 35));

    final raw = _extractTextFromResponse(response);
    return _parseJsonObject(raw);
  }

  /// Multi-turn conversation helper for AI Chat Assistant
  static Future<String> chat({
    required List<Map<String, dynamic>> contents,
    String? systemInstruction,
    double temperature = 0.6,
  }) async {
    final body = <String, dynamic>{
      'contents': contents,
      'generationConfig': {
        'temperature': temperature,
      },
    };

    if (systemInstruction != null && systemInstruction.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [
          {'text': systemInstruction},
        ],
      };
    }

    final response = await http
        .post(
          _endpoint(),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));

    return _extractTextFromResponse(response);
  }

  /// Multimodal Vision JSON analysis (for Visual Search & Complaint Triage)
  static Future<Map<String, dynamic>> analyzeImageJson({
    required Uint8List imageBytes,
    required String prompt,
    String mimeType = 'image/jpeg',
    String? systemInstruction,
    double temperature = 0.3,
  }) async {
    final base64Image = base64Encode(imageBytes);
    final body = <String, dynamic>{
      'contents': [
        {
          'role': 'user',
          'parts': [
            {
              'inlineData': {
                'mimeType': mimeType,
                'data': base64Image,
              },
            },
            {'text': prompt},
          ],
        },
      ],
      'generationConfig': {
        'temperature': temperature,
        'responseMimeType': 'application/json',
      },
    };

    if (systemInstruction != null && systemInstruction.isNotEmpty) {
      body['systemInstruction'] = {
        'parts': [
          {'text': systemInstruction},
        ],
      };
    }

    final response = await http
        .post(
          _endpoint(),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 40));

    final raw = _extractTextFromResponse(response);
    return _parseJsonObject(raw);
  }

  static String _extractTextFromResponse(http.Response response) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String detail = 'HTTP ${response.statusCode}';
      try {
        final err = jsonDecode(response.body) as Map<String, dynamic>;
        final msg = err['error']?['message'];
        if (msg != null) detail = msg.toString();
      } catch (_) {}
      throw Exception('Gemini API error: $detail');
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = decoded['candidates'] as List<dynamic>?;
    if (candidates == null || candidates.isEmpty) {
      throw Exception('AI tidak mengembalikan jawaban.');
    }

    final parts = candidates[0]['content']?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      throw Exception('Respons AI kosong.');
    }

    final text = parts.map((p) => p['text']?.toString() ?? '').join().trim();
    if (text.isEmpty) {
      throw Exception('Teks respons AI kosong.');
    }
    return text;
  }

  static Map<String, dynamic> _parseJsonObject(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```json')) {
      cleaned = cleaned.substring(7);
    } else if (cleaned.startsWith('```')) {
      cleaned = cleaned.substring(3);
    }
    if (cleaned.endsWith('```')) {
      cleaned = cleaned.substring(0, cleaned.length - 3);
    }
    cleaned = cleaned.trim();
    final decoded = jsonDecode(cleaned);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    throw Exception('Format JSON dari AI tidak sesuai.');
  }
}
