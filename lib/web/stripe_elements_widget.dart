import 'dart:convert';
import 'dart:html' as html;
// ignore: deprecated_member_use
import 'dart:js_util' as js_util;
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
// ignore: avoid_web_libraries_in_flutter
import '../services/stripe_config_service.dart';
import '../services/saved_cards_service.dart';

class StripeElementsWidget extends StatefulWidget {
  final int amountCents;
  final String currency;
  final String customerEmail;
  final String? customerName;
  final ValueChanged<Future<void> Function()>? onSubmitReady;
  final ValueChanged<bool>? onProcessingChanged;
  final ValueChanged<String>? onSetupError;
  final bool setupOnly;
  const StripeElementsWidget(
      {super.key,
      required this.amountCents,
      required this.currency,
      required this.customerEmail,
      this.customerName,
      this.onSubmitReady,
      this.onProcessingChanged,
      this.onSetupError,
      this.setupOnly = false});

  @override
  State<StripeElementsWidget> createState() => _StripeElementsWidgetState();
}

class _StripeElementsWidgetState extends State<StripeElementsWidget> {
  late html.DivElement _container;
  late String _viewType;
  String? _clientSecret;
  bool _loading = true;
  bool _setupFailed = false;
  String? _error;
  late html.InputElement _nameInput;
  late dynamic _stripe;
  late dynamic _cardNumber;
  List<SavedCard> _savedCards = [];
  String? _selectedCardId;
  bool _useNewCard = true;
  bool _saveCard = true;

  @override
  void initState() {
    super.initState();
    _container = html.DivElement()
      ..style.width = '100%'
      ..style.height = '302px'
      ..style.boxSizing = 'border-box';
    _viewType =
        'stripe-elements-container-${DateTime.now().millisecondsSinceEpoch}';
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry
        .registerViewFactory(_viewType, (int viewId) => _container);
    WidgetsBinding.instance.addPostFrameCallback((_) => _setup());
  }

