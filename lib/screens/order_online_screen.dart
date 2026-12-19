import 'dart:async';
import '../widgets/dish_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../theme/design_tokens.dart';
import '../theme/premium_tokens.dart';
import '../providers/cart_provider.dart';
import '../models/menu_item.dart';
import '../widgets/enhanced_menu_item_card.dart';
import 'enhanced_cart_screen.dart';
import '../services/current_location.dart';
import '../widgets/store_countdown_banner.dart';

class OrderOnlineScreen extends StatefulWidget {
  const OrderOnlineScreen({super.key, this.onBrowseMenu});
  final VoidCallback? onBrowseMenu;

  @override
  State<OrderOnlineScreen> createState() => _OrderOnlineScreenState();
}

class _OrderOnlineScreenState extends State<OrderOnlineScreen> {
  String _selectedDeliveryType = 'pickup';
  String _deliveryAddress = '';
  final TextEditingController _addressController = TextEditingController();
  String _selectedAddressType = 'Home';
  bool _storeClosed = false;
  Map<String, dynamic> _store = const {};
  Timer? _openTimer;
  DateTime? _pickupAt;
  // Rewards/gift/promo live in cart checkout; hidden here for now.
  static const bool _showRewardsSection = false;
  static const bool _showOrderSummary = false;

