import 'dart:convert';
import 'dart:io';

void main() async {
  final apiKey = 'AIzaSyDrtJU6d4F_mWuZr2CVSg76kr7R2FDnIHQ';
  final url = 'https://generativelanguage.googleapis.com/v1beta/models?key=$apiKey';
  
  print('--- Gemini Raw API Diagnostic ---');
  print('URL: https://generativelanguage.googleapis.com/v1beta/models?key=***');
  
  try {
    final client = HttpClient();
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    
    print('Status Code: ${response.statusCode}');
    print('Raw Response Body:');
    print(body);
    
    client.close();
  } catch (e) {
    print('Network Error: $e');
  }
}
