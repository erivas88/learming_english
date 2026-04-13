import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

void main() async {
  print('--- Gemini Diagnostic Script ---');
  
  // 1. Load API Key
  try {
    await dotenv.load(fileName: ".env");
    final apiKey = dotenv.env['GEMINI_API_KEY'];
    
    if (apiKey == null || apiKey.isEmpty) {
      print('ERROR: GEMINI_API_KEY not found in .env');
      return;
    }
    
    print('API Key loaded successfully (starts with ${apiKey.substring(0, 5)}...)');
    
    // 2. Test Model availability using v1
    print('\nTesting availability using API v1...');
    final modelV1 = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: apiKey,
      requestOptions: const RequestOptions(apiVersion: 'v1'),
    );
    
    try {
      final response = await modelV1.generateContent([Content.text('Hi')]);
      print('SUCCESS (v1): Response received: ${response.text?.trim()}');
    } catch (e) {
      print('FAILED (v1): $e');
    }

    // 3. Test Model availability using v1beta
    print('\nTesting availability using API v1beta...');
    final modelBeta = GenerativeModel(
      model: 'gemini-1.5-flash',
      apiKey: apiKey,
      requestOptions: const RequestOptions(apiVersion: 'v1beta'),
    );
    
    try {
      final response = await modelBeta.generateContent([Content.text('Hi')]);
      print('SUCCESS (v1beta): Response received: ${response.text?.trim()}');
    } catch (e) {
      print('FAILED (v1beta): $e');
    }

    // 4. Test with 'gemini-1.5-flash-latest'
    print('\nTesting with gemini-1.5-flash-latest...');
    final modelLatest = GenerativeModel(
      model: 'gemini-1.5-flash-latest',
      apiKey: apiKey,
    );
    
    try {
      final response = await modelLatest.generateContent([Content.text('Hi')]);
      print('SUCCESS (latest): Response received: ${response.text?.trim()}');
    } catch (e) {
      print('FAILED (latest): $e');
    }
    
    // 5. Try a fallback model
    print('\nTesting with gemini-pro (fallback)...');
    final modelPro = GenerativeModel(
      model: 'gemini-pro',
      apiKey: apiKey,
    );
    
    try {
      final response = await modelPro.generateContent([Content.text('Hi')]);
      print('SUCCESS (gemini-pro): Response received: ${response.text?.trim()}');
    } catch (e) {
      print('FAILED (gemini-pro): $e');
    }

  } catch (e) {
    print('GLOBAL ERROR: $e');
  }
}
