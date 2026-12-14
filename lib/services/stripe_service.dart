import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'stripe_config_service.dart';

class StripeService {
  static final StripeService _instance = StripeService._internal();
  factory StripeService() => _instance;
  StripeService._internal();

  // Initialize Stripe configuration
  static Future<void> init() async {
    final publishableKey = await StripeConfigService.fetchPublishableKey();
    Stripe.publishableKey = publishableKey;
    await Stripe.instance.applySettings();
  }

  // Create payment intent and initialize payment sheet
  static Future<Map<String, dynamic>> initPaymentSheet({
    required double amount,
    required String currency,
    required String customerEmail,
    required String customerName,
  }) async {
    try {
      // Use unified handling for all platforms
      final url = Uri.parse('${StripeConfigService.baseUrl}/create-payment-sheet');
      final res = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'amount': (amount * 100).round(),
          'currency': currency,
          'customer_email': customerEmail,
          'customer_name': customerName,
        }),
      );
      if (res.statusCode != 200) {
        throw Exception('Failed to initialize payment sheet');
      }
      final data = json.decode(res.body) as Map<String, dynamic>;

      await Stripe.instance.initPaymentSheet(
        paymentSheetParameters: SetupPaymentSheetParameters(
          paymentIntentClientSecret: data['paymentIntent'] as String,
          merchantDisplayName: 'Delhi Nights Restaurant',
          customerId: data['customer'] as String?,
          customerEphemeralKeySecret: data['ephemeralKey'] as String?,
          style: ThemeMode.system,
          billingDetails: BillingDetails(
            name: customerName,
            email: customerEmail,
            address: const Address(
              city: null,
              country: 'AU',
              line1: null,
              line2: null,
              postalCode: null,
              state: null,
            ),
          ),
        ),
      );

      return {
        'success': true,
        'platform': kIsWeb ? 'web' : 'mobile',
      };
    } catch (e) {
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }


  // Create a PaymentIntent for the embedded CardFormField.
  static Future<Map<String, dynamic>> createEmbeddedCardPayment({
    required double amount,
    required String currency,
    required String customerEmail,
    required String customerName,
  }) async {
    try {
      final url = Uri.parse('${StripeConfigService.baseUrl}/create-payment-sheet');
      final res = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'amount': (amount * 100).round(),
          'currency': currency,
          'customer_email': customerEmail,
          'customer_name': customerName,
        }),
      );
      if (res.statusCode != 200) {
        throw Exception('Failed to prepare card payment');
      }
      final data = json.decode(res.body) as Map<String, dynamic>;
      return {
        'success': true,
        'clientSecret': data['paymentIntent'] as String?,
        'customer': data['customer'] as String?,
      };
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  // Confirm the PaymentIntent using the embedded CardFormField details.
  static Future<Map<String, dynamic>> confirmEmbeddedCardPayment({
    required String clientSecret,
    required String customerEmail,
    required String customerName,
  }) async {
    try {
      final paymentIntent = await Stripe.instance.confirmPayment(
        paymentIntentClientSecret: clientSecret,
        data: PaymentMethodParams.card(
          paymentMethodData: PaymentMethodData(
            billingDetails: BillingDetails(
              name: customerName,
              email: customerEmail,
              address: const Address(
              city: null,
              country: 'AU',
              line1: null,
              line2: null,
              postalCode: null,
              state: null,
            ),
            ),
          ),
        ),
      );
      final succeeded =
          paymentIntent.status.toString().toLowerCase().contains('succeeded');
      return {
        'success': succeeded,
        'payment_intent': paymentIntent,
        'status': paymentIntent.status.toString(),
        if (!succeeded) 'error': 'Payment was not completed.',
      };
    } on StripeException catch (e) {
      return {
        'success': false,
        'error': e.error.localizedMessage ?? 'Payment failed',
        'status': 'failed',
      };
    } catch (e) {
      return {'success': false, 'error': e.toString(), 'status': 'failed'};
    }
  }

  // Handle payment confirmation
  static Future<Map<String, dynamic>> confirmPayment() async {
    try {
      if (!kIsWeb) {
        // Native platforms - use native payment sheet
        final paymentIntent = await Stripe.instance.presentPaymentSheet();
        return {
          'success': true,
          'payment_intent': paymentIntent,
          'status': 'succeeded',
        };
      } else {
        // Web platforms - use web-based approach
        return {
          'success': true,
          'status': 'succeeded',
          'note': 'Web platform payment simulated',
        };
      }
    } on StripeException catch (e) {
      return {
        'success': false,
        'error': e.error.localizedMessage ?? 'Payment failed',
        'status': 'failed',
      };
    } catch (e, stackTrace) {
      print('Stripe.confirmPayment error: $e\nStackTrace: $stackTrace');
      return {
        'success': false,
        'error': e.toString(),
        'status': 'failed',
      };
    }
  }

  static Future<Map<String, dynamic>> _createPaymentIntent({
    required double amount,
    required String currency,
    required String customerEmail,
    required String customerName,
  }) async {
    final url = Uri.parse('${StripeConfigService.baseUrl}/payment-intents');
    final res = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode({
        'amount': (amount * 100).round(),
        'currency': currency,
        'customer_email': customerEmail,
        'customer_name': customerName,
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Failed to create payment intent');
    }
    return json.decode(res.body) as Map<String, dynamic>;
  }

  // Handle payment error
  static void showPaymentError(BuildContext context, String error) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment Error: $error'),
        backgroundColor: Colors.red,
      ),
    );
  }

  // Show payment success
  static void showPaymentSuccess(BuildContext context, {VoidCallback? onPressed}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Payment Successful!'),
        backgroundColor: Colors.green,
        action: SnackBarAction(
          label: 'OK',
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            if (onPressed != null) onPressed();
          },
        ),
      ),
    );
  }
}
