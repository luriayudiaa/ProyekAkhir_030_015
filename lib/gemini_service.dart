import 'dart:async';
import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;

class GeminiService {
  static String get _apiKey => (dotenv.env['GEMINI_API_KEY'] ?? '').trim();
  static bool get punyaKey => _apiKey.isNotEmpty;

  static const List<String> _models = [
    'gemini-3.5-flash',
    'gemini-3.1-flash-lite',
    'gemini-flash-latest',
    'gemini-2.5-flash-lite',
    'gemini-2.5-flash',
  ];

  static String bersihkanTeks(String text) {
    return text
        .replaceAll(RegExp(r'^\s*#+\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^\s*[-*]\s+', multiLine: true), '') 
        .replaceAll(RegExp(r'\*\*'), '') 
        .replaceAll(RegExp(r'\*'), '') 
        .replaceAll('`', '')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }

  static Future<String> generate({
    required List<Map<String, dynamic>> contents,
    String? systemInstruction,
    bool json = false,
    double? temperature,
  }) async {
    if (!punyaKey) {
      throw Exception('API Key kosong. Pastikan file .env sudah diisi.');
    }

    final payload = <String, dynamic>{'contents': contents};
    if (systemInstruction != null && systemInstruction.trim().isNotEmpty) {
      payload['system_instruction'] = {
        'parts': [
          {'text': systemInstruction}
        ]
      };
    }
    final gen = <String, dynamic>{};
    if (json) gen['response_mime_type'] = 'application/json';
    if (temperature != null) gen['temperature'] = temperature;
    if (gen.isNotEmpty) payload['generationConfig'] = gen;
    final body = jsonEncode(payload);

    String lastError = 'Tidak diketahui';
    const int maxRonde = 3;

    for (int ronde = 0; ronde < maxRonde; ronde++) {
      bool adaYangBisaDiulang = false;

      for (final model in _models) {
        final uri = Uri.parse(
            'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent');
        try {
          final response = await http
              .post(
                uri,
                headers: {
                  'Content-Type': 'application/json',
                  'x-goog-api-key': _apiKey,
                },
                body: body,
              )
              .timeout(const Duration(seconds: 60));

          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
            if (text == null) {
              final reason =
                  data['promptFeedback']?['blockReason'] ?? 'respons kosong';
              throw Exception('Jawaban diblokir/kosong ($reason)');
            }
            return json ? text.toString() : bersihkanTeks(text.toString());
          }

          String msg = 'HTTP ${response.statusCode}';
          try {
            msg =
                '${response.statusCode}: ${jsonDecode(response.body)['error']['message']}';
          } catch (_) {}
          lastError = '[$model] $msg';

          final code = response.statusCode;
          if (code == 503 || code == 500 || code == 429) {
            adaYangBisaDiulang = true;
            continue;
          }
          if (code == 404 ||
              (code == 400 && msg.toLowerCase().contains('model'))) {
            continue;
          }
          throw Exception(lastError);
        } on TimeoutException {
          lastError = '[$model] Timeout, koneksi lambat';
          adaYangBisaDiulang = true;
          continue;
        } on http.ClientException {
          lastError = '[$model] Koneksi internet bermasalah';
          adaYangBisaDiulang = true;
          continue;
        }
      }

      if (!adaYangBisaDiulang) break;
      if (ronde < maxRonde - 1) {
        await Future.delayed(Duration(seconds: 2 * (ronde + 1)));
      }
    }
    throw Exception(lastError);
  }
}