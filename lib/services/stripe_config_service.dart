import 'dart:convert';
import 'package:http/http.dart' as http;

class StripeConfigService {
  static String baseUrl = 'http://localhost:4242';

  static Future<String> fetchPublishableKey() async {
    final res = await http.get(Uri.parse('$baseUrl/config'));
    if (res.statusCode != 200) {
      throw Exception('Failed to load Stripe config');
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final key = data['publishableKey'] as String?;
    if (key == null || key.isEmpty) {
      throw Exception('Invalid publishable key');
    }
    return key;
  }
}
