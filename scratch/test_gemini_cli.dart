import 'dart:io';
import 'package:google_generative_ai/google_generative_ai.dart';

void main() async {
  print('--- Gemini Diagnostic Script (CLI) ---');
  
  final apiKey = 'AIzaSyDrtJU6d4F_mWuZr2CVSg76kr7R2FDnIHQ';
  
  // 1. Test Model availability using v1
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

  // 2. Test Model availability using v1beta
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

  // 3. Test with 'gemini-1.5-flash-latest'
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
}
