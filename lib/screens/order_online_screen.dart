import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/design_tokens.dart';
import '../providers/cart_provider.dart';
import '../models/menu_item.dart';
import '../widgets/enhanced_menu_item_card.dart';
import 'enhanced_cart_screen.dart';
import '../services/current_location.dart';

class OrderOnlineScreen extends StatefulWidget {
  const OrderOnlineScreen({super.key, this.onBrowseMenu});
  final VoidCallback? onBrowseMenu;

  @override
  State<OrderOnlineScreen> createState() => _OrderOnlineScreenState();
}

class _OrderOnlineScreenState extends State<OrderOnlineScreen> {
  String _selectedDeliveryType = 'delivery';
  String _deliveryAddress = '';
  final TextEditingController _addressController = TextEditingController();
  String _selectedAddressType = 'Home';
  bool _storeClosed = false;

  @override
  void initState() {
    super.initState();
    _prefillAddress();
    _loadStoreState();
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) context.read<CartProvider>().setMode('delivery'); });
  }

  Future<void> _loadStoreState() async {
    FirebaseFirestore.instance.collection('storeSettings').doc('main').snapshots().listen((snap) {
      final store = snap.data() ?? const <String, dynamic>{};
      final closed = store['isOpen'] == false || store['holidayClosed'] == true;
      if (mounted && closed != _storeClosed) setState(() => _storeClosed = closed);
    });
  }

  Future<void> _prefillAddress() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final d = doc.data() ?? const <String, dynamic>{};
      final parts = [d['address'], d['suburb'], d['state'], d['postcode']]
          .where((e) => e != null && e.toString().trim().isNotEmpty)
          .map((e) => e.toString().trim()).join(', ');
      if (parts.isNotEmpty && mounted && _deliveryAddress.isEmpty) {
        setState(() { _deliveryAddress = parts; _addressController.text = parts; });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('storeSettings').doc('main').snapshots(),
              builder: (context, snap) {
                final store = snap.data?.data() ?? const <String, dynamic>{};
                final closed = store['isOpen'] == false || store['holidayClosed'] == true;
                final busy = store['busyMode'] == true;
                if (!closed && !busy) return const SizedBox();
                return Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: closed ? const Color(0xFFFDE8E8) : const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text(closed
                      ? 'Delhi Nights is currently closed. Please order when we reopen.'
                      : 'Busy mode: orders may take longer than usual.',
                    style: TextStyle(fontWeight: FontWeight.w700,
                        color: closed ? const Color(0xFFB3261E) : const Color(0xFF8A5A00))));
              }),
            _buildDeliveryOptions(),
            const SizedBox(height: 12),
            _buildAddressSection(),
            const SizedBox(height: 12),
            if (_selectedDeliveryType == 'delivery')
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseFirestore.instance.collection('storeSettings').doc('main').snapshots(),
                builder: (context, snap) {
                  final mode = snap.data?.data()?['deliveryProvider']?.toString() ?? 'auto';
                  final data = snap.data?.data() ?? const <String, dynamic>{};
                  final providers = <String>[
                    if (data['ownDriverEnabled'] != false) 'Delhi Nights driver',
                    if (data['uberDriverEnabled'] == true) 'Uber courier',
                    if (data['doordashEnabled'] == true) 'DoorDash courier',
                  ];
                  final text = mode == 'uber'
                      ? '🚗 Delivered by Uber courier'
                      : mode == 'doordash'
                          ? '🛍️ Delivered by DoorDash courier'
                          : mode == 'own'
                              ? '🛵 Delivered by Delhi Nights driver'
                              : '🛵 Delivered by ${providers.isEmpty ? 'Delhi Nights driver' : providers.join(', or ')}';
                  return Padding(padding: const EdgeInsets.only(top: 8),
                    child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF173D2A))));
                }),
            const SizedBox(height: 12),
            _buildPopularItems(),
            const SizedBox(height: 12),
            _buildRewardsSection(),
            const SizedBox(height: 12),
            _buildCartSummary(),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryOptions() {
    Widget pill(String emoji, String label, String sub, String value) {
      final selected = _selectedDeliveryType == value;
      return Expanded(child: GestureDetector(
        onTap: () => setState(() => _selectedDeliveryType = value),
        child: AnimatedContainer(duration: const Duration(milliseconds: 180), height: 48,
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF173D2A) : Colors.transparent,
            borderRadius: BorderRadius.circular(999)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(emoji, style: const TextStyle(fontSize: 20,
                fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji'])),
            const SizedBox(width: 6),
            Column(mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800,
                    color: selected ? Colors.white : const Color(0xFF5B463E))),
                Text(sub, style: TextStyle(fontSize: 11,
                    color: selected ? Colors.white70 : const Color(0xFF8A7A72))),
              ]),
          ]))));
    }
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFFFF8F5),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFF0D9CF))),
      child: Row(children: [
        pill('🛵', 'Delivery', '30-45 mins', 'delivery'),
        const SizedBox(width: 8),
        pill('🏪', 'Pickup', '15-20 mins', 'pickup'),
      ]),
    );
  }

  Widget _buildAddressSection() {
    if (_selectedDeliveryType == 'pickup') return const SizedBox();
    
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE8DDD5))),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.location_on,
                  color: DesignTokens.primaryOrange,
                  size: 20,
                ),
                const SizedBox(width: DesignTokens.space8),
                const Text(
                  'Delivery Address',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: DesignTokens.neutralGrey800,
                  ),
                ),
                const Spacer(),
                Chip(label: const Text('🕐 30–45 mins', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    visualDensity: VisualDensity.compact),
              ],
            ),
            const SizedBox(height: DesignTokens.space16),
            TextField(
              controller: _addressController,
              onChanged: (value) => setState(() => _deliveryAddress = value),
              decoration: InputDecoration(
                hintText: 'Enter your complete address...',
                prefixIcon: const Icon(Icons.home_outlined),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.my_location),
                  onPressed: _getCurrentLocation,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(999),
                  borderSide: const BorderSide(color: Color(0xFF173D2A)),
                ),
              ),
              maxLines: 1,
            ),
            const SizedBox(height: DesignTokens.space12),
            Row(
              children: [
                const Text('Address Type',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF5B463E))),
                const SizedBox(width: 12),
                _AddressTypeChip(
                  label: 'Home',
                  isSelected: _selectedAddressType == 'Home',
                  onTap: () => _selectAddressType('Home'),
                ),
                const SizedBox(width: DesignTokens.space8),
                _AddressTypeChip(
                  label: 'Work',
                  isSelected: _selectedAddressType == 'Work',
                  onTap: () => _selectAddressType('Work'),
                ),
                const SizedBox(width: DesignTokens.space8),
                _AddressTypeChip(
                  label: 'Other',
                  isSelected: _selectedAddressType == 'Other',
                  onTap: () => _selectAddressType('Other'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEstimatedTime() {
    return Card(
      elevation: DesignTokens.elevationSmall,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(DesignTokens.space8),
              decoration: BoxDecoration(
                color: DesignTokens.primaryOrange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(DesignTokens.radiusSmall),
              ),
              child: const Icon(
                Icons.schedule,
                color: DesignTokens.primaryOrange,
                size: 20,
              ),
            ),
            const SizedBox(width: DesignTokens.space12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Estimated Time',
                  style: TextStyle(
                    fontSize: 14,
                    color: DesignTokens.neutralGrey600,
                  ),
                ),
                const SizedBox(height: DesignTokens.space4),
                Text(
                  _selectedDeliveryType == 'delivery' ? '30-45 minutes' : '15-20 minutes',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: DesignTokens.neutralGrey800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopularItems() {
    return Consumer<CartProvider>(builder: (context, cart, _) {
      final items = cart.items.values.toList();
      return Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE7C7BE), width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Text('🍽️', style: TextStyle(fontSize: 18)), const SizedBox(width: 8),
            Expanded(child: Text('Order Items${cart.itemCount > 0 ? ' (${cart.itemCount})' : ''}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF2E211E)))),
            TextButton(onPressed: () {
                if (widget.onBrowseMenu != null) { widget.onBrowseMenu!(); }
                else { Navigator.pushNamed(context, '/homeScreen'); }
              }, child: const Text('Browse Menu')),
          ]),
          const Text('Browse the menu and add items. They will show here.',
              style: TextStyle(fontSize: 12, color: Color(0xFF735A52))),
          if (items.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 8),
              child: Text('No items selected yet.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)))
          else ...[
            const SizedBox(height: 6),
            ...items.map((i) => Row(children: [
              Expanded(child: Text('${i.name} x${i.quantity}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
              Text('A\$${(i.price * i.quantity).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w700)),
              IconButton(icon: const Icon(Icons.remove_circle_outline, size: 20), visualDensity: VisualDensity.compact,
                  onPressed: () => cart.decreaseQuantity(i.id)),
              IconButton(icon: const Icon(Icons.add_circle_outline, size: 20), visualDensity: VisualDensity.compact,
                  onPressed: () => cart.updateQuantity(i.id, i.quantity + 1)),
            ])),
            const Divider(),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Items subtotal', style: TextStyle(fontWeight: FontWeight.w800)),
              Text('A\$${cart.totalAmount.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB63D12))),
            ]),
          ],
        ]));
    });
  }


  Widget _buildRewardsSection() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE7C7BE), width: 1.5), borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('🎁 Rewards, Gift Card & Promo',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF2E211E))),
        const SizedBox(height: 6),
        if (uid == null)
          const Text('Sign in to see rewards, gift card and promo codes.',
              style: TextStyle(fontSize: 13, color: Color(0xFF735A52)))
        else ...[
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('user_loyalty_data').doc(uid).snapshots(),
            builder: (context, snap) {
              final points = (snap.data?.data()?['availablePoints'] as num?)?.toInt() ?? 0;
              final text = points >= 200
                  ? 'Rewards: $points points. \$10 member money ready at checkout.'
                  : 'Rewards: $points points. ${200 - points} more for \$10 member money.';
              return Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600));
            }),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('gift_cards').where('ownerId', isEqualTo: uid).snapshots(),
            builder: (context, snap) {
              var balance = 0.0;
              for (final d in snap.data?.docs ?? const []) {
                balance += (d.data()['balance'] as num?)?.toDouble() ?? 0;
              }
              return Padding(padding: const EdgeInsets.only(top: 4),
                child: Text('Gift card balance: A\$${balance.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)));
            }),
          const Padding(padding: EdgeInsets.only(top: 8, bottom: 6),
            child: Text('Available promo codes', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('promo_codes').where('isActive', isEqualTo: true).snapshots(),
            builder: (context, snap) {
              final docs = snap.data?.docs ?? const [];
              if (docs.isEmpty) return const Text('No promo codes available.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF735A52)));
              return Wrap(spacing: 8, runSpacing: 8, children: docs.map((d) {
                final data = d.data();
                final code = data['code']?.toString() ?? '';
                final title = data['title']?.toString() ?? '';
                return ActionChip(
                  avatar: const Icon(Icons.local_offer, size: 16),
                  label: Text('$code - $title'),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Apply $code at checkout'))),
                );
              }).toList());
            }),
          const Padding(padding: EdgeInsets.only(top: 6),
            child: Text('Apply rewards, gift card and promo at checkout.',
                style: TextStyle(fontSize: 12, color: Color(0xFF735A52)))),
        ],
      ]));
  }

  Widget _buildCartSummary() {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {

        return Card(
          elevation: DesignTokens.elevationMedium,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
          ),
          child: Padding(
            padding: const EdgeInsets.all(DesignTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Order Summary',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: DesignTokens.neutralGrey800,
                  ),
                ),
                const SizedBox(height: DesignTokens.space12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${cart.totalItems} items',
                      style: const TextStyle(
                        fontSize: 14,
                        color: DesignTokens.neutralGrey600,
                      ),
                    ),
                    Text(
                      'A\$${cart.totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: DesignTokens.neutralGrey800,
                      ),
                    ),
                  ],
                ),
                if (_selectedDeliveryType == 'delivery') ...[
                  const SizedBox(height: DesignTokens.space4),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Delivery Fee:',
                        style: TextStyle(
                          fontSize: 14,
                          color: DesignTokens.neutralGrey600,
                        ),
                      ),
                      Text(
                        'A\$40.00',
                        style: TextStyle(
                          fontSize: 14,
                          color: DesignTokens.neutralGrey800,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: DesignTokens.space8),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total:',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: DesignTokens.neutralGrey800,
                      ),
                    ),
                    Text(
                      'A\$${(_selectedDeliveryType == 'delivery' ? cart.totalAmount + 40 + cart.totalAmount * 0.18 : cart.totalAmount).toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: DesignTokens.primaryOrange,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: DesignTokens.space16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _canProceedToCheckout() ? _proceedToCheckout : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DesignTokens.primaryOrange,
                      foregroundColor: DesignTokens.neutralWhite,
                      padding: const EdgeInsets.symmetric(
                        vertical: DesignTokens.space16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(
                      _storeClosed
                          ? 'Store closed'
                          : cart.items.isEmpty
                          ? 'Add items to checkout'
                          : (_selectedDeliveryType == 'delivery' && _deliveryAddress.trim().isEmpty)
                              ? 'Enter delivery address'
                              : 'Proceed to Checkout',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _canProceedToCheckout() {
    final cart = Provider.of<CartProvider>(context, listen: false);
    if (_storeClosed) return false;
    if (cart.items.isEmpty) return false;
    if (_selectedDeliveryType == 'delivery' && _deliveryAddress.trim().isEmpty) return false;
    return true;
  }

  void _proceedToCheckout() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EnhancedCartScreen(
          orderType: _selectedDeliveryType,
          deliveryAddress: _deliveryAddress,
          addressType: _selectedAddressType,
        ),
      ),
    );
  }

  Future<void> _getCurrentLocation() async {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Getting your current location...')));
    final address = await currentAddress();
    if (!mounted) return;
    if (address == null || address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Location not available. Please allow location and try again.')));
      return;
    }
    setState(() { _deliveryAddress = address; _addressController.text = address; });
  }

  void _selectAddressType(String type) {
    setState(() => _selectedAddressType = type);
  }
}

