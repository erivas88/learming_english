import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_tts/flutter_tts.dart';

class GeminiService {
  late GenerativeModel _model;
  final FlutterTts flutterTts = FlutterTts();

  GeminiService() {
    _initAI();
    _initTTS();
  }

  void _initAI() {
    final apiKey = dotenv.env['GEMINI_API_KEY'];
    if (apiKey == null) {
      throw Exception('GEMINI_API_KEY no encontrada en .env');
    }
    _model = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: apiKey,
    );
  }

  Future<void> _initTTS() async {
    await flutterTts.setLanguage("en-US");
    await flutterTts.setSpeechRate(0.5);
    await flutterTts.setVolume(1.0);
    await flutterTts.setPitch(1.0);
  }

  Future<void> speakWord(String word) async {
    await flutterTts.speak(word);
  }

  Future<List<String>> generateSentences(String word) async {
    final prompt = "Generate 3 simple everyday English sentences using the word/phrase '${word}'. Return ONLY the 3 sentences separated by newlines.";
    final content = [Content.text(prompt)];
    
    try {
      final response = await _model.generateContent(content);
      final text = response.text ?? '';
      final sentences = text.split('\n').where((s) => s.trim().isNotEmpty).take(3).toList();
      if (sentences.isEmpty) throw Exception("No sentences generated.");
      return sentences;
    } catch (e) {
      print("Gemini Error: $e");
      rethrow;
    }
  }

  Future<String> classifyWord(String word) async {
    final prompt = "Classify the English word/phrase '$word' into exactly ONE of the following categories: Noun, Verb, Adjective, Phrasal Verb, Idiom. Return ONLY the category name. Do not explain.";
    final content = [Content.text(prompt)];
    try {
      final response = await _model.generateContent(content);
      return response.text?.trim() ?? 'Unknown';
    } catch (e) {
      print("Gemini Classification Error: $e");
      return 'Unknown';
    }
  }

  Future<List<Map<String, dynamic>>> generateQuiz(List<String> words) async {
    final prompt = """
Genera un quiz de opción múltiple en formato JSON estricto para estas palabras: ${words.join(', ')}. 
Retorna un array de objetos JSON. Cada objeto debe tener:
- 'word': la palabra objetivo.
- 'sentence': una oración en inglés con un espacio en blanco '___' para completar.
- 'options': lista de de 4 opciones (strings).
- 'answerIndex': índice (0-3) de la respuesta correcta.

REGLA CRITICA: Retorna SOLO el array JSON crudo, sin bloques de código ```json ni texto adicional.
""";
    final content = [Content.text(prompt)];
    
    try {
      final response = await _model.generateContent(content);
      String text = response.text ?? '[]';
      
      // Improved JSON extraction using regex
      final jsonRegex = RegExp(r'\[[\s\S]*\]');
      final match = jsonRegex.firstMatch(text);
      if (match != null) {
        text = match.group(0)!;
      }
      
      final dynamic decoded = jsonDecode(text);
      if (decoded is List) {
        return List<Map<String, dynamic>>.from(decoded);
      }
      return [];
    } catch (e) {
      print("Gemini Quiz Error: $e");
      rethrow;
    }
  }
}
