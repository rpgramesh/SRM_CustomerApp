import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../widgets/store_countdown_banner.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../providers/auth_provider.dart';
import '../models/cart_item.dart';
import '../theme/design_tokens.dart';
import '../theme/premium_tokens.dart';
import '../theme/responsive_layout.dart';
import '../widgets/enhanced_cart_item_card.dart';
import '../widgets/widgets_1/customNavBar.dart';
// import '../services/stripe_service.dart'; // Removed for web compatibility

import 'payment_success_screen.dart';
import 'elements_payment_screen.dart';
import 'auth/auth_screens.dart';
import '../services/loyalty_service.dart';
import '../services/notification_service.dart';
import '../services/branch_service.dart';

class EnhancedCartScreen extends StatefulWidget {
  const EnhancedCartScreen({super.key, this.orderType = 'pickup', this.deliveryAddress, this.addressType, this.scheduledFor});
  final String orderType;
  final String? deliveryAddress;
  final String? addressType;
  final DateTime? scheduledFor;

  @override
  State<EnhancedCartScreen> createState() => _EnhancedCartScreenState();
}

class _EnhancedCartScreenState extends State<EnhancedCartScreen>
    with TickerProviderStateMixin {
  bool _isCreatingOrder = false;
  final TextEditingController _promoController = TextEditingController();
  String _appliedPromoCode = '';
  String _promoType = '';
  double _promoValue = 0;
  String _promoMessage = '';
  int _rewardPoints = 0;
  bool _useMemberMoney = false;
  double _giftBalance = 0;
  bool _useGiftCard = false;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _giftDocs = [];
  Timer? _storeTick;
  Map<String, dynamic>? _storeCache;
  bool? _storeClosedCache;
  bool get _hasFutureSchedule =>
      widget.scheduledFor != null && widget.scheduledFor!.isAfter(DateTime.now());
  // Delivery is disabled; Pickup is the only live order type. Internal cart
  // mode 'delivery' must not add a delivery fee without a delivery address.
  bool get _isPickup =>
      widget.orderType == 'pickup' ||
      (widget.deliveryAddress == null || widget.deliveryAddress!.isEmpty);
  double _deliveryFeeFor(double subtotal) =>
      _isPickup ? 0.0 : (subtotal > 500 ? 0.0 : 40.0);

  double _giftDiscountFor(double subtotal, double deliveryFee) {
    if (!_useGiftCard || _giftBalance <= 0) return 0;
    final beforeGift = subtotal +
        deliveryFee +
        subtotal * 0.18 -
        _promoDiscountFor(subtotal, deliveryFee) -
        _memberMoneyDiscount;
    if (beforeGift <= 0) return 0;
    return _giftBalance < beforeGift ? _giftBalance : beforeGift;
  }

  double get _memberMoneyDiscount =>
      _useMemberMoney && _rewardPoints >= LoyaltyService.pointsPerReward
          ? LoyaltyService.rewardValue
          : 0;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: DesignTokens.durationMedium,
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    ));

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    ));

    _animationController.forward();
    // Re-check opening hours every second so the Store closed button
    // clears itself when the countdown finishes, even if Firestore
    // sends no new storeSettings snapshot at that moment.
    _storeTick = Timer.periodic(const Duration(seconds: 1), (_) {
      final store = _storeCache;
      if (store == null || !mounted) return;
      final closed = storeEffectivelyClosed(store);
      if (closed != _storeClosedCache) {
        setState(() => _storeClosedCache = closed);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final user = context.read<AuthProvider>().user;
      if (user == null) return;
      try {
        final data = await LoyaltyService().getUserLoyaltyData(user.uid);
        if (mounted) setState(() => _rewardPoints = data.availablePoints);
        final gifts = await FirebaseFirestore.instance
            .collection('gift_cards')
            .where('ownerId', isEqualTo: user.uid)
            .get();
        if (mounted) {
          setState(() {
            _giftDocs = gifts.docs;
            _giftBalance = gifts.docs.fold<double>(
              0,
              (sum, d) =>
                  sum + ((d.data()['balance'] as num?)?.toDouble() ?? 0),
            );
          });
        }
      } catch (_) {}
    });
  }

  @override
  void dispose() {
    _storeTick?.cancel();
    _promoController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PremiumTokens.cream,
      bottomNavigationBar: const CustomNavBar(menu: true),
      body: DesktopContent(
        child: AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return FadeTransition(
              opacity: _fadeAnimation,
              child: SlideTransition(
                position: _slideAnimation,
                child: _buildContent(),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent() {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        if (cart.isRestoringSavedCart) {
          return Column(children: [
            _buildAppBar(cart),
            const Expanded(child: Center(
              child: CircularProgressIndicator(color: PremiumTokens.darkGreen),
            )),
          ]);
        }

        if (cart.itemCount == 0) {
          return Column(children: [
            _buildAppBar(cart),
            Expanded(child: _buildEmptyCart()),
          ]);
        }

        // Live sold-out + store-closed refresh: if Admin marks an item
        // sold out or closes the store while customer is on this page,
        // the cart updates immediately without refresh.
        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('storeSettings')
              .doc('main')
              .snapshots(),
          builder: (context, storeSnapshot) {
            final store = storeSnapshot.data?.data();
            final storeClosed = store != null && storeEffectivelyClosed(store) && !_hasFutureSchedule;
            _storeCache = store;
            _storeClosedCache = storeClosed;
            final holidayNote = store?['holidayNote']?.toString() ?? '';
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('menuItems')
                  .snapshots(),
              builder: (context, menuSnapshot) {
            final soldOutNames = <String>{};
            if (menuSnapshot.hasData) {
              final byName = <String, List<Map<String, dynamic>>>{};
              for (final doc in menuSnapshot.data!.docs) {
                final data = doc.data();
                final name = data['name']?.toString() ?? '';
                if (name.isEmpty) continue;
                byName.putIfAbsent(name, () => []).add(data);
              }
              for (final item in cart.items.values) {
                final matches = byName[item.name] ?? [];
                if (matches.isNotEmpty &&
                    matches.every((menu) =>
                        menu['inStock'] == false ||
                        menu['isAvailable'] == false)) {
                  soldOutNames.add(item.name);
                }
              }
            }
            return Column(
              children: [
                _buildAppBar(cart),
                const Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 0), child: StoreCountdownBanner()),
                if (soldOutNames.isNotEmpty)
                  Container(
                    width: double.infinity,
                    color: const Color(0xFFFFEBEE),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    child: Text(
                      'Sold out: ${soldOutNames.join(', ')}. '
                      'Please remove sold-out items to continue.',
                      style: const TextStyle(
                        color: Color(0xFFB71C1C),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildCartItems(cart, soldOutNames),
                        const SizedBox(height: 16),
                        _buildBottomSection(cart, soldOutNames, storeClosed),
                      ],
                    ),
                  ),
                ),
                _buildCheckoutBar(cart, soldOutNames, storeClosed),
              ],
            );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyCart() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(DesignTokens.space32),
            decoration: BoxDecoration(
              color: PremiumTokens.darkGreen.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.shopping_cart_outlined,
              size: 80,
              color: PremiumTokens.darkGreen,
            ),
          ),
          const SizedBox(height: DesignTokens.space24),
          const Text(
            'Your cart is empty',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: PremiumTokens.ink,
            ),
          ),
          const SizedBox(height: DesignTokens.space12),
          const Text(
            'Add some delicious items to get started',
            style: TextStyle(
              fontSize: 16,
              color: PremiumTokens.muted,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: DesignTokens.space32),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: PremiumTokens.darkGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space32,
                vertical: DesignTokens.space16,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(DesignTokens.radiusXXLarge),
              ),
              elevation: DesignTokens.elevationMedium,
            ),
            child: const Text(
              'Browse Menu',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppBar(CartProvider cart) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + DesignTokens.space16,
        left: DesignTokens.space20,
        right: DesignTokens.space20,
        bottom: DesignTokens.space16,
      ),
      decoration: const BoxDecoration(
        color: PremiumTokens.darkGreen,
        border: Border(
          bottom: BorderSide(
            color: PremiumTokens.gold,
            width: 2,
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(
              Icons.arrow_back_ios,
              color: Colors.white,
            ),
          ),
          const Expanded(
            child: Text(
              'Your Cart',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: DesignTokens.space12,
              vertical: DesignTokens.space8,
            ),
            decoration: BoxDecoration(
              color: PremiumTokens.gold.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(DesignTokens.radiusXLarge),
            ),
            child: Text(
              '${cart.itemCount} items',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: PremiumTokens.goldTint,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCartItems(CartProvider cart, Set<String> soldOutNames) {
    final items = cart.items.values.toList();
    // One box with all items inside, same structure as Pickup Order Items.
    return Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE3D5B8)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.restaurant, size: 20, color: Color(0xFF173D2A)),
            const SizedBox(width: 8),
            Text('Order Items (${cart.itemCount})',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
          ]),
          const SizedBox(height: 6),
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) const Divider(height: 1),
            Builder(builder: (context) {
              final cartItem = items[index];
              final isSoldOut = soldOutNames.contains(cartItem.name);
              return Opacity(
                opacity: isSoldOut ? 0.55 : 1,
                child: Stack(children: [
                  EnhancedCartItemCard(
                    cartItem: cartItem,
                    onQuantityChanged: (quantity) {
                      if (quantity <= 0) {
                        cart.removeItem(cartItem.id);
                      } else {
                        cart.updateQuantity(cartItem.id, quantity);
                      }
                    },
                    onRemove: () => _showRemoveDialog(context, cart, cartItem),
                  ),
                  if (cartItem.isDeal)
                    Positioned(left: 52, bottom: 2, right: 8,
                      child: Text(
                        'Choices: ${cartItem.dealChoices.join(' | ')}'
                        '${cartItem.dealAddons.isEmpty ? '' : ' · Add-ons: ${cartItem.dealAddons.join(', ')}'}'
                        ' · Pickup ${cartItem.dealPickupTime}',
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Color(0xFF5F6F66)),
                      )),
                  if (isSoldOut)
                    Positioned(
                      top: 8, right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFB71C1C),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text('SOLD OUT',
                            style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                ]),
              );
            }),
          ],
          const Divider(),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Items subtotal', style: TextStyle(fontWeight: FontWeight.w800)),
            Text('A\$${cart.totalAmount.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
          ]),
        ]),
    );
  }

  Widget _buildBottomSection(
      CartProvider cart, Set<String> soldOutNames, bool storeClosed) {
    return Container(
      padding: const EdgeInsets.all(DesignTokens.space20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: PremiumTokens.goldCreamBorder),
      ),
      child: Column(
          children: [
            const Row(children: [
              Icon(Icons.card_giftcard, size: 20, color: Color(0xFF173D2A)),
              SizedBox(width: 8),
              Text('Rewards, Gift Card & Promo',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF7F3EF),
                  borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('Rewards: $_rewardPoints points',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF22312A))),
                  Text('${_rewardPoints > 200 ? 200 : _rewardPoints} / 200',
                      style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF22312A))),
                ]),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: (_rewardPoints / 200).clamp(0.0, 1.0),
                    minHeight: 8,
                    backgroundColor: const Color(0xFFE7DFD2),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF173D2A)),
                  ),
                ),
                const SizedBox(height: 6),
                Text(_rewardPoints >= LoyaltyService.pointsPerReward
                        ? 'A\$10 member money ready.'
                        : '${LoyaltyService.pointsToNextReward(_rewardPoints)} more for A\$10 member money.',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF5F6F66))),
                if (_rewardPoints >= LoyaltyService.pointsPerReward)
                  Material(
                    color: Colors.transparent,
                    child: SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Use \$10 member money'),
                      subtitle: Text('200 of your $_rewardPoints reward points'),
                      value: _useMemberMoney,
                      activeThumbColor: const Color(0xFF173D2A),
                      onChanged: (v) => setState(() => _useMemberMoney = v),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Gift card balance', style: TextStyle(fontSize: 13, color: Color(0xFF33413A))),
                Text('A\$${_giftBalance.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF22312A))),
              ]),
            ),
            if (_giftBalance > 0)
              Material(
                color: Colors.transparent,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use gift card balance'),
                  value: _useGiftCard,
                  activeThumbColor: const Color(0xFF173D2A),
                  onChanged: (v) => setState(() => _useGiftCard = v),
                ),
              ),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('promo_codes')
                  .where('isActive', isEqualTo: true)
                  .snapshots(),
              builder: (context, snapshot) {
                final docs = (snapshot.data?.docs ?? [])
                    .where((d) {
                      final until = d.data()['validUntil'];
                      return until is! num ||
                          DateTime.fromMillisecondsSinceEpoch(until.toInt())
                              .isAfter(DateTime.now());
                    })
                    .toList();
                if (docs.isEmpty) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Available promo codes',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Column(
                        children: [
                          for (final doc in docs)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                  color: const Color(0xFFF3EAD3),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: const Color(0xFFE3D5B8))),
                              child: Row(children: [
                                const Icon(Icons.local_offer_outlined, size: 18, color: Color(0xFF173D2A)),
                                const SizedBox(width: 8),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(
                                    '${doc.data()['code']} — ${(doc.data()['title'] ?? '').toString().toUpperCase()}',
                                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF173D2A)),
                                  ),
                                  Text(
                                    [
                                      if (doc.data()['type'] == 'percentage')
                                        '${(doc.data()['value'] as num?)?.toInt() ?? 0}% off'
                                      else if (doc.data()['type'] == 'free_delivery')
                                        'Free delivery'
                                      else
                                        'A\$${((doc.data()['value'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} off',
                                      if (((doc.data()['minOrderAmount'] as num?)?.toDouble() ?? 0) > 0)
                                        'Minimum order A\$${((doc.data()['minOrderAmount'] as num).toDouble()).toStringAsFixed(2)}',
                                      '${((doc.data()['usageLimit'] as num?)?.toInt() ?? 1)}x per customer',
                                    ].join(' · '),
                                    style: const TextStyle(fontSize: 12, color: Color(0xFF5F6F66), fontWeight: FontWeight.w600),
                                  ),
                                ])),
                                TextButton(
                                  onPressed: () {
                                    _promoController.text =
                                        doc.data()['code']?.toString() ?? '';
                                    _applyPromo(cart);
                                  },
                                  style: TextButton.styleFrom(foregroundColor: const Color(0xFF173D2A),
                                      textStyle: const TextStyle(fontWeight: FontWeight.w900)),
                                  child: const Text('Apply'),
                                ),
                              ]),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _promoController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Promo code',
                      filled: true,
                      fillColor: const Color(0xFFFBF8F1),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE3D5B8))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFFE3D5B8))),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: Color(0xFF173D2A), width: 1.5)),
                      isDense: true,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.close),
                        tooltip: 'Clear promo code',
                        onPressed: () {
                          setState(() {
                            _promoController.clear();
                            _appliedPromoCode = '';
                            _promoType = '';
                            _promoValue = 0;
                            _promoMessage = '';
                          });
                        },
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () => _applyPromo(cart),
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF173D2A),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  child: const Text('Apply'),
                ),
              ],
            ),
            if (_promoMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _promoMessage,
                        style: TextStyle(
                          color: _appliedPromoCode.isEmpty
                              ? Colors.red
                              : PremiumTokens.success,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_appliedPromoCode.isNotEmpty)
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _appliedPromoCode = '';
                            _promoType = '';
                            _promoValue = 0;
                            _promoMessage = '';
                            _promoController.clear();
                          });
                        },
                        icon: const Icon(Icons.close, size: 18),
                        label: const Text('Remove'),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: DesignTokens.space12),
            _buildOrderSummary(cart),
          ],
      ),
    );
  }

  Widget _buildCheckoutBar(
      CartProvider cart, Set<String> soldOutNames, bool storeClosed) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: PremiumTokens.goldCreamBorder, width: 1),
        ),
        boxShadow: [
          BoxShadow(color: Color(0x1A000000), blurRadius: 10, offset: Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: _buildCheckoutButton(cart, soldOutNames, storeClosed),
      ),
    );
  }

  Widget _buildOrderSummary(CartProvider cart) {
    final subtotal = cart.totalAmount;
    final deliveryFee = _deliveryFeeFor(subtotal);
    final taxes = subtotal * 0.18; // 18% GST
    final discount = _discountFor(subtotal, deliveryFee);
    final total = subtotal + deliveryFee + taxes - discount;

    return Column(
      children: [
        _buildSummaryRow('Subtotal', 'A\$${subtotal.toStringAsFixed(2)}'),
        const SizedBox(height: DesignTokens.space8),
        _buildSummaryRow(
          _isPickup ? 'Pickup fee' : 'Delivery Fee',
          deliveryFee == 0 ? 'FREE' : 'A\$${deliveryFee.toStringAsFixed(2)}',
          isDiscount: deliveryFee == 0,
        ),
        const SizedBox(height: DesignTokens.space8),
        _buildSummaryRow('Taxes & Fees', 'A\$${taxes.toStringAsFixed(2)}'),
        if (_promoDiscountFor(subtotal, deliveryFee) > 0) ...[
          const SizedBox(height: DesignTokens.space8),
          _buildSummaryRow(
            'Discount ($_appliedPromoCode)',
            '-A\$${_promoDiscountFor(subtotal, deliveryFee).toStringAsFixed(2)}',
            isDiscount: true,
          ),
        ],
        if (_memberMoneyDiscount > 0) ...[
          const SizedBox(height: DesignTokens.space8),
          _buildSummaryRow(
            'Discount (Member money)',
            '-A\$${_memberMoneyDiscount.toStringAsFixed(2)}',
            isDiscount: true,
          ),
        ],
        if (_giftDiscountFor(subtotal, deliveryFee) > 0) ...[
          const SizedBox(height: DesignTokens.space8),
          _buildSummaryRow(
            'Discount (Gift card)',
            '-A\$${_giftDiscountFor(subtotal, deliveryFee).toStringAsFixed(2)}',
            isDiscount: true,
          ),
        ],
        const Divider(height: DesignTokens.space20),
        _buildSummaryRow(
          'Total',
          'A\$${total.toStringAsFixed(2)}',
          isTotal: true,
        ),
      ],
    );
  }

  Widget _buildSummaryRow(String label, String value,
      {bool isTotal = false, bool isDiscount = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: isTotal ? 18 : 16,
            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w500,
            color: PremiumTokens.ink,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: isTotal ? 18 : 16,
            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w600,
            color: isDiscount
                ? PremiumTokens.success
                : isTotal
                    ? PremiumTokens.darkGreen
                    : PremiumTokens.ink,
          ),
        ),
      ],
    );
  }

  Widget _buildCheckoutButton(
      CartProvider cart, Set<String> soldOutNames, bool storeClosed) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isCreatingOrder ||
                cart.isRestoringSavedCart ||
                soldOutNames.isNotEmpty ||
                storeClosed
            ? null
            : _navigateToPayment,
        style: ElevatedButton.styleFrom(
          backgroundColor: PremiumTokens.darkGreen,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: DesignTokens.space16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PremiumTokens.buttonRadius),
            side: const BorderSide(color: PremiumTokens.gold),
          ),
          elevation: DesignTokens.elevationMedium,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.payment,
              size: 20,
            ),
            const SizedBox(width: DesignTokens.space8),
            Text(
              storeClosed
                  ? 'Store closed'
                  : soldOutNames.isNotEmpty
                      ? 'Remove sold-out items to continue'
                      : 'Proceed to Payment • A\$${(cart.totalAmount + (cart.totalAmount > 500 ? 0 : 40) + (cart.totalAmount * 0.18) - _discountFor(cart.totalAmount, cart.totalAmount > 500 ? 0 : 40)).toStringAsFixed(2)}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }


  double _promoDiscountFor(double subtotal, double deliveryFee) {
    double discount = 0;
    if (_promoType == 'percentage') {
      discount = subtotal * _promoValue / 100;
    } else if (_promoType == 'free_delivery') {
      discount = deliveryFee;
    } else {
      discount = _promoValue;
    }
    return discount < 0 ? 0 : discount;
  }

  double _discountFor(double subtotal, double deliveryFee) {
    double discount = 0;
    if (_promoType == 'percentage') {
      discount = subtotal * _promoValue / 100;
    } else if (_promoType == 'free_delivery') {
      discount = deliveryFee;
    } else {
      discount = _promoValue;
    }
    discount += _memberMoneyDiscount;
    discount += _giftDiscountFor(subtotal, deliveryFee);
    final cap = subtotal + deliveryFee + subtotal * 0.18;
    if (discount > cap) discount = cap;
    return discount < 0 ? 0 : discount;
  }

  Future<void> _applyPromo(CartProvider cart) async {
    final code = _promoController.text.trim().toUpperCase();
    if (code.isEmpty) return;
    try {
      // Single-field query only: code+isActive needs a composite index.
      final query = await FirebaseFirestore.instance
          .collection('promo_codes')
          .where('code', isEqualTo: code)
          .get();
      final activeDocs =
          query.docs.where((d) => d.data()['isActive'] == true).toList();
      if (activeDocs.isEmpty) {
        final looksLikeReferral = RegExp(r'^DN[A-Z0-9]{8}$').hasMatch(code);
        setState(() {
          _appliedPromoCode = '';
          _promoMessage = looksLikeReferral
              ? 'That is a referral code, not a promo code. '
                  'Enter it in Profile > Refer a Friend.'
              : 'Invalid or inactive promo code';
        });
        return;
      }
      final data = activeDocs.first.data();
      final expiry = data['expiryDate'];
      final validUntil = data['validUntil'];
      final now = DateTime.now();
      final expired = (expiry is Timestamp && expiry.toDate().isBefore(now)) ||
          (validUntil is num &&
              DateTime.fromMillisecondsSinceEpoch(validUntil.toInt())
                  .isBefore(now));
      if (expired) {
        setState(() {
          _appliedPromoCode = '';
          _promoMessage = 'Promo code expired';
        });
        return;
      }
      // Usage limit per customer (default once). Count paid orders.
      final usageLimit = (data['usageLimit'] as num?)?.toInt() ?? 1;
      final uid = context.read<AuthProvider>().user?.uid;
      if (uid != null && usageLimit > 0) {
        final own = await FirebaseFirestore.instance
            .collection('orders')
            .where('userId', isEqualTo: uid)
            .get();
        final usedCount = own.docs.where((d) {
          final o = d.data();
          return o['promoCode'] == code &&
              o['paymentStatus'] == 'succeeded';
        }).length;
        if (usedCount >= usageLimit) {
          setState(() {
            _appliedPromoCode = '';
            _promoMessage =
                'You have already used $code ($usedCount/$usageLimit)';
          });
          return;
        }
      }
      final minOrder = (data['minOrderAmount'] as num?)?.toDouble() ?? 0;
      if (cart.totalAmount < minOrder) {
        setState(() {
          _appliedPromoCode = '';
          _promoMessage =
              'Minimum order A\$${minOrder.toStringAsFixed(2)} required';
        });
        return;
      }
      setState(() {
        _appliedPromoCode = code;
        _promoType = data['type']?.toString() ?? 'fixed_amount';
        _promoValue = (data['value'] as num?)?.toDouble() ?? 0;
        _promoMessage = 'Promo applied: $code';
      });
    } catch (e) {
      setState(() => _promoMessage = 'Could not check promo code: $e');
      debugPrint('Promo check failed: $e');
    }
  }

  Future<void> _navigateToPayment() async {
    final cart = Provider.of<CartProvider>(context, listen: false);

    if (cart.isRestoringSavedCart) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Restoring your saved cart. Please wait.')),
      );
      return;
    }

    if (cart.items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your cart is empty')),
      );
      return;
    }

    if (!context.read<AuthProvider>().isAuthenticated) {
      final cartRoute = ModalRoute.of(context);
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AuthWelcomeScreen(
            requiresAuthentication: true,
            onAuthenticated: () {
              if (!mounted) return;
              Navigator.of(context).popUntil((route) => route == cartRoute);
              _openPayment(cart);
            },
          ),
        ),
      );
      return;
    }

    await _openPayment(cart);
  }

  Future<void> _openPayment(CartProvider cart) async {
    if (_isCreatingOrder) return;
    if (cart.isRestoringSavedCart) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Restoring your saved cart. Please try again shortly.'),
          ),
        );
      }
      return;
    }
    setState(() => _isCreatingOrder = true);

    try {
      final user = context.read<AuthProvider>().user;
      if (user == null) {
        throw StateError('Please sign in before placing your order.');
      }

      // Phase 2: store open / Busy Mode check before creating the order.
      // If storeSettings is missing or rules are not published yet, fail
      // open so checkout is not broken; once rules v5 is published the
      // closed / busy states below take effect.
      var prepMinutes = 20;
      var busyMode = false;
      try {
        final storeDoc = await FirebaseFirestore.instance
            .collection('storeSettings')
            .doc('main')
            .get();
        final store = storeDoc.data();
        if (store != null) {
          prepMinutes = (store['prepMinutes'] as num?)?.toInt() ?? 20;
          busyMode = store['busyMode'] == true;
          if (busyMode) {
            prepMinutes +=
                (store['busyExtraMinutes'] as num?)?.toInt() ?? 15;
          }
          // Same rule as the banner/button: once opening time is
          // reached the store is open for checkout too, unless it is
          // holiday-closed. (Raw isOpen here blocked payment after
          // the countdown cleared.)
          final closed = storeEffectivelyClosed(store) && !_hasFutureSchedule;
          if (closed) {
            if (!mounted) return;
            final note = store['holidayNote']?.toString() ?? '';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(note.isNotEmpty
                    ? 'Delhi Nights is closed: $note'
                    : 'Delhi Nights is currently closed. Please order when we reopen.'),
                duration: const Duration(seconds: 6),
              ),
            );
            return;
          }
          if (busyMode) {
            if (!mounted) return;
            final proceed = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Busy Mode'),
                content: Text(
                  'Kitchen is busy. Preparation may take about '
                  '$prepMinutes minutes. Continue to payment?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Continue'),
                  ),
                ],
              ),
            );
            if (proceed != true) return;
          }
        }
      } catch (error) {
        debugPrint('Store settings check skipped: $error');
      }

      // Phase 2: block sold-out items already in the cart.
      try {
        final soldOut = <String>[];
        for (final item in cart.items.values) {
          // Customer menu uses local dummy item ids, Admin uses Firestore
          // document ids, so match by dish name (id check as fallback).
          // Duplicate dishes: sold out only if every matching doc is off.
          final byName = await FirebaseFirestore.instance
              .collection('menuItems')
              .where('name', isEqualTo: item.name)
              .get();
          var matches = byName.docs.map((d) => d.data()).toList();
          if (matches.isEmpty && item.id.isNotEmpty) {
            final byId = await FirebaseFirestore.instance
                .collection('menuItems')
                .doc(item.id)
                .get();
            final data = byId.data();
            if (data != null) matches = [data];
          }
          if (matches.isNotEmpty &&
              matches.every((menu) =>
                  menu['inStock'] == false ||
                  menu['isAvailable'] == false)) {
            soldOut.add(item.name);
          }
        }
        if (soldOut.isNotEmpty) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Sold out: ${soldOut.join(', ')}. Please remove from cart.',
              ),
              duration: const Duration(seconds: 6),
            ),
          );
          return;
        }
      } catch (error) {
        debugPrint('Menu availability check skipped: $error');
      }

      final subtotal = cart.totalAmount;
      final deliveryFee = _deliveryFeeFor(subtotal);
      final tax = subtotal * 0.18;
      final discount = _discountFor(subtotal, deliveryFee);
      final totalAmount = subtotal + deliveryFee + tax - discount;
      var customerName = user.displayName ?? 'Customer';
      var customerAddress = '';
      var customerPhone = user.phoneNumber ?? '';
      try {
        final profile = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final data = profile.data() ?? {};
        customerName =
            (data['name'] ?? data['fullName'] ?? customerName).toString();
        customerPhone =
            (data['phoneNumber'] ?? data['phone'] ?? customerPhone).toString();
        customerAddress = [
          data['address'],
          data['suburb'],
          data['state'],
          data['postcode'],
        ].where((v) => v != null && '$v'.trim().isNotEmpty).join(', ');
      } catch (_) {}
      await BranchService.load();
      final orderRef = FirebaseFirestore.instance.collection('orders').doc();
      await orderRef.set({
        'userId': user.uid,
        'customerId': user.uid,
        'userEmail': user.email,
        'customerName': customerName,
        'customerAddress': (widget.deliveryAddress != null && widget.deliveryAddress!.trim().isNotEmpty) ? widget.deliveryAddress!.trim() : customerAddress,
        'orderType': _isPickup ? 'pickup' : widget.orderType,
        ...BranchService.orderFields,
        'scheduledFor': widget.scheduledFor == null ? null : Timestamp.fromDate(widget.scheduledFor!),
        'pickupTime': widget.scheduledFor?.toIso8601String() ?? '',
        'addressType': widget.addressType ?? '',
        'customerPhone': customerPhone,
        'items': cart.items.values.map((item) => item.toJson()).toList(),
        'subtotal': subtotal,
        'deliveryFee': deliveryFee,
        'tax': tax,
        'totalAmount': totalAmount,
        'discount': discount,
        'promoCode': _appliedPromoCode,
        'rewardPointsUsed':
            _memberMoneyDiscount > 0 ? LoyaltyService.pointsPerReward : 0,
        'memberMoneyDiscount': _memberMoneyDiscount,
        'giftCardDiscount': _giftDiscountFor(subtotal, deliveryFee),
        'rewardPointsEarned': subtotal.floor(),
        'currency': 'AUD',
        'status': 'draft',
        'paymentStatus': 'unpaid',
        'paymentMethod': 'card',
        'prepMinutes': prepMinutes,
        'busyMode': busyMode,
        'orderTime': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      final result = await Navigator.push<Object?>(
        context,
        MaterialPageRoute(
          builder: (_) => ElementsPaymentScreen(
            discount: discount,
            promoCode: _appliedPromoCode,
            promoDiscount: _promoDiscountFor(subtotal, deliveryFee),
            memberMoneyDiscount: _memberMoneyDiscount,
            giftDiscount: _giftDiscountFor(subtotal, deliveryFee),
          ),
        ),
      );
      if (result == true || (result is Map && result['success'] == true)) {
        final paymentIntentId =
            result is Map ? result['paymentIntentId']?.toString() : null;
        var orderFinalized = true;
        try {
          await orderRef.update({
            'status': 'pending',
            'orderStage': 'placed',
            'paymentStatus': 'succeeded',
            'paymentMethod': 'card',
            if (paymentIntentId != null && paymentIntentId.isNotEmpty)
              'paymentIntentId': paymentIntentId,
            'paidAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (error) {
          orderFinalized = false;
          debugPrint('Payment succeeded, but order ${orderRef.id} '
              'could not be marked paid: $error');
        }

        await NotificationService().notifyAdmin(
          type: 'new_order',
          title: 'New paid order',
          body:
              'Order #${orderRef.id.substring(0, 8)} - ${user.displayName ?? 'Customer'} - A\$${totalAmount.toStringAsFixed(2)}',
          orderId: orderRef.id,
          dedupeKey: '${orderRef.id}_new_order',
        );
        if (_memberMoneyDiscount > 0) {
          await NotificationService().notifyAdmin(
            type: 'reward_redeemed',
            title: 'Member money redeemed',
            body: 'A\$10 reward used on order #${orderRef.id.substring(0, 8)}',
            orderId: orderRef.id,
            dedupeKey: '${orderRef.id}_reward_redeemed',
          );
        }
        try {
          var giftRemaining = _giftDiscountFor(subtotal, deliveryFee);
          for (final giftDoc in _giftDocs) {
            if (giftRemaining <= 0) break;
            final balance =
                (giftDoc.data()['balance'] as num?)?.toDouble() ?? 0;
            if (balance <= 0) continue;
            final deduct =
                balance < giftRemaining ? balance : giftRemaining;
            await giftDoc.reference.update({
              'balance': balance - deduct,
              'lastOrderId': orderRef.id,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            giftRemaining -= deduct;
          }
        } catch (error) {
          debugPrint('Gift card deduction skipped: $error');
        }
        try {
          if (_memberMoneyDiscount > 0) {
            await LoyaltyService()
                .redeemForOrder(userId: user.uid, orderId: orderRef.id);
          }
          await LoyaltyService().awardForOrder(
            userId: user.uid,
            orderId: orderRef.id,
            subtotal: subtotal,
          );
        } catch (error) {
          debugPrint('Rewards update skipped: $error');
        }
        try {
          final referralRef = FirebaseFirestore.instance
              .collection('referrals')
              .doc(user.uid);
          final referral = await referralRef.get();
          if (referral.exists &&
              referral.data()?['status'] == 'pending') {
            await referralRef.update({
              'status': 'completed',
              'completedOrderId': orderRef.id,
              'completedAt': FieldValue.serverTimestamp(),
            });
            await LoyaltyService().awardBonus(
              userId: user.uid,
              recordId: 'referral_friend_${user.uid}',
              points: 100,
              description: 'Referral welcome points',
            );
          }
        } catch (error) {
          debugPrint('Referral completion skipped: $error');
        }
        cart.clear();
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const PaymentSuccessScreen()),
        );
        if (!orderFinalized) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Payment succeeded, but order ${orderRef.id} is still marked as a draft. '
                'Please contact support.',
              ),
              duration: const Duration(seconds: 8),
            ),
          );
        }
      }
    } catch (error) {
      debugPrint('Checkout order persistence failed: $error');
      if (mounted) {
        final message = error is FirebaseException
            ? switch (error.code) {
                'permission-denied' =>
                  'Firebase denied saving this order. Check that the latest Firestore rules are deployed and App Check accepts this app.',
                'unavailable' =>
                  'Firebase is unavailable. Check your connection and try again.',
                _ => 'Could not save your order draft (${error.code}): '
                    '${error.message ?? error}',
              }
            : 'Could not save your order draft: $error';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } finally {
      if (mounted) setState(() => _isCreatingOrder = false);
    }
  }

  void _showRemoveDialog(
      BuildContext context, CartProvider cart, CartItem cartItem) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(DesignTokens.radiusXLarge),
        ),
        title: const Text(
          'Remove Item',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: PremiumTokens.ink,
          ),
        ),
        content: Text(
          'Are you sure you want to remove ${cartItem.title} from your cart?',
          style: const TextStyle(
            color: PremiumTokens.muted,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(
                color: PremiumTokens.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              cart.removeItem(cartItem.id);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('${cartItem.title} removed from cart'),
                  backgroundColor: DesignTokens.errorRed,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(DesignTokens.radiusLarge),
                  ),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: DesignTokens.errorRed,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
              ),
            ),
            child: const Text(
              'Remove',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}