  Future<void> _setup() async {
    try {
      final keyRes = await http
          .get(Uri.parse('${StripeConfigService.baseUrl}/config'))
          .timeout(const Duration(seconds: 15));
      if (keyRes.statusCode != 200) {
        final data = json.decode(keyRes.body) as Map<String, dynamic>?;
        throw StateError(
          data?['error']?.toString() ??
              'Unable to load secure payment configuration.',
        );
      }
      final responseData = json.decode(keyRes.body) as Map<String, dynamic>;
      final key = responseData['publishableKey'] as String?;
      if (key == null || key.isEmpty) {
        throw StateError(
          'Stripe publishable key is missing. Configure STRIPE_PUBLISHABLE_KEY and restart the payment server.',
        );
      }
      await _ensureStripeJsLoaded();
      _stripe = js_util.callMethod(html.window, 'Stripe', [key]);
      final elements = js_util.callMethod(_stripe, 'elements', []);

      final style = {
        'base': {
          'fontSize': '16px',
          'color': '#17212f',
          'fontFamily': 'Arial, sans-serif',
          '::placeholder': {'color': '#aeb5bf'},
        },
        'invalid': {
          'color': '#b3261e',
        }
      };

      _cardNumber = js_util.callMethod(
          elements, 'create', ['cardNumber', js_util.jsify({'style': style})]);
      final cardExpiry = js_util.callMethod(
          elements, 'create', ['cardExpiry', js_util.jsify({'style': style})]);
      final cardCvc = js_util.callMethod(
          elements, 'create', ['cardCvc', js_util.jsify({'style': style})]);

      _container.style
        ..width = '100%'
        ..height = '302px'
        ..boxSizing = 'border-box'
        ..fontFamily = 'Arial, sans-serif';
      final nameField = _buildTextField(
        label: 'Name on card',
        placeholder: 'e.g. Alex Taylor',
        autocomplete: 'cc-name',
      );
      _nameInput = nameField.input;
      _container.append(nameField.wrapper);
      _container.append(_buildStripeField('Card number'));

      final expiryAndCvc = html.DivElement()
        ..style.display = 'grid'
        ..style.setProperty('grid-template-columns', '1fr 1fr')
        ..style.setProperty('gap', '12px');
      expiryAndCvc.append(_buildStripeField('Expiry (MM/YY)'));
      expiryAndCvc.append(_buildStripeField('CVC'));
      _container.append(expiryAndCvc);

      final cardHost = _container.querySelector('#stripe-card-number');
      final expiryHost = _container.querySelector('#stripe-expiry');
      final cvcHost = _container.querySelector('#stripe-cvc');
      js_util.callMethod(_cardNumber, 'mount', [cardHost]);
      js_util.callMethod(cardExpiry, 'mount', [expiryHost]);
      js_util.callMethod(cardCvc, 'mount', [cvcHost]);

      if (!widget.setupOnly && SavedCardsService.isSignedIn) {
        try {
          _savedCards = await SavedCardsService.list();
          if (_savedCards.isNotEmpty) {
            final def = _savedCards.where((c) => c.isDefault);
            _selectedCardId = (def.isNotEmpty ? def.first : _savedCards.first).id;
            _useNewCard = false;
          }
        } catch (_) {
          _savedCards = [];
          _useNewCard = true;
        }
      }
      widget.onSubmitReady?.call(_submitPayment);
      widget.onProcessingChanged?.call(false);
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        final message = _readableError(e);
        setState(() {
          _error = message;
          _loading = false;
          _setupFailed = true;
        });
        widget.onSetupError?.call(message);
      }
    }
  }


  Future<void> _ensureStripeJsLoaded() async {
    if (js_util.hasProperty(html.window, 'Stripe')) return;
    final script = html.ScriptElement()
      ..src = 'https://js.stripe.com/v3'
      ..async = true;
    html.document.head?.append(script);
    await Future.any([
      script.onLoad.first,
      script.onError.first.then(
        (_) => throw StateError(
          'Stripe.js did not load. Check the internet connection, disable any blocker for js.stripe.com, and refresh the page.',
        ),
      ),
    ]).timeout(
      const Duration(seconds: 15),
      onTimeout: () => throw StateError(
        'Stripe.js did not load. Check the internet connection, disable any blocker for js.stripe.com, and refresh the page.',
      ),
    );
    if (!js_util.hasProperty(html.window, 'Stripe')) {
      throw StateError(
        'Stripe.js did not load. Check the internet connection, disable any blocker for js.stripe.com, and refresh the page.',
      );
    }
  }

  String _readableError(Object error) {
    final message = error.toString();
    return message.startsWith('Bad state: ')
        ? message.substring('Bad state: '.length)
        : message;
  }


  Future<void> _payWithSavedCard() async {
    setState(() { _loading = true; _error = null; });
    widget.onProcessingChanged?.call(true);
    try {
      final email = SavedCardsService.currentEmail.isNotEmpty
          ? SavedCardsService.currentEmail
          : widget.customerEmail.trim();
      final response = await http.post(
        Uri.parse('${StripeConfigService.baseUrl}/payment-intents'),
        headers: await SavedCardsService.authHeaders(),
        body: json.encode({
          'amount': widget.amountCents,
          'currency': widget.currency,
          'customer_email': email,
          'paymentMethodId': _selectedCardId,
        }),
      ).timeout(const Duration(seconds: 30));
      final data = json.decode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError(data['error']?.toString() ?? 'Unable to start payment.');
      }
      final secret = data['client_secret'] as String?;
      if (secret == null) throw StateError('Unable to start payment. Please try again.');
      final confirmOptions = js_util.newObject();
      js_util.setProperty(confirmOptions, 'payment_method', _selectedCardId);
      final result = await js_util.promiseToFuture(
        js_util.callMethod(_stripe, 'confirmCardPayment', [secret, confirmOptions]));
      final error = js_util.getProperty(result, 'error');
      if (error != null) throw StateError('${js_util.getProperty(error, 'message')}');
      final pi = js_util.getProperty(result, 'paymentIntent');
      if (pi == null || js_util.getProperty(pi, 'status') != 'succeeded') {
        throw StateError('Payment was not completed. Please try again.');
      }
      if (mounted) {
        Navigator.of(context).pop({'success': true,
          'paymentIntentId': js_util.getProperty(pi, 'id')?.toString()});
      }
    } catch (e) {
      if (mounted) setState(() => _error = _readableError(e));
    } finally {
      if (mounted) { setState(() => _loading = false); widget.onProcessingChanged?.call(false); }
    }
  }

  Future<void> _submitPayment() async {
    if (_loading) return;
    if (!widget.setupOnly && !_useNewCard && _selectedCardId != null) {
      await _payWithSavedCard();
      return;
    }
    final name = _nameInput.value?.trim() ?? '';
    final email = SavedCardsService.currentEmail.isNotEmpty
        ? SavedCardsService.currentEmail
        : widget.customerEmail.trim();
    if (name.isEmpty) {
      setState(() {
        _error = 'Enter the name shown on your card.';
      });
      return;
    }

    setState(() {
      _loading = true;
      _setupFailed = false;
      _error = null;
    });
    widget.onProcessingChanged?.call(true);
    try {
      final response = await http
          .post(
            Uri.parse('${StripeConfigService.baseUrl}${widget.setupOnly ? '/setup-intent' : '/payment-intents'}'),
            headers: await SavedCardsService.authHeaders(),
            body: json.encode({
              'amount': widget.amountCents,
              'currency': widget.currency,
              'customer_email': email,
              'customer_name': name,
              'saveCard': _saveCard && SavedCardsService.isSignedIn,
            }),
          )
          .timeout(const Duration(seconds: 30));
      final data = json.decode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError(
            data['error']?.toString() ?? 'Unable to start payment.');
      }
      _clientSecret = data['client_secret'] as String?;
      if (_clientSecret == null) {
        throw StateError('Unable to start payment. Please try again.');
      }

      final paymentMethod = js_util.newObject();
      js_util.setProperty(paymentMethod, 'card', _cardNumber);
      js_util.setProperty(
        paymentMethod,
        'billing_details',
        js_util.jsify({
          'name': name,
          if (email.isNotEmpty) 'email': email,
        }),
      );
      final confirmOptions = js_util.newObject();
      js_util.setProperty(confirmOptions, 'payment_method', paymentMethod);
      final result = await js_util.promiseToFuture(
        js_util.callMethod(
          _stripe,
          widget.setupOnly ? 'confirmCardSetup' : 'confirmCardPayment',
          [_clientSecret, confirmOptions],
        ),
      );
      final error = js_util.getProperty(result, 'error');
      if (error != null) {
        throw StateError('${js_util.getProperty(error, 'message')}');
      }
      final paymentIntent = js_util.getProperty(
          result, widget.setupOnly ? 'setupIntent' : 'paymentIntent');
      final status = paymentIntent == null
          ? null
          : js_util.getProperty(paymentIntent, 'status');
      if (status != 'succeeded') {
        throw StateError('Payment was not completed. Please try again.');
      }
      final paymentIntentId = js_util.getProperty(paymentIntent, 'id');
      if (mounted) {
        Navigator.of(context).pop({
          'success': true,
          if (paymentIntentId != null)
            'paymentIntentId': paymentIntentId.toString(),
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        widget.onProcessingChanged?.call(false);
      }
    }
  }

  ({html.DivElement wrapper, html.InputElement input}) _buildTextField({
    required String label,
    required String placeholder,
    required String autocomplete,
    String type = 'text',
    String initialValue = '',
  }) {
    final wrapper = _buildFieldWrapper(label);
    final input = html.InputElement()
      ..type = type
      ..placeholder = placeholder
      ..value = initialValue
      ..autocomplete = autocomplete
      ..required = true;
    input.style
      ..width = '100%'
      ..boxSizing = 'border-box'
      ..border = '0'
      ..outline = '0'
      ..padding = '4px 0 0'
      ..fontSize = '16px'
      ..color = '#17212f'
      ..backgroundColor = 'transparent';
    wrapper.append(input);
    return (wrapper: wrapper, input: input);
  }

  html.Element _buildStripeField(String label) {
    final wrapper = _buildFieldWrapper(label);
    final id = switch (label) {
      'Card number' => 'stripe-card-number',
      'Expiry (MM/YY)' => 'stripe-expiry',
      _ => 'stripe-cvc',
    };
    final host = html.DivElement()..id = id;
    host.style
      ..width = '100%'
      ..padding = '7px 0 0';
    wrapper.append(host);
    return wrapper;
  }

  html.DivElement _buildFieldWrapper(String label) {
    final wrapper = html.DivElement();
    wrapper.style
      ..boxSizing = 'border-box'
      ..width = '100%'
      ..minHeight = '74px'
      ..marginBottom = '14px'
      ..padding = '14px 16px'
      ..border = '1px solid #e5e8ed'
      ..borderRadius = '16px'
      ..backgroundColor = '#ffffff';
    final caption = html.LabelElement()..text = label;
    caption.style
      ..display = 'block'
      ..marginBottom = '6px'
      ..fontSize = '16px'
      ..fontWeight = '600'
      ..color = '#4b5563';
    wrapper.append(caption);
    return wrapper;
  }

  @override
  void dispose() => super.dispose();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.setupOnly && _savedCards.isNotEmpty) ...[
          for (final card in _savedCards)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                    color: (!_useNewCard && _selectedCardId == card.id)
                        ? const Color(0xFF173D2A) : const Color(0xFFE3D5B8),
                    width: (!_useNewCard && _selectedCardId == card.id) ? 1.5 : 1),
              ),
              child: RadioListTile<String>(
                value: card.id,
                groupValue: _useNewCard ? null : _selectedCardId,
                activeColor: const Color(0xFF173D2A),
                secondary: const Icon(Icons.credit_card, color: Color(0xFF173D2A)),
                title: Text(card.label,
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
                subtitle: card.isDefault ? const Text('Default card') : null,
                onChanged: (v) => setState(() { _selectedCardId = v; _useNewCard = false; }),
              ),
            ),
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                  color: _useNewCard ? const Color(0xFF173D2A) : const Color(0xFFE3D5B8),
                  width: _useNewCard ? 1.5 : 1),
            ),
            child: RadioListTile<bool>(
              value: true,
              groupValue: _useNewCard,
              activeColor: const Color(0xFF173D2A),
              secondary: const Icon(Icons.add_card, color: Color(0xFF173D2A)),
              title: const Text('Use a new card',
                  style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
              onChanged: (_) => setState(() => _useNewCard = true),
            ),
          ),
        ],
        if (!widget.setupOnly && _savedCards.isEmpty && !SavedCardsService.isSignedIn)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('Sign in to save your card for future orders.',
                style: TextStyle(fontSize: 13, color: Color(0xFF5F6F66))),
          ),
        if (_useNewCard || widget.setupOnly)
          SizedBox(height: 302, child: HtmlElementView(viewType: _viewType)),
        if ((_useNewCard || widget.setupOnly) && SavedCardsService.isSignedIn && !widget.setupOnly)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: const Color(0xFF173D2A),
            value: _saveCard,
            onChanged: (v) => setState(() => _saveCard = v ?? false),
            title: const Text('Save this card for future orders',
                style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF173D2A))),
            subtitle: const Text('Stored securely by Stripe. Card number is never stored in this app.'),
          ),
        if (_loading && _error == null)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: LinearProgressIndicator(),
          ),
        if (_error != null && !_setupFailed)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!,
                style: const TextStyle(color: Colors.red, fontSize: 12)),
          ),
      ],
    );
  }
}
