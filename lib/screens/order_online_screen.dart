import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/design_tokens.dart';
import '../providers/cart_provider.dart';
import '../models/menu_item.dart';
import '../widgets/enhanced_menu_item_card.dart';
import 'enhanced_cart_screen.dart';

class OrderOnlineScreen extends StatefulWidget {
  const OrderOnlineScreen({super.key});

  @override
  State<OrderOnlineScreen> createState() => _OrderOnlineScreenState();
}

class _OrderOnlineScreenState extends State<OrderOnlineScreen> {
  String _selectedDeliveryType = 'delivery';
  String _deliveryAddress = '';
  final TextEditingController _addressController = TextEditingController();
  String _selectedAddressType = 'Home';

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
                    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF5B463E))));
                }),
            const SizedBox(height: 12),
            _buildPopularItems(),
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
    
    return Card(
      elevation: DesignTokens.elevationSmall,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
      ),
      child: Padding(
        padding: const EdgeInsets.all(DesignTokens.space16),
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
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMedium),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(DesignTokens.radiusMedium),
                  borderSide: const BorderSide(color: DesignTokens.primaryOrange),
                ),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: DesignTokens.space12),
            const Text(
              'Address Type',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: DesignTokens.neutralGrey700,
              ),
            ),
            const SizedBox(height: DesignTokens.space8),
            Row(
              children: [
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
    final popularItems = [
      MenuItem(id: '1', name: 'Butter Chicken',
          description: 'Creamy tomato curry with tender chicken', price: 18.99,
          imageUrl: 'assets/images/butter_chicken.svg', category: 'Main Course',
          isVegetarian: false, isSpicy: true),
      MenuItem(id: '2', name: 'Garlic Naan',
          description: 'Tandoor flatbread with roasted garlic & ghee', price: 4.49,
          imageUrl: 'assets/images/garlic_naan.svg', category: 'Breads',
          isVegetarian: true, isSpicy: false),
      MenuItem(id: '3', name: 'Lamb Rogan Josh',
          description: 'Slow-braised Kashmiri lamb in spiced gravy', price: 19.99,
          imageUrl: 'assets/images/lamb_rogan_josh.svg', category: 'Main Course',
          isVegetarian: false, isSpicy: true),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(child: Text('Popular Items',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF30221E)))),
        TextButton(onPressed: () {}, child: const Text('View full menu',
            style: TextStyle(color: Color(0xFF173D2A), fontWeight: FontWeight.w700))),
      ]),
      const SizedBox(height: 8),
      ...popularItems.map((item) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: EnhancedMenuItemCard(item: item),
      )),
    ]);
  }

  Widget _buildCartSummary() {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        if (cart.items.isEmpty) {
          return const SizedBox();
        }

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
                        'A\$50.00',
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
                      'A\$${(_selectedDeliveryType == 'delivery' ? cart.totalAmount + 50 : cart.totalAmount).toStringAsFixed(2)}',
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
                        borderRadius: BorderRadius.circular(DesignTokens.radiusMedium),
                      ),
                    ),
                    child: const Text(
                      'Proceed to Checkout',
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
    if (cart.items.isEmpty) return false;
    if (_selectedDeliveryType == 'delivery' && _deliveryAddress.trim().isEmpty) return false;
    return true;
  }

  void _proceedToCheckout() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => const EnhancedCartScreen(),
      ),
    );
  }

  void _getCurrentLocation() {
    _addressController.text = '123 Main Street, Mumbai, Maharashtra 400001';
    setState(() => _deliveryAddress = _addressController.text);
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
          color: isSelected ? DesignTokens.primaryOrange.withValues(alpha: 0.1) : DesignTokens.neutralGrey100,
          borderRadius: BorderRadius.circular(DesignTokens.radiusSmall),
          border: Border.all(
            color: isSelected ? DesignTokens.primaryOrange : DesignTokens.neutralGrey300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected ? DesignTokens.primaryOrange : DesignTokens.neutralGrey700,
          ),
        ),
      ),
    );
  }
}