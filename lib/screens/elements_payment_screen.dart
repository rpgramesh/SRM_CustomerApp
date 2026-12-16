import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../services/stripe_service.dart';
import '../widgets/dish_image.dart';
import '../web/stripe_elements_stub.dart'
    if (dart.library.html) '../web/stripe_elements_widget.dart';

class ElementsPaymentScreen extends StatefulWidget {
  const ElementsPaymentScreen({
    super.key,
    this.discount = 0,
    this.promoCode = '',
    this.promoDiscount = 0,
    this.memberMoneyDiscount = 0,
    this.giftDiscount = 0,
    this.fixedAmount = 0,
    this.fixedTitle = '',
  });

  final double discount;
  final String promoCode;
  final double promoDiscount;
  final double memberMoneyDiscount;
  final double giftDiscount;
  final double fixedAmount;
  final String fixedTitle;

  @override
  State<ElementsPaymentScreen> createState() => _ElementsPaymentScreenState();
}

class _ElementsPaymentScreenState extends State<ElementsPaymentScreen> {
  static const Color _orange = Color(0xFFFF4F1A);
  static const Color _deepOrange = Color(0xFFAD3200);
  static const Color _green = Color(0xFF16834A);
  static const Color _ink = Color(0xFF30221E);
  static const Color _muted = Color(0xFF85736C);
  static const Color _border = Color(0xFFF0D7CF);
  static const Color _pageBackground = Color(0xFFFFF8F5);

  Future<void> Function()? _submitPayment;
  bool _formReady = false;
  bool _nativePaymentReady = false;
  bool _isSettingUpNativePayment = false;
  bool _isPaying = false;
  String? _setupError;
  String? _clientSecret;
  String _customerEmail = '';
  String _customerName = 'Customer';
  bool _cardComplete = false;
  final CardFormEditController _cardController = CardFormEditController();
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

