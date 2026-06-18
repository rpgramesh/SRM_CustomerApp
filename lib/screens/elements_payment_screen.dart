import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../theme/design_tokens.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/stripe_config_service.dart';

class ElementsPaymentScreen extends StatefulWidget {
  const ElementsPaymentScreen({super.key});
  @override
  State<ElementsPaymentScreen> createState() => _ElementsPaymentScreenState();
}

class _ElementsPaymentScreenState extends State<ElementsPaymentScreen> {
  bool _loading = false;
  String? _error;

  Future<void> _startPayment(int amountCents) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!kIsWeb) {
        setState(() {
          _error = 'Web-only payment form';
        });
        return;
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);
    final subtotal = cart.totalAmount;
    const taxRate = 0.08;
    final tax = subtotal * taxRate;
    final total = subtotal + tax;
    final amountCents = (total * 100).toInt();

    return Scaffold(
      appBar: AppBar(title: const Text('Secure Payment')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter your card details'),
            const SizedBox(height: 12),
            if (kIsWeb)
              SizedBox(
                height: 44,
                child: ElevatedButton(
                  onPressed: () {
                    final url = '${StripeConfigService.baseUrl}/checkout?amount=$amountCents&currency=usd&email=customer@example.com';
                    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  child: const Text('Open Secure Card Form'),
                ),
              ),
            const SizedBox(height: 16),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMedium),
                  border: Border.all(color: Colors.red.withOpacity(0.3)),
                ),
                child: Row(children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 12))),
                ]),
              ),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _loading ? null : () async {
                  await _startPayment(amountCents);
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, padding: const EdgeInsets.symmetric(vertical: 16)),
                child: _loading
                    ? const SizedBox(height: 24, width: 24, child: CircularProgressIndicator(strokeWidth: 3, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)))
                    : Text('Pay A\$${total.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
