import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class StripeConfigService {
  static const String _configuredBaseUrl =
      String.fromEnvironment('STRIPE_API_BASE_URL');

  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) {
      return _configuredBaseUrl;
    }
    if (kIsWeb ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return 'http://localhost:4242';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:4242';
    }
    return 'http://localhost:4242';
  }

  static Future<String> fetchPublishableKey() async {
    final configUrl = Uri.parse('$baseUrl/config');
    late final http.Response res;
    try {
      res = await http.get(configUrl).timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw StateError(
        'Timed out connecting to the Stripe server at $baseUrl. '
        'Make sure the payment server is running and reachable.',
      );
    } on http.ClientException catch (error) {
      throw StateError(
        'Cannot reach the Stripe server at $baseUrl. Start the server with '
        '`cd server && npm start`, or configure STRIPE_API_BASE_URL for the '
        'deployed payment server. Details: $error',
      );
    }

    if (res.statusCode != 200) {
      throw StateError(
        _errorFromResponse(
          res,
          'Stripe configuration request failed (HTTP ${res.statusCode}).',
        ),
      );
    }
    final data = json.decode(res.body) as Map<String, dynamic>;
    final key = data['publishableKey'] as String?;
    if (key == null || key.isEmpty) {
      throw Exception('Invalid publishable key');
    }
    return key;
  }

  static String _errorFromResponse(http.Response response, String fallback) {
    try {
      final data = json.decode(response.body);
      if (data is Map<String, dynamic> && data['error'] is String) {
        return data['error'] as String;
      }
    } on FormatException {
      // Use the status-based message for non-JSON server responses.
    }
    return fallback;
  }
}