  @override
  void dispose() {
    _cardController.dispose();
    super.dispose();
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
      if (widget.fixedAmount <= 0 && cart.items.isEmpty) {
        throw StateError('Your cart is empty.');
      }

      final subtotal =
          widget.fixedAmount > 0 ? widget.fixedAmount : cart.totalAmount;
      final deliveryFee =
          widget.fixedAmount > 0 ? 0.0 : (subtotal > 500 ? 0.0 : 40.0);
      final total = widget.fixedAmount > 0
          ? widget.fixedAmount
          : subtotal + deliveryFee + subtotal * 0.18 - widget.discount;
      final user = context.read<AuthProvider>().user;
      final displayName = user?.displayName?.trim();
      final email = user?.email?.trim();

      await StripeService.init();
      _customerEmail =
          email == null || email.isEmpty ? 'customer@example.com' : email;
      _customerName =
          displayName == null || displayName.isEmpty ? 'Customer' : displayName;
      final result = await StripeService.createEmbeddedCardPayment(
        amount: total,
        currency: 'aud',
        customerEmail: _customerEmail,
        customerName: _customerName,
      );
      if (result['success'] != true) {
        throw StateError(
          result['error']?.toString() ?? 'Unable to prepare secure payment.',
        );
      }

      _clientSecret = result['clientSecret']?.toString();
      if (_clientSecret == null || _clientSecret!.isEmpty) {
        throw StateError('Unable to prepare secure payment.');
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
    if (!_nativePaymentReady ||
        !_cardComplete ||
        _clientSecret == null ||
        _isPaying) {
      return;
    }
    setState(() => _isPaying = true);

    try {
      final result = await StripeService.confirmEmbeddedCardPayment(
        clientSecret: _clientSecret!,
        customerEmail: _customerEmail,
        customerName: _customerName,
      );
      if (result['success'] == true) {
        final paymentIntent = result['payment_intent'];
        final paymentIntentId = paymentIntent?.id?.toString();
        if (mounted) {
          Navigator.of(context).pop({
            'success': true,
            if (paymentIntentId != null) 'paymentIntentId': paymentIntentId,
          });
        }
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
    final subtotal =
        widget.fixedAmount > 0 ? widget.fixedAmount : cart.totalAmount;
    final deliveryFee =
        widget.fixedAmount > 0 ? 0.0 : (subtotal > 500 ? 0.0 : 40.0);
    final tax = widget.fixedAmount > 0 ? 0.0 : subtotal * 0.18;
    final total = widget.fixedAmount > 0
        ? widget.fixedAmount
        : subtotal + deliveryFee + tax - widget.discount;
    final amountCents = (total * 100).round();
    final paymentReady =
        kIsWeb ? _formReady : _nativePaymentReady && _cardComplete;

    return Scaffold(
      backgroundColor: _pageBackground,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: _buildHeader(context),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final contentMaxWidth =
                      constraints.maxWidth < 560 ? constraints.maxWidth : 560.0;
                  return SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: contentMaxWidth),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildProgressBanner(),
                              const SizedBox(height: 24),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.fixedAmount > 0 ? widget.fixedTitle : 'Your Order',
                                          style: TextStyle(
                                            color: _ink,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          widget.fixedAmount > 0 ? 'Delhi Nights' : '${cart.totalItems} ${cart.totalItems == 1 ? 'item' : 'items'} from Delhi Nights',
                                          style: const TextStyle(
                                            color: _muted,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (widget.fixedAmount <= 0)
                                    TextButton(
                                    onPressed: () =>
                                        Navigator.of(context).maybePop(),
                                    style: TextButton.styleFrom(
                                      foregroundColor: _deepOrange,
                                      minimumSize: const Size(0, 40),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                    ),
                                    child: const Text('Edit items'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _buildOrderItems(
                                cart,
                                subtotal: subtotal,
                                deliveryFee: deliveryFee,
                                tax: tax,
                                total: total,
                              ),
                              const SizedBox(height: 26),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  const Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Payment Method',
                                          style: TextStyle(
                                            color: _ink,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        SizedBox(height: 3),
                                        Text(
                                          'Pay securely with Stripe',
                                          style: TextStyle(
                                            color: _muted,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.only(bottom: 3),
                                    child: const Text(
                                      'STRIPE',
                                      style: TextStyle(
                                        color: _muted,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _buildCard(
                                padding: const EdgeInsets.all(14),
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
                                            onProcessingChanged:
                                                (isProcessing) {
                                              if (mounted) {
                                                setState(
                                                  () =>
                                                      _isPaying = isProcessing,
                                                );
                                              }
                                            },
                                          )
                                        : _buildSetupError(_setupError!)
                                    : _buildNativePaymentOption(),
                              ),
                              const SizedBox(height: 14),
                              const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.lock_outline,
                                    size: 16,
                                    color: _muted,
                                  ),
                                  SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'Your card details are encrypted and securely processed.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: _muted,
                                        fontSize: 12,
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
                  );
                },
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(
        total: total,
        paymentReady: paymentReady,
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: const BoxDecoration(
        color: Color(0xFFFFEFE9),
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Row(
            children: [
              Material(
                color: Colors.white,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Back to cart',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                    color: _ink,
                    size: 21,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: _border),
                ),
                child: Image.asset(
                  'assets/images/delhinightslogo.png',
                  fit: BoxFit.contain,
                  semanticLabel: 'Delhi Nights',
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Secure Payment',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: _ink,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Delhi Nights checkout',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xFFD8EBDD)),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_outline, color: _green, size: 15),
                    SizedBox(width: 4),
                    Text(
                      'SSL',
                      style: TextStyle(
                        color: _green,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgressBanner() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: _deepOrange,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x24AD3200),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.restaurant_menu_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Almost there',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.fixedAmount > 0
                      ? 'Confirm payment to complete this purchase.'
                      : 'Confirm payment to send your order to the kitchen.',
                      style: const TextStyle(
                        color: Color(0xFFFFE6D8),
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 13),
            child: Divider(height: 1, color: Color(0x55FFFFFF)),
          ),
          Row(
            children: [
              _ProgressStep(
                icon: Icons.check_circle,
                label: widget.fixedAmount > 0 ? (widget.fixedTitle.contains('Table') ? 'Reservation' : 'Gift card') : 'Order',
                isCurrent: false,
              ),
              const Expanded(child: _ProgressLine()),
              const _ProgressStep(
                icon: Icons.radio_button_checked,
                label: 'Payment',
                isCurrent: true,
              ),
              const Expanded(child: _ProgressLine()),
              const _ProgressStep(
                icon: Icons.schedule_rounded,
                label: 'Prep next',
                isCurrent: false,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrderItems(
    CartProvider cart, {
    required double subtotal,
    required double deliveryFee,
    required double tax,
    required double total,
  }) {
    if (widget.fixedAmount > 0) {
      return _buildCard(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                widget.fixedTitle,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              'A\$${total.toStringAsFixed(2)}',
              style: const TextStyle(
                color: _deepOrange,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );
    }
    final items = cart.items.values.toList();
    if (items.isEmpty) {
      return _buildCard(
        child: const Row(
          children: [
            Icon(Icons.shopping_cart_outlined, color: _orange),
            SizedBox(width: 12),
            Expanded(child: Text('Your cart is empty.')),
          ],
        ),
      );
    }

    return _buildCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: DishImage(
                      imageUrl: items[index].imageUrl,
                      dishName: items[index].name,
                      width: 52,
                      height: 52,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE9E1),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      '${items[index].quantity}x',
                      style: const TextStyle(
                        color: _deepOrange,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          items[index].name,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'A\$${items[index].price.toStringAsFixed(2)} each',
                          style: const TextStyle(color: _muted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'A\$${(items[index].price * items[index].quantity).toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            if (index != items.length - 1)
              const Divider(
                  height: 1, indent: 74, endIndent: 12, color: _border),
          ],
          const Divider(height: 1, color: _border),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(
              children: [
                _billRow('Subtotal', subtotal),
                const SizedBox(height: 8),
                _billRow('Delivery fee', deliveryFee),
                const SizedBox(height: 8),
                _billRow('Tax', tax),
                if (widget.promoDiscount > 0) ...[
                  const SizedBox(height: 8),
                  _billRow(
                    'Discount (${widget.promoCode})',
                    -widget.promoDiscount,
                  ),
                ],
                if (widget.memberMoneyDiscount > 0) ...[
                  const SizedBox(height: 8),
                  _billRow(
                    'Discount (Member money)',
                    -widget.memberMoneyDiscount,
                  ),
                ],
                if (widget.giftDiscount > 0) ...[
                  const SizedBox(height: 8),
                  _billRow('Discount (Gift card)', -widget.giftDiscount),
                ],
                if (widget.discount > 0 &&
                    widget.promoDiscount == 0 &&
                    widget.memberMoneyDiscount == 0 &&
                    widget.giftDiscount == 0) ...[
                  const SizedBox(height: 8),
                  _billRow('Discount', -widget.discount),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 9),
                  child: Divider(height: 1, color: _border),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'A\$${total.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: _deepOrange,
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNativePaymentOption() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_setupError != null) ...[
          _buildSetupError(_setupError!),
          const SizedBox(height: 16),
        ],
        if (_nativePaymentReady)
          CardFormField(
            controller: _cardController,
            autofocus: true,
            countryCode: 'AU',
            enablePostalCode: true,
            style: CardFormStyle(
              backgroundColor: Colors.white,
              textColor: _ink,
              placeholderColor: _muted,
              borderColor: _border,
              borderWidth: 1,
              borderRadius: 12,
              cursorColor: _orange,
            ),
            onCardChanged: (details) {
              final complete = details?.complete ?? false;
              if (mounted && complete != _cardComplete) {
                setState(() => _cardComplete = complete);
              }
            },
          )
        else
          const SizedBox(
            height: 292,
            child: Center(child: CircularProgressIndicator(color: _orange)),
          ),
        const SizedBox(height: 10),
        Text(
          _nativePaymentReady
              ? 'Enter your card details above.'
              : 'Preparing secure payment...',
          style: const TextStyle(color: _muted, fontSize: 13),
        ),
      ],
    );
  }

  Widget _buildSetupError(String message) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: _ink, fontSize: 14),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _isSettingUpNativePayment ? null : _retryPaymentSetup,
          icon: const Icon(Icons.refresh),
          label: const Text('Try again'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _deepOrange,
            side: const BorderSide(color: _orange),
            padding: const EdgeInsets.symmetric(vertical: 13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _billRow(String label, double amount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: _muted, fontSize: 14)),
        Text(
          amount < 0
              ? '-A\$${(-amount).toStringAsFixed(2)}'
              : 'A\$${amount.toStringAsFixed(2)}',
          style: const TextStyle(
            color: _ink,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _buildCard({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(18),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C17212F),
            blurRadius: 18,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildBottomBar({
    required double total,
    required bool paymentReady,
  }) {
    final label = paymentReady
        ? 'Pay now'
        : _setupError != null
            ? 'Payment unavailable'
            : kIsWeb
                ? 'Loading secure form...'
                : _isSettingUpNativePayment
                    ? 'Preparing secure payment...'
                    : 'Enter card details';

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _border)),
          boxShadow: [
            BoxShadow(
              color: Color(0x14000000),
              blurRadius: 16,
              offset: Offset(0, -4),
            ),
          ],
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton(
                onPressed: paymentReady && !_isPaying
                    ? kIsWeb
                        ? () => _submitPayment?.call()
                        : _handleNativePayment
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _deepOrange,
                  disabledBackgroundColor: const Color(0xFFD7A08D),
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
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
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.lock_outline, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                label,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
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
    );
  }
}

class _ProgressStep extends StatelessWidget {
  const _ProgressStep({
    required this.icon,
    required this.label,
    required this.isCurrent,
  });

  final IconData icon;
  final String label;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: isCurrent ? Colors.white : const Color(0xFFFFD1BD),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: isCurrent ? Colors.white : const Color(0xFFFFD1BD),
            fontSize: 10,
            fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 6),
      color: const Color(0x66FFFFFF),
    );
  }
}