class _DeliveryOptionCard extends StatelessWidget {
  const _DeliveryOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foregroundColor = isSelected
        ? DesignTokens.primaryOrange
        : DesignTokens.neutralGrey800;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        constraints: const BoxConstraints(minHeight: 82),
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space16,
          vertical: DesignTokens.space12,
        ),
        decoration: BoxDecoration(
          color: isSelected
              ? DesignTokens.primaryOrange.withValues(alpha: 0.1)
              : DesignTokens.neutralWhite,
          borderRadius: BorderRadius.circular(DesignTokens.radiusXLarge),
          border: Border.all(
            color: isSelected
                ? DesignTokens.primaryOrange
                : DesignTokens.neutralGrey300,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? DesignTokens.primaryOrange
                  : DesignTokens.neutralGrey600,
              size: 30,
            ),
            const SizedBox(width: DesignTokens.space12),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: foregroundColor,
                    ),
                  ),
                  const SizedBox(height: DesignTokens.space4),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: DesignTokens.neutralGrey600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddressTypeChip extends StatelessWidget {
  const _AddressTypeChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: DesignTokens.space12,
          vertical: DesignTokens.space8,
        ),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF173D2A) : const Color(0xFFF1E9E2),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? const Color(0xFF173D2A) : const Color(0xFFE0D2C6),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected ? Colors.white : const Color(0xFF5B463E),
          ),
        ),
      ),
    );
  }
}