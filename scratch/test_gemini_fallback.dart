import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';

void main() async {
  print('--- Gemini Diagnostic Script (CLI - Fallback) ---');
  
  final apiKey = 'AIzaSyDrtJU6d4F_mWuZr2CVSg76kr7R2FDnIHQ';
  
  // 1. Test gemini-1.0-pro (standard name)
  print('\nTesting availability using gemini-1.0-pro...');
  final modelPro = GenerativeModel(
    model: 'gemini-1.0-pro',
    apiKey: apiKey,
  );
  
  try {
    final response = await modelPro.generateContent([Content.text('Hi')]);
    print('SUCCESS (1.0-pro): Response received: ${response.text?.trim()}');
  } catch (e) {
    print('FAILED (1.0-pro): $e');
  }

  // 2. Test gemini-pro (aliased name)
  print('\nTesting availability using gemini-pro...');
  final modelPro2 = GenerativeModel(
    model: 'gemini-pro',
    apiKey: apiKey,
  );
  
  try {
    final response = await modelPro2.generateContent([Content.text('Hi')]);
    print('SUCCESS (gemini-pro): Response received: ${response.text?.trim()}');
  } catch (e) {
    print('FAILED (gemini-pro): $e');
  }
}
