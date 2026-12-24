import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class StripeConfigService {
  static const String _configuredBaseUrl =
      String.fromEnvironment('STRIPE_API_BASE_URL');

  /// Online payment server (Stripe test mode). Local web development on
  /// localhost still uses the Mac server on port 4242, and
  /// --dart-define=STRIPE_API_BASE_URL=... overrides both.
  static const String onlineBaseUrl = 'https://delhinights-payments.vercel.app/delhi';

  static String get baseUrl {
    if (_configuredBaseUrl.isNotEmpty) {
      return _configuredBaseUrl;
    }
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host == 'localhost' || host == '127.0.0.1') {
        return 'http://localhost:4242';
      }
    }
    return onlineBaseUrl;
  }

  static Future<String> fetchPublishableKey() async {
    final configUrl = Uri.parse('$baseUrl/config');
    late final http.Response res;
    try {
      res = await http.get(configUrl).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw StateError(
        'Timed out connecting to the Stripe server at $baseUrl. '
        'Please check your connection and try again.',
      );
    } on http.ClientException catch (error) {
      throw StateError(
        'Cannot reach the Stripe server at $baseUrl. '
        'Details: $error',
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
