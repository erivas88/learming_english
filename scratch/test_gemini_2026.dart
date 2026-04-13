import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';

void main() async {
  print('--- Gemini 2026 Test ---');
  final apiKey = 'AIzaSyDrtJU6d4F_mWuZr2CVSg76kr7R2FDnIHQ';
  
  final model = GenerativeModel(
    model: 'gemini-2.0-flash',
    apiKey: apiKey,
  );
  
  try {
    final response = await model.generateContent([Content.text('Say "Gemini 2026 connected"')]);
    print('SUCCESS: ${response.text?.trim()}');
  } catch (e) {
    print('FAILED: $e');
  }
}