  @override
  void initState() {
    super.initState();
    _prefillAddress();
    _loadSavedPickupTime();
    _loadStoreState();
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) context.read<CartProvider>().setMode('delivery'); });
  }

  // Pickup time saved by voice assistant / time picker, shared selection.
  Future<void> _loadSavedPickupTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = DateTime.tryParse(prefs.getString('pickup_time_iso') ?? '');
      if (saved != null && saved.isAfter(DateTime.now()) && mounted) {
        setState(() => _pickupAt = saved);
      }
    } catch (_) {}
  }

  bool _withinPickupHours(DateTime when) {
    if (_store['holidayClosed'] == true) return false;
    final hours = _store['hours'];
    if (hours is! Map) return true;
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    for (final offset in [0, -1]) {
      final day = DateTime(when.year, when.month, when.day).add(Duration(days: offset));
      final text = hours[days[day.weekday - 1]]?.toString() ?? '';
      if (text.toLowerCase().contains('closed')) continue;
      final m = RegExp(r'(\d{1,2}):(\d{2})').allMatches(text).toList();
      if (m.length < 2) continue;
      final open = DateTime(day.year, day.month, day.day,
          int.parse(m[0].group(1)!), int.parse(m[0].group(2)!));
      var close = DateTime(day.year, day.month, day.day,
          int.parse(m[1].group(1)!), int.parse(m[1].group(2)!));
      if (!close.isAfter(open)) close = close.add(const Duration(days: 1));
      if (!when.isBefore(open) && !when.isAfter(close)) return true;
    }
    return false;
  }

  Future<void> _loadStoreState() async {
    FirebaseFirestore.instance.collection('storeSettings').doc('main').snapshots().listen((snap) {
      _store = snap.data() ?? const <String, dynamic>{};
      final closed = storeEffectivelyClosed(_store);
      if (mounted) setState(() => _storeClosed = closed);
    });
    _openTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final closed = storeEffectivelyClosed(_store);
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
    _openTimer?.cancel();
    _addressController.dispose();
    super.dispose();
  }


  // Bookable pickup slots: future times inside opening hours only.
  // Invalid/past/closed times are never shown, same control as Reserve.
  List<DateTime> _pickupSlots() {
    if (_store['holidayClosed'] == true) return const [];
    final hours = _store['hours'];
    if (hours is! Map) return const [];
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    final now = DateTime.now();
    final earliest = now.add(const Duration(minutes: 15));
    final slots = <DateTime>{};
    for (final offset in [-1, 0, 1]) {
      final day = DateTime(now.year, now.month, now.day).add(Duration(days: offset));
      final text = hours[days[day.weekday - 1]]?.toString() ?? '';
      if (text.toLowerCase().contains('closed')) continue;
      final m = RegExp(r'(\d{1,2}):(\d{2})').allMatches(text).toList();
      if (m.length < 2) continue;
      final open = DateTime(day.year, day.month, day.day,
          int.parse(m[0].group(1)!), int.parse(m[0].group(2)!));
      var close = DateTime(day.year, day.month, day.day,
          int.parse(m[1].group(1)!), int.parse(m[1].group(2)!));
      if (!close.isAfter(open)) close = close.add(const Duration(days: 1));
      var slot = open.isAfter(earliest) ? open : earliest;
      final rem = slot.minute % 15;
      if (rem != 0 || slot.second > 0) {
        slot = DateTime(slot.year, slot.month, slot.day, slot.hour, slot.minute)
            .add(Duration(minutes: rem == 0 ? 15 : 15 - rem));
      }
      while (!slot.isAfter(close)) {
        if (slot.isAfter(now)) slots.add(slot);
        slot = slot.add(const Duration(minutes: 15));
      }
      // Prefer today; only fall through to tomorrow if today has no slots.
      if (offset == 0 && slots.isNotEmpty) break;
    }
    return slots.toList()..sort();
  }

  DateTime? _effectivePickupAt() {
    // Saved voice/picker selection wins, even if not a 15-minute slot
    // or tomorrow while today still has slots.
    if (_pickupAt != null &&
        _pickupAt!.isAfter(DateTime.now()) &&
        _withinPickupHours(_pickupAt!)) {
      return _pickupAt;
    }
    final slots = _pickupSlots();
    if (slots.isEmpty) return null;
    return slots.first;
  }

  String _fmtTime(DateTime t) => TimeOfDay.fromDateTime(t).format(context);
  String _fmtShort(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _selectPickupTime() async {
    final slots = _pickupSlots();
    final current = _effectivePickupAt();
    final picked = await showDialog<DateTime>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFFFFFBF2),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Color(0xFFE3D5B8))),
          title: const Text('Select pickup time',
              style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
          content: SizedBox(
            width: 340,
            child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Select a time within opening hours. '
                  'Only available pickup times are shown.',
                  style: TextStyle(height: 1.4, color: Color(0xFF33413A))),
              const SizedBox(height: 12),
              if (slots.isEmpty)
                const Text('No available pickup times. Please check opening hours.',
                    style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFB3261E)))
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: SingleChildScrollView(
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final slot in slots)
                        ChoiceChip(
                          label: Text(slot.day == DateTime.now().day
                              ? _fmtTime(slot)
                              : 'Tomorrow ${_fmtTime(slot)}'),
                          selected: current == slot,
                          selectedColor: const Color(0xFF173D2A),
                          backgroundColor: Colors.white,
                          checkmarkColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: Color(0xFFE3D5B8))),
                          labelStyle: TextStyle(
                              color: current == slot ? Colors.white : const Color(0xFF173D2A),
                              fontWeight: FontWeight.w700),
                          onSelected: (_) => Navigator.pop(dialogContext, slot),
                        ),
                    ]),
                  ),
                ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: TextButton.styleFrom(foregroundColor: const Color(0xFF6B7A70)),
                child: const Text('Cancel')),
          ],
        ));
    if (picked != null && mounted) {
      setState(() => _pickupAt = picked);
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('pickup_time_iso', picked.toIso8601String());
      } catch (_) {}
    }
  }

  Widget _buildPickupHeader() {
    final pickupAt = _effectivePickupAt();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: PremiumTokens.cardDecoration(),
      child: Row(children: [
        Container(
          width: 44, height: 44,
          decoration: const BoxDecoration(
              color: Color(0xFF173D2A), shape: BoxShape.circle),
          child: const Icon(Icons.storefront, color: Colors.white, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Pickup \u00b7 15-20 mins',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
          Text(_storeClosed
                  ? 'Prepared fresh once kitchen opens'
                  : 'Prepared fresh for your pickup',
              style: const TextStyle(fontSize: 13, color: Color(0xFF5F6F66))),
        ])),
        OutlinedButton(
          onPressed: _selectPickupTime,
          style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF173D2A),
              side: const BorderSide(color: Color(0xFFE3D5B8)),
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              textStyle: const TextStyle(fontWeight: FontWeight.w800)),
          child: Text(pickupAt == null ? 'Select time' : _fmtTime(pickupAt)),
        ),
      ]),
    );
  }

  Widget _buildBottomBar() {
    return Consumer<CartProvider>(builder: (context, cart, _) {
      final pickupAt = _effectivePickupAt();
      final canGo = _canProceedToCheckout();
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE3D5B8)))),
        child: SafeArea(top: false, child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, children: [
            Text(pickupAt == null ? 'Pickup' : 'Pickup at ${_fmtShort(pickupAt)}',
                style: const TextStyle(fontSize: 13, color: Color(0xFF5F6F66))),
            Text('A\$${cart.totalAmount.toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
          ]),
          const SizedBox(width: 16),
          Expanded(child: ElevatedButton.icon(
            onPressed: canGo ? _proceedToCheckout : null,
            icon: const Icon(Icons.schedule, size: 20),
            label: Text(cart.items.isEmpty
                ? 'Add items to checkout'
                : pickupAt == null
                    ? 'Store closed'
                    : 'Schedule for ${_fmtShort(pickupAt)}'),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF173D2A),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          )),
        ])),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      bottomNavigationBar: _buildBottomBar(),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(DesignTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StoreCountdownBanner(),
            _buildPickupHeader(),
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
            if (_showRewardsSection) ...[
              _buildRewardsSection(),
              const SizedBox(height: 12),
            ],
            if (_showOrderSummary) _buildCartSummary(),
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
                    color: selected ? Colors.white : const Color(0xFF2F4238))),
                Text(sub, style: TextStyle(fontSize: 11,
                    color: selected ? Colors.white70 : const Color(0xFF7A8A80))),
              ]),
          ]))));
    }
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0xFFFFFFFF),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: const Color(0xFFE3D5B8))),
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
          border: Border.all(color: const Color(0xFFE3D5B8))),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.location_on,
                  color: PremiumTokens.darkGreen,
                  size: 20,
                ),
                const SizedBox(width: DesignTokens.space8),
                const Text(
                  'Delivery Address',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PremiumTokens.ink,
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
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF2F4238))),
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
                color: PremiumTokens.darkGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(DesignTokens.radiusSmall),
              ),
              child: const Icon(
                Icons.schedule,
                color: PremiumTokens.darkGreen,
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
                    color: PremiumTokens.muted,
                  ),
                ),
                const SizedBox(height: DesignTokens.space4),
                Text(
                  _selectedDeliveryType == 'delivery' ? '30-45 minutes' : '15-20 minutes',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: PremiumTokens.ink,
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
        decoration: PremiumTokens.cardDecoration(),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.restaurant, size: 20, color: Color(0xFF173D2A)), const SizedBox(width: 8),
            Expanded(child: Text('Order Items${cart.itemCount > 0 ? ' (${cart.itemCount})' : ''}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF173D2A)))),
            ElevatedButton(onPressed: () {
                if (widget.onBrowseMenu != null) { widget.onBrowseMenu!(); }
                else { Navigator.pushNamed(context, '/homeScreen'); }
              }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF173D2A), foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)), textStyle: const TextStyle(fontWeight: FontWeight.w800)),
                  child: const Text('Browse Menu')),
          ]),
          const Text('Browse the menu and add items. They will show here.',
              style: TextStyle(fontSize: 12, color: Color(0xFF5F6F66))),
          if (items.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 8),
              child: Text('No items selected yet.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)))
          else ...[
            const SizedBox(height: 6),
            ...items.map((i) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(8),
                  child: DishImage(imageUrl: i.imageUrl, dishName: i.name, width: 36, height: 36)),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${i.quantity} × ${i.name}', style: const TextStyle(fontSize: 14, color: Color(0xFF211B18))),
                  Text('Food · A\$${i.price.toStringAsFixed(2)} each',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF5F6F66))),
                ])),
                Text('A\$${(i.price * i.quantity).toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF22312A))),
                const SizedBox(width: 10),
                Container(
                  decoration: BoxDecoration(
                      color: const Color(0xFFF7F3EF),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0xFFE3D5B8))),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton(icon: const Icon(Icons.remove, size: 18), visualDensity: VisualDensity.compact,
                        onPressed: () => cart.decreaseQuantity(i.id)),
                    Text('${i.quantity}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    IconButton(icon: const Icon(Icons.add, size: 18), visualDensity: VisualDensity.compact,
                        onPressed: () => cart.updateQuantity(i.id, i.quantity + 1)),
                  ]),
                ),
              ]),
            )),
            const Divider(),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Items subtotal', style: TextStyle(fontWeight: FontWeight.w800)),
              Text('A\$${cart.totalAmount.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
            ]),
          ],
        ]));
    });
  }


  Widget _buildRewardsSection() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: PremiumTokens.cardDecoration(),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.card_giftcard, size: 20, color: Color(0xFF173D2A)),
          SizedBox(width: 8),
          Text('Rewards, Gift Card & Promo',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
        ]),
        const SizedBox(height: 6),
        if (uid == null)
          const Text('Sign in to see rewards, gift card and promo codes.',
              style: TextStyle(fontSize: 13, color: Color(0xFF5F6F66)))
        else ...[
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('user_loyalty_data').doc(uid).snapshots(),
            builder: (context, snap) {
              final points = (snap.data?.data()?['availablePoints'] as num?)?.toInt() ?? 0;
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: const Color(0xFFF7F3EF),
                    borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Text('Rewards: $points points',
                        style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF22312A))),
                    Text('${points > 200 ? 200 : points} / 200',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF22312A))),
                  ]),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: (points / 200).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: const Color(0xFFE7DFD2),
                      valueColor: const AlwaysStoppedAnimation(Color(0xFF173D2A)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(points >= 200
                          ? 'A\$10 member money ready at checkout.'
                          : '${200 - points} more for A\$10 member money.',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF5F6F66))),
                ]),
              );
            }),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('gift_cards').where('ownerId', isEqualTo: uid).snapshots(),
            builder: (context, snap) {
              var balance = 0.0;
              for (final d in snap.data?.docs ?? const []) {
                balance += (d.data()['balance'] as num?)?.toDouble() ?? 0;
              }
              return Padding(padding: const EdgeInsets.only(top: 10),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Gift card balance', style: TextStyle(fontSize: 13, color: Color(0xFF33413A))),
                  Text('A\$${balance.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF22312A))),
                ]));
            }),
          const Padding(padding: EdgeInsets.only(top: 8, bottom: 6),
            child: Text('Available promo codes', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800))),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('promo_codes').where('isActive', isEqualTo: true).snapshots(),
            builder: (context, snap) {
              final docs = snap.data?.docs ?? const [];
              if (docs.isEmpty) return const Text('No promo codes available.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF5F6F66)));
              return Wrap(spacing: 8, runSpacing: 8, children: docs.map((d) {
                final data = d.data();
                final code = data['code']?.toString() ?? '';
                final title = data['title']?.toString() ?? '';
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                      color: const Color(0xFFF3EAD3),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE3D5B8))),
                  child: Row(children: [
                    const Icon(Icons.local_offer_outlined, size: 18, color: Color(0xFF173D2A)),
                    const SizedBox(width: 8),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title.isEmpty ? code : '$code \u2014 ${title.toUpperCase()}',
                          style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
                      Text([
                        if (data['type'] == 'percentage')
                          '${(data['value'] as num?)?.toInt() ?? 0}% off'
                        else if (data['type'] == 'free_delivery')
                          'Free delivery'
                        else
                          'A\$${((data['value'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} off',
                        if (((data['minOrderAmount'] as num?)?.toDouble() ?? 0) > 0)
                          'Minimum order A\$${((data['minOrderAmount'] as num).toDouble()).toStringAsFixed(2)}',
                        '${((data['usageLimit'] as num?)?.toInt() ?? 1)}x per customer',
                      ].join(' · '),
                          style: const TextStyle(fontSize: 12, color: Color(0xFF5F6F66), fontWeight: FontWeight.w600)),
                    ])),
                    TextButton(
                      onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Apply $code at checkout'))),
                      style: TextButton.styleFrom(foregroundColor: const Color(0xFF173D2A),
                          textStyle: const TextStyle(fontWeight: FontWeight.w900)),
                      child: const Text('Apply'),
                    ),
                  ]),
                );
              }).toList());
            }),
          const Padding(padding: EdgeInsets.only(top: 6),
            child: Text('Apply rewards, gift card and promo at checkout.',
                style: TextStyle(fontSize: 12, color: Color(0xFF5F6F66)))),
        ],
      ]));
  }

  Widget _buildCartSummary() {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {

        return Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: PremiumTokens.cardDecoration(),
          child: Padding(
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(children: [
                  Icon(Icons.receipt_long_outlined, size: 20, color: Color(0xFF173D2A)),
                  SizedBox(width: 8),
                  Text('Order Summary',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
                ]),
                const SizedBox(height: DesignTokens.space12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Items subtotal',
                      style: const TextStyle(
                        fontSize: 14,
                        color: PremiumTokens.muted,
                      ),
                    ),
                    Text(
                      'A\$${cart.totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontSize: 14,
                        color: PremiumTokens.ink,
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
                          color: PremiumTokens.muted,
                        ),
                      ),
                      Text(
                        'A\$40.00',
                        style: TextStyle(
                          fontSize: 14,
                          color: PremiumTokens.ink,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: DesignTokens.space4),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Pickup fee', style: TextStyle(fontSize: 14, color: PremiumTokens.muted)),
                    Text('Free', style: TextStyle(fontSize: 14, color: PremiumTokens.ink)),
                  ],
                ),
                const SizedBox(height: DesignTokens.space8),
                const Divider(),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Estimated Total',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: PremiumTokens.ink),
                    ),
                    Text(
                      'A\$${cart.totalAmount.toStringAsFixed(2)}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFFB45309)),
                    ),
                  ],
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
    // A future pickup slot inside opening hours can be scheduled even
    // while the kitchen is currently closed.
    if (_effectivePickupAt() == null) return false;
    if (_selectedDeliveryType == 'delivery' && _deliveryAddress.trim().isEmpty) return false;
    return true;
  }

  void _proceedToCheckout() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => EnhancedCartScreen(
          scheduledFor: _effectivePickupAt(),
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
        ? PremiumTokens.darkGreen
        : PremiumTokens.ink;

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
              ? PremiumTokens.darkGreen.withValues(alpha: 0.1)
              : Colors.white,
          borderRadius: BorderRadius.circular(DesignTokens.radiusXLarge),
          border: Border.all(
            color: isSelected
                ? PremiumTokens.darkGreen
                : PremiumTokens.goldCreamBorder,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected
                  ? PremiumTokens.darkGreen
                  : PremiumTokens.muted,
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
                      color: PremiumTokens.muted,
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
          color: isSelected ? const Color(0xFF173D2A) : const Color(0xFFF3EAD3),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected ? const Color(0xFF173D2A) : const Color(0xFFE3D5B8),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected ? Colors.white : const Color(0xFF2F4238),
          ),
        ),
      ),
    );
  }
}