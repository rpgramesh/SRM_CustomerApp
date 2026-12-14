import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../services/stripe_service.dart';
import '../web/stripe_elements_stub.dart'
    if (dart.library.html) '../web/stripe_elements_widget.dart';

class ElementsPaymentScreen extends StatefulWidget {
  const ElementsPaymentScreen({super.key});

  @override
  State<ElementsPaymentScreen> createState() => _ElementsPaymentScreenState();
}

class _ElementsPaymentScreenState extends State<ElementsPaymentScreen> {
  Future<void> Function()? _submitPayment;
  bool _formReady = false;
  bool _nativePaymentReady = false;
  bool _isSettingUpNativePayment = false;
  bool _isPaying = false;
  String? _setupError;
  int _formRetryKey = 0;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _setupNativePaymentSheet();
      });
    }
  }

  void _retryPaymentSetup() {
    if (!kIsWeb) {
      _setupNativePaymentSheet();
      return;
    }
    setState(() {
      _formRetryKey++;
      _formReady = false;
      _submitPayment = null;
      _setupError = null;
    });
  }

  Future<void> _setupNativePaymentSheet() async {
    if (!mounted) return;
    setState(() {
      _isSettingUpNativePayment = true;
      _nativePaymentReady = false;
      _setupError = null;
    });

    try {
      final cart = context.read<CartProvider>();
      if (cart.items.isEmpty) {
        throw StateError('Your cart is empty.');
      }

      final subtotal = cart.totalAmount;
      final deliveryFee = subtotal > 500 ? 0.0 : 40.0;
      final total = subtotal + deliveryFee + subtotal * 0.18;
      final user = context.read<AuthProvider>().user;
      final displayName = user?.displayName?.trim();
      final email = user?.email?.trim();

      await StripeService.init();
      final result = await StripeService.initPaymentSheet(
        amount: total,
        currency: 'aud',
        customerEmail:
            email == null || email.isEmpty ? 'customer@example.com' : email,
        customerName: displayName == null || displayName.isEmpty
            ? 'Customer'
            : displayName,
      );
      if (result['success'] != true) {
        throw StateError(
          result['error']?.toString() ?? 'Unable to prepare secure payment.',
        );
      }

      if (mounted) setState(() => _nativePaymentReady = true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _setupError = error.toString().replaceFirst('Bad state: ', '');
        });
      }
    } finally {
      if (mounted) setState(() => _isSettingUpNativePayment = false);
    }
  }

  Future<void> _handleNativePayment() async {
    if (!_nativePaymentReady || _isPaying) return;
    setState(() => _isPaying = true);

    try {
      final result = await StripeService.confirmPayment();
      if (result['success'] == true) {
        if (mounted) Navigator.of(context).pop(true);
        return;
      }

      if (mounted) {
        final message =
            result['error']?.toString() ?? 'Payment could not be completed.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _isPaying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final subtotal = cart.totalAmount;
    final deliveryFee = subtotal > 500 ? 0.0 : 40.0;
    final tax = subtotal * 0.18;
    final total = subtotal + deliveryFee + tax;
    final amountCents = (total * 100).round();

    return Scaffold(
      backgroundColor: const Color(0xFFF1F3F6),
      appBar: AppBar(
        toolbarHeight: 72,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back, size: 28),
          ),
        ),
        leadingWidth: 64,
        title: const Text(
          'Secure Payment',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: Color(0xFF17212F),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF17212F),
        elevation: 0,
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Color(0xFFE5E8ED)),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 22),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFE5E8ED)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0C17212F),
                          blurRadius: 18,
                          offset: Offset(0, 5),
                        ),
                      ],
                    ),
                    child: kIsWeb
                        ? _setupError == null
                            ? StripeElementsWidget(
                                key: ValueKey(_formRetryKey),
                                amountCents: amountCents,
                                currency: 'aud',
                                customerEmail: '',
                                onSubmitReady: (submit) {
                                  if (mounted) {
                                    setState(() {
                                      _submitPayment = submit;
                                      _formReady = true;
                                    });
                                  }
                                },
                                onSetupError: (message) {
                                  if (mounted) {
                                    setState(() {
                                      _formReady = false;
                                      _submitPayment = null;
                                      _setupError = message;
                                    });
                                  }
                                },
                                onProcessingChanged: (isProcessing) {
                                  if (mounted) {
                                    setState(() => _isPaying = isProcessing);
                                  }
                                },
                              )
                            : _buildSetupError(_setupError!)
                        : _buildNativePaymentOption(),
                  ),
                  const SizedBox(height: 18),
                  _buildOrderTotal(
                    subtotal: subtotal,
                    deliveryFee: deliveryFee,
                    tax: tax,
                    total: total,
                  ),
                  const SizedBox(height: 14),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.lock_outline,
                        size: 18,
                        color: Color(0xFF7B8492),
                      ),
                      SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          '256-bit SSL secured • PCI DSS compliant',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF7B8492),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 10, 22, 16),
          color: const Color(0xFFF1F3F6),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SizedBox(
                width: double.infinity,
                height: 64,
                child: ElevatedButton(
                  onPressed:
                      (kIsWeb ? _formReady : _nativePaymentReady) && !_isPaying
                          ? kIsWeb
                              ? () => _submitPayment?.call()
                              : _handleNativePayment
                          : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF07966A),
                    disabledBackgroundColor: const Color(0xFF9BCDBB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    elevation: 3,
                    shadowColor: const Color(0x3307966A),
                  ),
                  child: _isPaying
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              (kIsWeb ? _formReady : _nativePaymentReady)
                                  ? 'Pay'
                                  : _setupError != null
                                      ? 'Payment unavailable'
                                      : kIsWeb
                                          ? 'Loading secure form...'
                                          : _isSettingUpNativePayment
                                              ? 'Preparing secure payment...'
                                              : 'Payment unavailable',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'A\$${total.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNativePaymentOption() {
    if (_setupError != null) return _buildSetupError(_setupError!);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5E8ED)),
      ),
      child: Row(
        children: [
          const Icon(Icons.credit_card, color: Color(0xFF07966A), size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Secure card payment',
                  style: TextStyle(
                    color: Color(0xFF17212F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _isSettingUpNativePayment
                      ? 'Preparing your secure payment...'
                      : 'Your card details are entered in Stripe’s secure payment sheet.',
                  style: const TextStyle(
                    color: Color(0xFF596474),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (_isSettingUpNativePayment) ...[
            const SizedBox(width: 12),
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSetupError(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3F0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFC5B8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Secure payment is unavailable',
            style: TextStyle(
              color: Color(0xFFB3261E),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: const TextStyle(
              color: Color(0xFF7A3027),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _retryPaymentSetup,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 44),
              foregroundColor: const Color(0xFFB3261E),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderTotal({
    required double subtotal,
    required double deliveryFee,
    required double tax,
    required double total,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE5E8ED)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ORDER TOTAL',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: Color(0xFF7B8492),
            ),
          ),
          const SizedBox(height: 14),
          _summaryRow('Subtotal', subtotal),
          const SizedBox(height: 12),
          _summaryRow('Delivery Fee', deliveryFee),
          const SizedBox(height: 12),
          _summaryRow('Taxes & Fees', tax),
          const Divider(height: 24, color: Color(0xFFE5E8ED)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Total',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF17212F),
                ),
              ),
              Text(
                'A\$${total.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF07966A),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, double amount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Color(0xFF596474),
          ),
        ),
        Text(
          'A\$${amount.toStringAsFixed(2)}',
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFF17212F),
          ),
        ),
      ],
    );
  }
}
