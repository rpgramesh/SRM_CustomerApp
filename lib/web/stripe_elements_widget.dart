import 'dart:convert';
import 'dart:html' as html;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
// ignore: avoid_web_libraries_in_flutter
import '../services/stripe_config_service.dart';

class StripeElementsWidget extends StatefulWidget {
  final int amountCents;
  final String currency;
  final String customerEmail;
  final String? customerName;
  const StripeElementsWidget(
      {super.key,
      required this.amountCents,
      required this.currency,
      required this.customerEmail,
      this.customerName});

  @override
  State<StripeElementsWidget> createState() => _StripeElementsWidgetState();
}

class _StripeElementsWidgetState extends State<StripeElementsWidget> {
  late html.DivElement _container;
  late String _viewType;
  String? _clientSecret;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _container = html.DivElement()..style.width = '100%';
    _viewType =
        'stripe-elements-container-${DateTime.now().millisecondsSinceEpoch}';
    // ignore: undefined_prefixed_name
    ui.platformViewRegistry
        .registerViewFactory(_viewType, (int viewId) => _container);
    WidgetsBinding.instance.addPostFrameCallback((_) => _setup());
  }

  Future<void> _setup() async {
    try {
      final keyRes =
          await http.get(Uri.parse('${StripeConfigService.baseUrl}/config'));
      final key = (json.decode(keyRes.body)
          as Map<String, dynamic>)['publishableKey'] as String;
      final stripe = (html.window as dynamic).Stripe(key);
      final elements = stripe.elements();

      final style = {
        'base': {
          'fontSize': '16px',
          'color': '#32325d',
        },
        'invalid': {
          'color': '#fa755a',
        }
      };

      final cardNumber = elements.create('cardNumber', {'style': style});
      final cardExpiry = elements.create('cardExpiry', {'style': style});
      final cardCvc = elements.create('cardCvc', {'style': style});

      final numberHost = html.DivElement()..id = 'card-number';
      final expiryHost = html.DivElement()..id = 'card-expiry';
      final cvcHost = html.DivElement()..id = 'card-cvc';

      _container.append(numberHost);
      _container.append(expiryHost);
      _container.append(cvcHost);

      cardNumber.mount('#card-number');
      cardExpiry.mount('#card-expiry');
      cardCvc.mount('#card-cvc');

      final res = await http.post(
        Uri.parse('${StripeConfigService.baseUrl}/payment-intents'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'amount': widget.amountCents,
          'currency': widget.currency,
          'customer_email': widget.customerEmail,
          'customer_name': widget.customerName ?? widget.customerEmail,
        }),
      );
      final data = json.decode(res.body) as Map<String, dynamic>;
      _clientSecret = data['client_secret'] as String?;

      final button = html.ButtonElement()
        ..text = 'Pay'
        ..style.marginTop = '12px';
      button.onClick.listen((_) async {
        if (_clientSecret == null) return;
        setState(() {
          _loading = true;
          _error = null;
        });
        try {
          final confirmRes = await stripe.confirmCardPayment(_clientSecret, {
            'payment_method': {
              'card': cardNumber,
              'billing_details': {
                'email': widget.customerEmail,
                'name': widget.customerName ?? widget.customerEmail
              }
            }
          });
          if (confirmRes.error != null) {
            setState(() {
              _error = '${confirmRes.error.message}';
              _loading = false;
            });
            return;
          }
          setState(() {
            _loading = false;
          });
          if (mounted) Navigator.of(context).pop(true);
        } catch (e) {
          setState(() {
            _error = e.toString();
            _loading = false;
          });
        }
      });
      _container.append(button);
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 180, child: HtmlElementView(viewType: _viewType)),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!,
                style: const TextStyle(color: Colors.red, fontSize: 12)),
          ),
      ],
    );
  }
}
