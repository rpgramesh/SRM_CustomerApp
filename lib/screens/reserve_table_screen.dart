import 'dart:async';
import '../widgets/dish_image.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:restaurant_app/providers/auth_provider.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/services/notification_service.dart';
import 'elements_payment_screen.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:restaurant_app/services/loyalty_service.dart';
import 'package:restaurant_app/services/branch_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ReserveTableScreen extends StatefulWidget {
  final VoidCallback? onBrowseMenu;
  final int? initialTable;
  const ReserveTableScreen({super.key, this.onBrowseMenu, this.initialTable});
  @override
  State<ReserveTableScreen> createState() => _ReserveTableScreenState();
}

class _ReserveTableScreenState extends State<ReserveTableScreen>
    with AutomaticKeepAliveClientMixin {
  // Keep date, time, party size, duration and selected table when the
  // customer goes to Browse Menu and comes back to Reserve.
  @override
  bool get wantKeepAlive => true;
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _specialRequestsController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  int _partySize = 2;
  final Set<int> _selectedTables = <int>{};
  final Map<int, int> _selectedCapacities = <int, int>{};
  int? get _selectedTable => _selectedTables.isEmpty ? null : (_selectedTables.toList()..sort()).first;
  int get _selectedTableCapacity => _selectedCapacities.values.fold(0, (a, b) => a + b);
  List<int> get _selectedTablesList => _selectedTables.toList()..sort();
  String get _tablesLabel => _selectedTablesList.map((t) => 'Table $t').join(' + ');
  int _durationMinutes = 90;
  String _paymentMethod = 'counter';
  final _promoController = TextEditingController();
  String _appliedPromoCode = ''; String _promoType = ''; double _promoValue = 0; String _promoMessage = '';
  int _rewardPoints = 0; bool _useMemberMoney = false;
  // Rewards/gift/promo live in cart checkout; hidden here for now.
  static const bool _showRewardsSection = false;
  static const bool _showOrderSummary = false;
  double _giftBalance = 0; bool _useGiftCard = false;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _giftDocs = [];
  double _promoDiscount(double subtotal) {
    if (_appliedPromoCode.isEmpty) return 0;
    final d = _promoType == 'percentage' ? subtotal * _promoValue / 100 : _promoType == 'free_delivery' ? 0.0 : _promoValue;
    return d < 0 ? 0 : (d > subtotal ? subtotal : d);
  }
  double get _memberDiscount => _useMemberMoney && _rewardPoints >= LoyaltyService.pointsPerReward ? LoyaltyService.rewardValue : 0;
  double _giftDiscount(double subtotal) {
    if (!_useGiftCard) return 0;
    final before = subtotal - _promoDiscount(subtotal) - _memberDiscount;
    if (before <= 0) return 0;
    return _giftBalance < before ? _giftBalance : before;
  }
  double _payable(double subtotal) {
    final v = subtotal - _promoDiscount(subtotal) - _memberDiscount - _giftDiscount(subtotal);
    return v < 0 ? 0 : v;
  }
  static const _tables = <int, int>{1:2, 2:2, 3:2, 4:2, 5:4, 6:4, 7:4, 8:4, 9:6, 10:8};
  bool _signingIn = false;
  StreamSubscription<User?>? _authSub;
  late final _promoStream = FirebaseFirestore.instance.collection('promo_codes')
      .where('isActive', isEqualTo: true).snapshots();
  late final _tablesStream = FirebaseFirestore.instance.collection('restaurantTables')
      .orderBy('number').snapshots();
  final _reservationStreams = <String, Stream<QuerySnapshot<Map<String, dynamic>>>>{};
  Stream<QuerySnapshot<Map<String, dynamic>>> _reservationsFor(String date) =>
      _reservationStreams.putIfAbsent(date, () => FirebaseFirestore.instance
          .collection('reservations').where('date', isEqualTo: date).snapshots());

  static const _persistPrefix = 'reserve_selection_';

  Future<void> _saveSelection() async {
    final prefs = await SharedPreferences.getInstance();
    if (_selectedTables.isEmpty) {
      await _clearSavedSelection();
      return;
    }
    await prefs.setInt('${_persistPrefix}table', _selectedTable!);
    await prefs.setInt('${_persistPrefix}capacity', _selectedTableCapacity);
    await prefs.setStringList('${_persistPrefix}tables',
        _selectedTablesList.map((e) => '$e').toList());
    await prefs.setStringList('${_persistPrefix}capacities',
        _selectedTablesList.map((e) => '${_selectedCapacities[e] ?? 0}').toList());
    await prefs.setString('${_persistPrefix}date',
        DateFormat('yyyy-MM-dd').format(_selectedDate));
    await prefs.setInt('${_persistPrefix}hour', _selectedTime.hour);
    await prefs.setInt('${_persistPrefix}minute', _selectedTime.minute);
    await prefs.setInt('${_persistPrefix}party', _partySize);
    await prefs.setInt('${_persistPrefix}duration', _durationMinutes);
    await prefs.setString('${_persistPrefix}payment', _paymentMethod);
  }

  Future<void> _clearSavedSelection() async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in ['table','capacity','tables','capacities','date','hour','minute','party','duration','payment','lockId','lockIds']) {
      await prefs.remove('$_persistPrefix$k');
    }
  }

  Future<void> _restoreSelection() async {
    final prefs = await SharedPreferences.getInstance();
    final savedTables = prefs.getStringList('${_persistPrefix}tables');
    final savedCaps = prefs.getStringList('${_persistPrefix}capacities');
    final table = prefs.getInt('${_persistPrefix}table');
    if ((savedTables == null || savedTables.isEmpty) && table == null) return;
    if (!mounted) return;
    final dateText = prefs.getString('${_persistPrefix}date');
    final date = dateText == null ? null : DateTime.tryParse(dateText);
    final hour = prefs.getInt('${_persistPrefix}hour') ?? _selectedTime.hour;
    final minute = prefs.getInt('${_persistPrefix}minute') ?? _selectedTime.minute;
    if (date != null) {
      final when = DateTime(date.year, date.month, date.day, hour, minute);
      if (when.isBefore(DateTime.now())) {
        await _clearSavedSelection();
        return;
      }
    }
    if (!mounted) return;
    setState(() {
      _selectedTables.clear();
      _selectedCapacities.clear();
      if (savedTables != null && savedTables.isNotEmpty) {
        for (var i = 0; i < savedTables.length; i++) {
          final t = int.tryParse(savedTables[i]);
          if (t == null) continue;
          _selectedTables.add(t);
          _selectedCapacities[t] = (savedCaps != null && i < savedCaps.length)
              ? int.tryParse(savedCaps[i]) ?? 0 : 0;
        }
      } else if (table != null) {
        _selectedTables.add(table);
        _selectedCapacities[table] = prefs.getInt('${_persistPrefix}capacity') ?? 0;
      }
      if (date != null) _selectedDate = date;
      _selectedTime = TimeOfDay(hour: hour, minute: minute);
      _partySize = prefs.getInt('${_persistPrefix}party') ?? _partySize;
      _durationMinutes = prefs.getInt('${_persistPrefix}duration') ?? _durationMinutes;
      _paymentMethod = prefs.getString('${_persistPrefix}payment') ?? _paymentMethod;
    });
  }

  @override
  void initState() {
    WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) context.read<CartProvider>().setMode('reserve'); });
    super.initState();
    if (widget.initialTable != null) _selectedTables.add(widget.initialTable!);
    WidgetsBinding.instance.addPostFrameCallback((_) => _prefillContact());
    _restoreSelection();
    _authSub = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (u != null && mounted) _prefillContact().then((_) { if (mounted) setState(() {}); });
    });
  }

  @override
  void didUpdateWidget(ReserveTableScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTable != null && widget.initialTable != oldWidget.initialTable) {
      setState(() {
        _selectedTables.add(widget.initialTable!);
        _selectedDate = DateTime.now();
        _selectedTime = TimeOfDay.now();
      });
    }
  }

  Future<void> _prefillContact() async {
    final user = FirebaseAuth.instance.currentUser ?? context.read<AuthProvider>().user;
    if (user == null) return;
    if (_emailController.text.isEmpty) _emailController.text = user.email ?? '';
    if (_nameController.text.isEmpty) _nameController.text = user.displayName ?? '';
    if (_phoneController.text.isEmpty) _phoneController.text = user.phoneNumber ?? '';
    try {
      final data = await LoyaltyService().getUserLoyaltyData(user.uid);
      final gifts = await FirebaseFirestore.instance.collection('gift_cards')
          .where('ownerId', isEqualTo: user.uid).get();
      if (mounted) setState(() {
        _rewardPoints = data.availablePoints;
        _giftDocs = gifts.docs;
        _giftBalance = gifts.docs.fold<double>(0, (sum, d) => sum + ((d.data()['balance'] as num?)?.toDouble() ?? 0));
      });
    } catch (_) {}
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final data = doc.data() ?? const <String, dynamic>{};
      String pick(List<String> keys) {
        for (final k in keys) {
          final v = data[k];
          if (v is String && v.trim().isNotEmpty) return v.trim();
        }
        return '';
      }
      final name = pick(['fullName', 'name', 'displayName']);
      final phone = pick(['phoneNumber', 'phone']);
      final email = pick(['email']);
      if (!mounted) return;
      if (name.isNotEmpty) _nameController.text = name;
      if (phone.isNotEmpty) _phoneController.text = phone;
      if (email.isNotEmpty) _emailController.text = email;
      setState(() {});
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _socialSignIn(bool facebook) async {
    setState(() => _signingIn = true);
    try {
      final auth = context.read<AuthProvider>();
      final ok = facebook ? await auth.signInWithFacebook() : await auth.signInWithGoogle();
      if (mounted && (ok || FirebaseAuth.instance.currentUser != null)) {
        await _prefillContact();
        if (mounted) setState(() {});
      }
    } catch (e) {
      if (FirebaseAuth.instance.currentUser != null) {
        await _prefillContact();
        if (mounted) setState(() {});
        return;
      }
      debugPrint('Reserve social sign-in failed: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(facebook
              ? 'Facebook sign-in is not set up yet. Please use Google.'
              : 'Google sign-in failed: $e'),
        ));
      }
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _nameController.dispose(); _phoneController.dispose();
    _emailController.dispose(); _specialRequestsController.dispose();
    super.dispose();
  }


  Future<void> _scanTableQr() async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(
      builder: (_) => const _TableQrScannerScreen()));
    if (code == null || !mounted) return;
    final match = RegExp(r'(?:DELHINIGHTS_TABLE:|table=)(\d+)').firstMatch(code);
    final table = match == null ? null : int.tryParse(match.group(1)!);
    if (table == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('This is not a Delhi Nights table QR code.')));
      return;
    }
    int capacity = 0;
    try {
      final doc = await FirebaseFirestore.instance.collection('restaurantTables').doc('table$table').get();
      capacity = (doc.data()?['capacity'] as num?)?.toInt() ?? 0;
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _selectedTables.add(table);
      if (capacity > 0) _selectedCapacities[table] = capacity;
    });
    _saveSelection();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Table $table added. Selected: $_tablesLabel (capacity $_selectedTableCapacity for $_partySize guests).')));
  }

  bool _withinOpeningHours(Map<String, dynamic> store, DateTime start, DateTime end) {
    if (store['holidayClosed'] == true) return false;
    final hours = store['hours'];
    if (hours is! Map) return false;
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    for (final offset in [0, -1]) {
      final day = DateTime(start.year, start.month, start.day).add(Duration(days: offset));
      final text = hours[days[day.weekday - 1]]?.toString() ?? '';
      if (text.toLowerCase().contains('closed')) continue;
      final m = RegExp(r'(\d{1,2}):(\d{2})').allMatches(text).toList();
      if (m.length < 2) continue;
      final open = DateTime(day.year, day.month, day.day, int.parse(m[0].group(1)!), int.parse(m[0].group(2)!));
      var close = DateTime(day.year, day.month, day.day, int.parse(m[1].group(1)!), int.parse(m[1].group(2)!));
      if (!close.isAfter(open)) close = close.add(const Duration(days: 1));
      if (!start.isBefore(open) && !end.isAfter(close)) return true;
    }
    return false;
  }

  ThemeData _pickerTheme(BuildContext context) {
    final base = Theme.of(context);
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: const Color(0xFF173D2A),
        onPrimary: Colors.white,
        secondary: const Color(0xFFC9A227),
        surface: const Color(0xFFFFFBF2),
        onSurface: const Color(0xFF173D2A),
      ),
    );
  }

  String _openingHoursHelp(Map<String, dynamic> store) {
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    final dayName = days[_selectedDate.weekday - 1];
    if (store['holidayClosed'] == true) {
      return 'Restaurant is closed for holiday. Please choose another date.';
    }
    final hours = store['hours'];
    if (hours is Map) {
      final text = hours[dayName]?.toString() ?? '';
      if (text.toLowerCase().contains('closed')) {
        return 'Closed on $dayName. Please choose another date.';
      }
      final m = RegExp(r'(\d{1,2}):(\d{2})').allMatches(text).toList();
      if (m.length >= 2) {
        String fmt(RegExpMatch x) => TimeOfDay(
            hour: int.parse(x.group(1)!),
            minute: int.parse(x.group(2)!)).format(context);
        final open = DateTime(_selectedDate.year, _selectedDate.month,
            _selectedDate.day, int.parse(m[0].group(1)!), int.parse(m[0].group(2)!));
        var close = DateTime(_selectedDate.year, _selectedDate.month,
            _selectedDate.day, int.parse(m[1].group(1)!), int.parse(m[1].group(2)!));
        if (!close.isAfter(open)) close = close.add(const Duration(days: 1));
        final lastStart = close.subtract(Duration(minutes: _durationMinutes));
        return 'Select time within opening hours\n'
            '$dayName: ${fmt(m[0])} - ${fmt(m[1])}. '
            'Last booking start ${TimeOfDay.fromDateTime(lastStart).format(context)} '
            'for ${_durationMinutes ~/ 60}${_durationMinutes % 60 == 30 ? '.5' : ''} hour(s).';
      }
    }
    return 'Select time within opening hours. Booking must finish before closing time.';
  }

  // Only bookable start times for the selected date: inside opening hours,
  // booking finishes before closing, and in the future. Invalid times are
  // never shown in the picker, so the customer cannot select them.
  List<DateTime> _availableSlots(Map<String, dynamic> store) {
    if (store['holidayClosed'] == true) return const [];
    final hours = store['hours'];
    if (hours is! Map) return const [];
    const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
    final now = DateTime.now();
    final slots = <DateTime>{};
    for (final offset in [-1, 0]) {
      final day = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day)
          .add(Duration(days: offset));
      final text = hours[days[day.weekday - 1]]?.toString() ?? '';
      if (text.toLowerCase().contains('closed')) continue;
      final m = RegExp(r'(\d{1,2}):(\d{2})').allMatches(text).toList();
      if (m.length < 2) continue;
      final open = DateTime(day.year, day.month, day.day,
          int.parse(m[0].group(1)!), int.parse(m[0].group(2)!));
      var close = DateTime(day.year, day.month, day.day,
          int.parse(m[1].group(1)!), int.parse(m[1].group(2)!));
      if (!close.isAfter(open)) close = close.add(const Duration(days: 1));
      final lastStart = close.subtract(Duration(minutes: _durationMinutes));
      var slot = open;
      final rem = slot.minute % 15;
      if (rem != 0) slot = slot.add(Duration(minutes: 15 - rem));
      while (!slot.isAfter(lastStart)) {
        final sameDay = slot.year == _selectedDate.year &&
            slot.month == _selectedDate.month && slot.day == _selectedDate.day;
        if (sameDay && slot.isAfter(now)) slots.add(slot);
        slot = slot.add(const Duration(minutes: 15));
      }
    }
    return slots.toList()..sort();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
        context: context,
        initialDate: _selectedDate,
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 30)),
        helpText: 'Select date - booking only during opening hours',
        builder: (context, child) =>
            Theme(data: _pickerTheme(context), child: child!));
    if (picked != null) { setState(() { _selectedDate = picked; }); _saveSelection(); } // keep selected table
  }

  Future<void> _selectTime() async {
    Map<String, dynamic> store = const <String, dynamic>{};
    try {
      final storeSnap = await FirebaseFirestore.instance
          .collection('storeSettings').doc('main').get();
      store = storeSnap.data() ?? const <String, dynamic>{};
    } catch (_) {}
    if (!mounted) return;
    final slots = _availableSlots(store);
    final picked = await showDialog<TimeOfDay>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFFFFFBF2),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: const BorderSide(color: Color(0xFFE3D5B8))),
          title: const Text('Select time',
              style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
          content: SizedBox(
            width: 340,
            child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_openingHoursHelp(store),
                  style: const TextStyle(height: 1.4, color: Color(0xFF33413A))),
              const SizedBox(height: 12),
              if (slots.isEmpty)
                const Text('No available booking times for this date. Please choose another date.',
                    style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFFB3261E)))
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 320),
                  child: SingleChildScrollView(
                    child: Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final slot in slots)
                        ChoiceChip(
                          label: Text(TimeOfDay.fromDateTime(slot).format(dialogContext)),
                          selected: _selectedTime.hour == slot.hour &&
                              _selectedTime.minute == slot.minute,
                          selectedColor: const Color(0xFF173D2A),
                          backgroundColor: Colors.white,
                          checkmarkColor: Colors.white,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: const BorderSide(color: Color(0xFFE3D5B8))),
                          labelStyle: TextStyle(
                              color: _selectedTime.hour == slot.hour &&
                                      _selectedTime.minute == slot.minute
                                  ? Colors.white
                                  : const Color(0xFF173D2A),
                              fontWeight: FontWeight.w700),
                          onSelected: (_) => Navigator.pop(
                              dialogContext, TimeOfDay.fromDateTime(slot)),
                        ),
                    ]),
                  ),
                ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF6B7A70),
                    textStyle: const TextStyle(fontWeight: FontWeight.w700)),
                child: const Text('Cancel')),
          ],
        ));
    if (picked == null) return;
    final when = DateTime(_selectedDate.year, _selectedDate.month,
        _selectedDate.day, picked.hour, picked.minute);
    final endWhen = when.add(Duration(minutes: _durationMinutes));
    if (when.isBefore(DateTime.now())) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Please choose a future date and time.')));
      }
      return;
    }
    try {
      if (store.isNotEmpty && !_withinOpeningHours(store, when, endWhen)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(
                  'Table can be booked only during opening hours, and booking must finish before closing time. ${picked.format(context)} is not available.')));
        }
        return;
      }
    } catch (_) {
      // If store settings cannot be read here, submit still validates.
    }
    if (mounted) { setState(() { _selectedTime = picked; }); _saveSelection(); } // keep selected table
  }

  Future<void> _applyPromo() async {
    final code = _promoController.text.trim().toUpperCase();
    if (code.isEmpty) return;
    try {
      final query = await FirebaseFirestore.instance.collection('promo_codes')
          .where('code', isEqualTo: code).get();
      final active = query.docs.where((d) => d.data()['isActive'] == true).toList();
      if (active.isEmpty) { setState(() { _appliedPromoCode=''; _promoMessage='Invalid or inactive promo code'; }); return; }
      final data = active.first.data();
      final validUntil = data['validUntil'];
      if (validUntil is num && DateTime.fromMillisecondsSinceEpoch(validUntil.toInt()).isBefore(DateTime.now())) {
        setState(() { _appliedPromoCode=''; _promoMessage='Promo code expired'; }); return;
      }
      final usageLimit = (data['usageLimit'] as num?)?.toInt() ?? 1;
      final uid = context.read<AuthProvider>().user?.uid;
      if (uid != null && usageLimit > 0) {
        final orders = await FirebaseFirestore.instance.collection('orders').where('userId', isEqualTo: uid).get();
        final reservations = await FirebaseFirestore.instance.collection('reservations').where('userId', isEqualTo: uid).get();
        final used = orders.docs.where((d) => d.data()['promoCode'] == code && d.data()['paymentStatus'] == 'succeeded').length +
            reservations.docs.where((d) => d.data()['promoCode'] == code && d.data()['status'] != 'cancelled').length;
        if (used >= usageLimit) { setState(() { _appliedPromoCode=''; _promoMessage='You have already used $code ($used/$usageLimit)'; }); return; }
      }
      setState(() {
        _appliedPromoCode = code;
        _promoType = data['type']?.toString() ?? 'fixed_amount';
        _promoValue = (data['value'] as num?)?.toDouble() ?? 0;
        _promoMessage = 'Promo applied: $code';
      });
    } catch (e) { setState(() => _promoMessage = 'Could not check promo code: $e'); }
  }

  Future<void> _submitReservation() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedTables.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select at least one available table.')));
      return;
    }
    if (_selectedTableCapacity > 0 && _selectedTableCapacity < _partySize) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Selected tables capacity $_selectedTableCapacity is less than party size $_partySize. Please add another table.')));
      return;
    }
    final cart = context.read<CartProvider>();
    final user = context.read<AuthProvider>().user;
    final items = cart.items.values.map((i) => {
          'id': i.id, 'name': i.name, 'price': i.price, 'imageUrl': i.imageUrl,
          'quantity': i.quantity, 'total': i.price * i.quantity,
        }).toList();
    final when = DateTime(_selectedDate.year, _selectedDate.month,
        _selectedDate.day, _selectedTime.hour, _selectedTime.minute);
    final endWhen = when.add(Duration(minutes: _durationMinutes));
    if (when.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please choose a future date and time.')));
      return;
    }
    try {
      final storeSnap = await FirebaseFirestore.instance.collection('storeSettings').doc('main').get();
      final store = storeSnap.data() ?? const <String, dynamic>{};
      if (!_withinOpeningHours(store, when, endWhen)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Table can be booked only during opening hours, and booking must finish before closing time.')));
        }
        return;
      }
      final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFE3D5B8))),
        title: const Text('Confirm table booking', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
        content: Text('$_tablesLabel (total capacity $_selectedTableCapacity) for $_partySize guest(s)\n'
            '${DateFormat('EEE, MMM d, yyyy').format(_selectedDate)} at ${_selectedTime.format(context)}\n'
            'Duration: ${_durationMinutes ~/ 60}${_durationMinutes % 60 == 30 ? '.5' : ''} hour(s), ends ${TimeOfDay.fromDateTime(endWhen).format(context)}\n'
            'Pre-order items: ${items.length}\n'
            'Payable: A\$${_payable(cart.totalAmount).toStringAsFixed(2)}\n'
            'Payment: ${_paymentMethod == 'pay_now' ? 'Pay Now' : 'Pay at Counter'}',
            style: const TextStyle(height: 1.5, color: Color(0xFF33413A))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), style: TextButton.styleFrom(foregroundColor: const Color(0xFF6B7A70), textStyle: const TextStyle(fontWeight: FontWeight.w700)), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFC9A227)))), child: const Text('Confirm booking')),
        ],
      ));
      if (confirmed != true) return;
      final lockIds = _selectedTablesList.map((t) =>
          '${DateFormat('yyyy-MM-dd').format(_selectedDate)}_table${t}_${when.hour.toString().padLeft(2, '0')}${when.minute.toString().padLeft(2, '0')}').toList();
      final lockId = lockIds.first;
      await _saveSelection();
      final prefs = await SharedPreferences.getInstance();
      final savedLockIds = prefs.getStringList('${_persistPrefix}lockIds') ?? const <String>[];
      for (var i = 0; i < lockIds.length; i++) {
        final lockRef = FirebaseFirestore.instance.collection('tableLocks').doc(lockIds[i]);
        final existingLock = await lockRef.get();
        final lockOwner = existingLock.data()?['userId']?.toString();
        final ownLock = savedLockIds.contains(lockIds[i]) ||
            prefs.getString('${_persistPrefix}lockId') == lockIds[i] ||
            (user != null && lockOwner == user.uid);
        if (existingLock.exists && !ownLock) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text('Table ${_selectedTablesList[i]} was just booked. Please choose another table.')));
            setState(() { _selectedTables.remove(_selectedTablesList[i]); _selectedCapacities.remove(_selectedTablesList[i]); });
            await _saveSelection();
          }
          return;
        }
      }
      await prefs.setString('${_persistPrefix}lockId', lockId);
      await prefs.setStringList('${_persistPrefix}lockIds', lockIds);
      for (var i = 0; i < lockIds.length; i++) {
        await FirebaseFirestore.instance.collection('tableLocks').doc(lockIds[i]).set({
          'tableNumber': _selectedTablesList[i],
          'tableNumbers': _selectedTablesList,
          'date': DateFormat('yyyy-MM-dd').format(_selectedDate),
          'time': _selectedTime.format(context), 'userId': user?.uid,
          'createdAt': FieldValue.serverTimestamp()});
      }
      String paymentIntentId = '';
      if (_paymentMethod == 'pay_now') {
        if (_payable(cart.totalAmount) <= 0 && cart.totalAmount > 0) {
          paymentIntentId = 'discount_covered';
        } else if (cart.totalAmount <= 0) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Add pre-order items first, or choose Pay at Counter.')));
          return;
        }
        final result = await Navigator.push<Object?>(context, MaterialPageRoute(
          builder: (_) => ElementsPaymentScreen(
            fixedAmount: _payable(cart.totalAmount),
            fixedTitle: '$_tablesLabel Reservation',
          )));
        final ok = result == true || (result is Map && result['success'] == true);
        paymentIntentId = result is Map ? result['paymentIntentId']?.toString() ?? '' : '';
        if (!ok || paymentIntentId.isEmpty) {
          await _saveSelection();
          await _restoreSelection();
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Payment not completed. Your table selection is kept - please try payment again.')));
          return;
        }
      }
      await BranchService.load();
      final doc = await FirebaseFirestore.instance.collection('reservations').add({
        ...BranchService.orderFields,
        'tableNumber': _selectedTable,
        'tableNumbers': _selectedTablesList,
        'tableCapacities': _selectedTablesList.map((t) => _selectedCapacities[t] ?? 0).toList(),
        'totalCapacity': _selectedTableCapacity,
        'tableCapacity': _selectedTableCapacity, 'durationMinutes': _durationMinutes, 'tableLockId': lockId, 'tableLockIds': lockIds,
        'userId': user?.uid,
        'customerName': _nameController.text.trim(),
        'customerPhone': _phoneController.text.trim(),
        'customerEmail': _emailController.text.trim(),
        'partySize': _partySize,
        'reservationAt': Timestamp.fromDate(when),
        'date': DateFormat('yyyy-MM-dd').format(_selectedDate),
        'time': _selectedTime.format(context),
        'specialRequests': _specialRequestsController.text.trim(),
        'items': items,
        'itemsTotal': cart.totalAmount, 'promoCode': _appliedPromoCode, 'promoDiscount': _promoDiscount(cart.totalAmount), 'memberMoneyDiscount': _memberDiscount, 'giftCardDiscount': _giftDiscount(cart.totalAmount), 'payableTotal': _payable(cart.totalAmount), 'paymentMethod': _paymentMethod, 'paymentStatus': _paymentMethod == 'pay_now' ? 'paid' : 'unpaid', 'paymentIntentId': paymentIntentId,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      try {
        var giftRemaining = _giftDiscount(cart.totalAmount);
        for (final giftDoc in _giftDocs) {
          if (giftRemaining <= 0) break;
          final balance = (giftDoc.data()['balance'] as num?)?.toDouble() ?? 0;
          if (balance <= 0) continue;
          final deduct = balance < giftRemaining ? balance : giftRemaining;
          await giftDoc.reference.update({'balance': balance - deduct, 'lastOrderId': doc.id,
              'updatedAt': FieldValue.serverTimestamp()});
          giftRemaining -= deduct;
        }
        if (user != null && _memberDiscount > 0) {
          await LoyaltyService().redeemForOrder(userId: user.uid, orderId: doc.id);
        }
        if (user != null && _paymentMethod == 'pay_now') {
          await LoyaltyService().awardForOrder(userId: user.uid, orderId: doc.id, subtotal: cart.totalAmount);
        }
      } catch (e) { debugPrint('Reservation discounts update skipped: $e'); }
      await NotificationService().notifyAdmin(
        type: 'reservation',
        title: 'New table reservation',
        body: '${_nameController.text.trim()} - table for $_partySize, '
            '${DateFormat('EEE, MMM d').format(_selectedDate)} ${_selectedTime.format(context)}'
            '${items.isEmpty ? '' : ' - ${items.length} pre-order item(s) A\$${cart.totalAmount.toStringAsFixed(2)}'}',
        orderId: doc.id,
        dedupeKey: 'reservation_${doc.id}',
      );
      final receiptItems = List<Map<String, dynamic>>.from(items);
      final subtotal = cart.totalAmount;
      final promoDisc = _promoDiscount(subtotal);
      final receiptPromoCode = _appliedPromoCode;
      final memberDisc = _memberDiscount;
      final giftDisc = _giftDiscount(subtotal);
      final payable = _payable(subtotal);
      final endTime = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day,
              _selectedTime.hour, _selectedTime.minute)
          .add(Duration(minutes: _durationMinutes));
      final receiptTable = _tablesLabel;
      cart.clear();
      await _clearSavedSelection();
      // Successful booking done: clear selection so changing date/time
      // for a new booking does not restore/show the old table selection.
      if (mounted) setState(() { _selectedTables.clear(); _selectedCapacities.clear(); });
      _specialRequestsController.clear();
      setState(() { _useGiftCard = false; _useMemberMoney = false;
        _appliedPromoCode = ''; _promoController.clear(); _promoMessage = ''; });
      _prefillContact();
      if (!mounted) return;
      await showDialog(context: context, builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: const BorderSide(color: Color(0xFFE3D5B8))),
        title: const Text('🧾 Table Reservation Receipt', style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
        content: SingleChildScrollView(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min,
          children: [
            Text('Thank you ${_nameController.text.trim()}!',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('Reservation ID: ${doc.id.substring(0, 8)}'),
            Text('$receiptTable for $_partySize guest(s)'),
            Text('${DateFormat('EEE, MMM d, yyyy').format(_selectedDate)} at ${_selectedTime.format(context)}'),
            Text('Duration: $_durationMinutes min, ends ${TimeOfDay.fromDateTime(endTime).format(context)}'),
            if (_phoneController.text.isNotEmpty) Text('Phone: ${_phoneController.text.trim()}'),
            if (_emailController.text.isNotEmpty) Text('Email: ${_emailController.text.trim()}'),
            const Divider(color: Color(0xFFE3D5B8)),
            if (receiptItems.isEmpty) const Text('No pre-order items.')
            else ...[
              const Text('Pre-order items - kept ready on arrival',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              for (final i in receiptItems)
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Expanded(child: Text('${i['name']} x${i['quantity']}')),
                  Text('A\$${((i['total'] as num).toDouble()).toStringAsFixed(2)}'),
                ]),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Items subtotal'), Text('A\$${subtotal.toStringAsFixed(2)}')]),
              if (promoDisc > 0) Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Discount ($receiptPromoCode)'), Text('-A\$${promoDisc.toStringAsFixed(2)}')]),
              if (memberDisc > 0) Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Discount (Member money)'), Text('-A\$${memberDisc.toStringAsFixed(2)}')]),
              if (giftDisc > 0) Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Discount (Gift card)'), Text('-A\$${giftDisc.toStringAsFixed(2)}')]),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Payable total', style: TextStyle(fontWeight: FontWeight.w900)),
                Text('A\$${payable.toStringAsFixed(2)}',
                    style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
              ]),
            ],
            const Divider(color: Color(0xFFE3D5B8)),
            Text(_paymentMethod == 'pay_now'
                ? 'Payment: Paid online - PAID'
                : _paymentMethod == 'cash'
                    ? 'Payment: Pay by cash at restaurant - UNPAID'
                    : 'Payment: Pay at counter - UNPAID',
                style: const TextStyle(fontWeight: FontWeight.w800)),
            const Text('Status: Pending restaurant confirmation'),
          ])),
        actions: [FilledButton(onPressed: () => Navigator.of(context).pop(), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFC9A227)))), child: const Text('OK'))],
      ));
      if (mounted) setState(() { _selectedTables.clear(); _selectedCapacities.clear(); });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not save reservation: $e')));
    }
  }

  static const _emojiStyle = TextStyle(fontSize: 22, fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji']);

  Widget _guestStepButton(IconData icon, VoidCallback? onTap) {
    return Material(color: const Color(0xFFF7F3EF), borderRadius: BorderRadius.circular(10),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10),
        child: Container(width: 42, height: 42, alignment: Alignment.center,
          decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE3D5B8)), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 20, color: onTap == null ? Colors.grey : const Color(0xFF173D2A)))));
  }

  Widget _dateTimeBox(String emoji, String label, String value, VoidCallback onTap) {
    return Expanded(child: Material(color: Colors.white, elevation: 2, shadowColor: const Color(0x1F173D2A), borderRadius: BorderRadius.circular(18),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(18),
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE3D5B8)), borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Text(emoji, style: _emojiStyle),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label.toUpperCase(), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Color(0xFF9A7B1A))),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                child: Text(value, maxLines: 1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF173D2A)))),
            ])),
            const Icon(Icons.chevron_right, size: 20, color: Color(0xFFC9A227)),
          ])))));
  }

  InputDecoration _dec(String label, String emoji) {
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE3D5B8)));
    return InputDecoration(labelText: label, filled: true, fillColor: Colors.white,
      prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Text(emoji, style: const TextStyle(fontSize: 18, fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji']))),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      labelStyle: const TextStyle(color: Color(0xFF6B7A70)),
      border: border, enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: const BorderSide(color: Color(0xFF173D2A), width: 1.5)));
  }

  // Fixed bottom bar, same design as Pickup Schedule bar, so the
  // Reserve button is never hidden under the bottom navigation.
  Widget _buildReserveBottomBar() {
    return Consumer<CartProvider>(builder: (context, cart, _) {
      final hasItems = cart.itemCount > 0;
      return Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
        decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: Color(0xFFE3D5B8)))),
        child: SafeArea(top: false, child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, children: [
            Text(hasItems
                    ? '${DateFormat('EEE, MMM d').format(_selectedDate)} \u00b7 ${_selectedTime.format(context)}'
                    : 'Select at least one item',
                style: TextStyle(fontSize: 13,
                    color: hasItems ? const Color(0xFF5F6F66) : Colors.red,
                    fontWeight: hasItems ? FontWeight.normal : FontWeight.w700)),
            Text('A\$${_payable(cart.totalAmount).toStringAsFixed(2)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
          ]),
          const SizedBox(width: 16),
          Expanded(child: ElevatedButton.icon(
            onPressed: hasItems ? _submitReservation : null,
            icon: const Icon(Icons.event_available, size: 20),
            label: Text(_paymentMethod == 'pay_now' ? 'Pay & Reserve Table' : 'dfdfReserve Table'),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF173D2A),
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.grey.shade300,
                disabledForegroundColor: Colors.grey.shade600,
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
    super.build(context);
    final user = context.watch<AuthProvider>().user;
    return Scaffold(backgroundColor: const Color(0xFFF7F3EF), bottomNavigationBar: _buildReserveBottomBar(), body: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
      child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(height: 106, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(flex: 3, child: Material(color: Colors.white, elevation: 2, shadowColor: const Color(0x1F173D2A), borderRadius: BorderRadius.circular(14),
            child: InkWell(onTap: () async { await _selectDate(); if (mounted) await _selectTime(); }, borderRadius: BorderRadius.circular(14),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE3D5B8)), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Icon(Icons.calendar_month_outlined, size: 26, color: Color(0xFF9A5B13)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Text('DATE & TIME', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Color(0xFF9A5B13))),
                    const SizedBox(height: 4),
                    FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                      child: Text('${DateFormat('MMM d').format(_selectedDate)} \u00b7 ${_selectedTime.format(context)}', maxLines: 1,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1A1A1A)))),
                  ])),
                  const Icon(Icons.chevron_right, size: 26, color: Color(0xFF6B7A70)),
                ]))))),
          const SizedBox(width: 10),
          Expanded(flex: 2, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE3D5B8)), borderRadius: BorderRadius.circular(14),
              boxShadow: const [BoxShadow(color: Color(0x14173D2A), blurRadius: 12, offset: Offset(0, 4))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              const Text('GUESTS', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.8, color: Color(0xFF9A5B13))),
              const SizedBox(height: 8),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _guestStepButton(Icons.remove, _partySize > 1 ? () { setState(() { _partySize--; }); _saveSelection(); } : null),
                Text('$_partySize', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: Color(0xFF1A1A1A))),
                _guestStepButton(Icons.add, _partySize < 8 ? () { setState(() { _partySize++; }); _saveSelection(); } : null),
              ]),
            ]))),
        ])),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE3D5B8)), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x14173D2A), blurRadius: 12, offset: Offset(0, 4))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Text('🪑', style: _emojiStyle), const SizedBox(width: 8),
              const Expanded(child: Text('Select Table', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2, color: Color(0xFF173D2A)))),
              FilledButton.icon(onPressed: _scanTableQr, style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), icon: const Icon(Icons.qr_code_scanner, size: 18),
                  label: const Text('Scan QR'))]),
            const Text('Select one or more tables. Total capacity must cover your party size. Booked tables cannot be selected.',
                style: TextStyle(fontSize: 12, color: Color(0xFF6B7A70))),
            const SizedBox(height: 8),
            Row(children: [
              const Text('Duration: ', style: TextStyle(fontWeight: FontWeight.w800)),
              ...[60, 90, 120].map((m) => Padding(padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(m == 60 ? '1 hour' : m == 90 ? '1.5 hours' : '2 hours'),
                  selected: _durationMinutes == m, visualDensity: VisualDensity.compact,
                  backgroundColor: Colors.white, selectedColor: const Color(0xFF173D2A), checkmarkColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: _durationMinutes == m ? const Color(0xFF173D2A) : const Color(0xFFE3D5B8))),
                  labelStyle: TextStyle(color: _durationMinutes == m ? Colors.white : const Color(0xFF173D2A), fontWeight: FontWeight.w700),
                  onSelected: (_) { setState(() { _durationMinutes = m; }); _saveSelection(); }))),
            ]),
            Text('End time: ${TimeOfDay.fromDateTime(DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, _selectedTime.hour, _selectedTime.minute).add(Duration(minutes: _durationMinutes))).format(context)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF173D2A))),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _reservationsFor(DateFormat('yyyy-MM-dd').format(_selectedDate)),
              builder: (context, snap) {
                final when = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, _selectedTime.hour, _selectedTime.minute);
                final newEnd = when.add(Duration(minutes: _durationMinutes));
                final booked = <int>{};
                final bookedByMe = <int, String>{};
                for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
                  final data = d.data();
                  final status = (data['status'] ?? 'pending').toString().toLowerCase();
                  if (status == 'cancelled' || status == 'completed' || status == 'released') continue;
                  // Branch: old docs without branchId are Cobblebank.
                  final docBranch = (data['branchId'] ?? 'cobblebank').toString();
                  if (docBranch != BranchService.current.id) continue;
                  final tableNums = <int>[];
                  final rawTables = data['tableNumbers'];
                  if (rawTables is List) {
                    for (final v in rawTables) {
                      if (v is num) tableNums.add(v.toInt());
                    }
                  }
                  if (tableNums.isEmpty) {
                    final single = (data['tableNumber'] as num?)?.toInt();
                    if (single != null) tableNums.add(single);
                  }
                  if (tableNums.isEmpty) continue;
                  // Start time: reservationAt, fallback to date + time text.
                  DateTime? start;
                  final ts = data['reservationAt'];
                  if (ts is Timestamp) start = ts.toDate();
                  if (start == null) {
                    final dateText = data['date']?.toString();
                    final timeText = data['time']?.toString() ?? '';
                    final base = dateText == null ? null : DateTime.tryParse(dateText);
                    final tm = RegExp(r'(\d{1,2}):(\d{2})\s*(AM|PM)?', caseSensitive: false).firstMatch(timeText);
                    if (base != null && tm != null) {
                      var h = int.parse(tm.group(1)!);
                      final ap = (tm.group(3) ?? '').toUpperCase();
                      if (ap == 'PM' && h < 12) h += 12;
                      if (ap == 'AM' && h == 12) h = 0;
                      start = DateTime(base.year, base.month, base.day, h, int.parse(tm.group(2)!));
                    }
                  }
                  if (start == null) continue;
                  // Only same selected date bookings can block/show.
                  if (start.year != _selectedDate.year || start.month != _selectedDate.month || start.day != _selectedDate.day) continue;
                  final dur = (data['durationMinutes'] as num?)?.toInt() ?? 90;
                  final end = start.add(Duration(minutes: dur));
                  // Only overlapping selected time blocks/shows old booking.
                  // Changing to a non-overlapping time frees the table.
                  if (when.isBefore(end) && start.isBefore(newEnd)) {
                    for (final table in tableNums) {
                      booked.add(table);
                      if (data['userId'] == FirebaseAuth.instance.currentUser?.uid) {
                        bookedByMe[table] = '${status.toUpperCase()} ${TimeOfDay.fromDateTime(start).format(context)}-${TimeOfDay.fromDateTime(end).format(context)}';
                      }
                    }
                  }
                }
                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _tablesStream,
                  builder: (context, tableSnap) {
                    final configured = <int, int>{};
                    for (final d in tableSnap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
                      final data = d.data();
                      if (data['active'] == false) continue;
                      final n = data['number']; final c = data['capacity'];
                      if (n is int && c is int) configured[n] = c;
                    }
                    if (configured.isEmpty) {
                      return const Text('No tables available. Restaurant has not configured tables yet.',
                          style: TextStyle(fontWeight: FontWeight.w700, color: Colors.red));
                    }
                    final tables = configured;
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (bookedByMe.isNotEmpty)
                        Container(width: double.infinity, margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(color: const Color(0xFFE8F5E9), border: Border.all(color: const Color(0xFFB9D8BE)),
                              borderRadius: BorderRadius.circular(12)),
                          child: Text(
                            bookedByMe.entries.map((e) =>
                              '✅ Your booking: Table ${e.key} - ${e.value} (overlaps selected time)').join('\n'),
                            style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF2E7D32)))),
                      Wrap(spacing: 8, runSpacing: 8, children: tables.entries.map((e) {
                  final isBooked = booked.contains(e.key);
                  final mine = bookedByMe.containsKey(e.key);
                  final disabled = isBooked;
                  final selected = _selectedTables.contains(e.key);
                  return ChoiceChip(
                    label: Text(mine ? 'Table ${e.key} - Booked by you (${bookedByMe[e.key]})' : isBooked ? 'Table ${e.key} - Booked' : 'Table ${e.key} (${e.value})'),
                    selected: selected,
                    onSelected: disabled ? null : (_) { setState(() {
                      if (_selectedTables.contains(e.key)) {
                        _selectedTables.remove(e.key);
                        _selectedCapacities.remove(e.key);
                      } else {
                        _selectedTables.add(e.key);
                        _selectedCapacities[e.key] = e.value;
                      }
                    }); _saveSelection(); },
                    backgroundColor: Colors.white, disabledColor: const Color(0xFFF1EDE4),
                    selectedColor: const Color(0xFF173D2A), checkmarkColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: selected ? const Color(0xFF173D2A) : mine ? const Color(0xFF2E7D32) : disabled ? const Color(0xFFD8D2C4) : const Color(0xFFE3D5B8))),
                    labelStyle: TextStyle(color: selected ? Colors.white : mine ? const Color(0xFF2E7D32) : disabled ? Colors.grey : const Color(0xFF173D2A),
                        fontWeight: FontWeight.w700, fontSize: 12),
                    visualDensity: VisualDensity.compact,
                  );
                    }).toList()),
                      if (_selectedTables.isNotEmpty) Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Selected: $_tablesLabel - total capacity $_selectedTableCapacity for $_partySize guest(s)${_selectedTableCapacity < _partySize ? ' - please add another table' : ''}',
                          style: TextStyle(fontWeight: FontWeight.w800,
                              color: _selectedTableCapacity < _partySize ? Colors.red : const Color(0xFF173D2A))),
                      ),
                    ]);
                  });
              }),
          ])),
        const SizedBox(height: 12),
        Consumer<CartProvider>(builder: (context, cart, _) {
          final items = cart.items.values.toList();
          return Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE3D5B8)), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x14173D2A), blurRadius: 12, offset: Offset(0, 4))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('🍽️', style: _emojiStyle), const SizedBox(width: 8),
                Expanded(child: Text('Pre-order Items${cart.itemCount > 0 ? ' (${cart.itemCount})' : ''}', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2, color: Color(0xFF173D2A)))),
                ElevatedButton(onPressed: () {
                    if (widget.onBrowseMenu != null) { widget.onBrowseMenu!(); }
                    else { Navigator.pushNamed(context, '/homeScreen'); }
                  }, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF173D2A), foregroundColor: Colors.white, elevation: 0, padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)), textStyle: const TextStyle(fontWeight: FontWeight.w800)), child: const Text('Browse Menu')),
              ]),
              const Text('Add items, we keep them ready when you arrive.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF6B7A70))),
              if (items.isEmpty)
                const Padding(padding: EdgeInsets.only(top: 8),
                  child: Text('No items selected yet.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)))
              else ...[
                const SizedBox(height: 6),
                ...items.map((i) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(8),
                    child: DishImage(imageUrl: i.imageUrl, dishName: i.name, width: 36, height: 36)),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${i.quantity} × ${i.name}', style: const TextStyle(fontSize: 14, color: Color(0xFF211B18))),
                    Text('Food · A\$${i.price.toStringAsFixed(2)} each', style: const TextStyle(fontSize: 12, color: Color(0xFF817772))),
                  ])),
                  Text('A\$${(i.price * i.quantity).toStringAsFixed(2)}', style: const TextStyle(color: Color(0xFF817772))),
                  IconButton(icon: const Icon(Icons.remove_circle_outline, size: 20), visualDensity: VisualDensity.compact,
                      onPressed: () => cart.decreaseQuantity(i.id)),
                  IconButton(icon: const Icon(Icons.add_circle_outline, size: 20), visualDensity: VisualDensity.compact,
                      onPressed: () => cart.updateQuantity(i.id, i.quantity + 1)),
                ]))),
              const Divider(color: Color(0xFFE3D5B8)),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text('Items subtotal', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('A\$${cart.totalAmount.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
                ]),
              ],
            ]));
        }),
        // Contact: hidden when logged in with complete details.
        if (user == null || _nameController.text.isEmpty || _phoneController.text.isEmpty || !_emailController.text.contains('@')) ...[
          const SizedBox(height: 12),
          const Text('Contact Information', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2, color: Color(0xFF173D2A))),
          const SizedBox(height: 8),
          if (user == null) ...[
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: _signingIn ? null : () => _socialSignIn(false),
                icon: const Text('G', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF4285F4))),
                label: const Text('Google Sign in'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton.icon(onPressed: _signingIn ? null : () => _socialSignIn(true),
                icon: const Text('f', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF1877F2))),
                label: const Text('Facebook Sign in'))),
            ]),
            const SizedBox(height: 8),
          ],
          if (_nameController.text.isEmpty) ...[
            TextFormField(controller: _nameController, decoration: _dec('Full Name', '👤'),
              validator: (v) => v == null || v.isEmpty ? 'Please enter your name' : null),
            const SizedBox(height: 8),
          ],
          if (_phoneController.text.isEmpty) ...[
            TextFormField(controller: _phoneController, decoration: _dec('Phone Number', '📞'),
              keyboardType: TextInputType.phone,
              validator: (v) => v == null || v.isEmpty ? 'Please enter your phone number' : null),
            const SizedBox(height: 8),
          ],
          if (!_emailController.text.contains('@')) ...[
            TextFormField(controller: _emailController, decoration: _dec('Email Address', '✉️'),
              keyboardType: TextInputType.emailAddress,
              validator: (v) => v == null || !v.contains('@') ? 'Please enter a valid email' : null),
            const SizedBox(height: 8),
          ],
        ],
        const SizedBox(height: 8),
        TextFormField(controller: _specialRequestsController, decoration: _dec('Special Requests (Optional)', '📝'), maxLines: 2),

        const SizedBox(height: 12),
        if (_showOrderSummary) ...[
        Consumer<CartProvider>(builder: (context, cart, _) {
          final subtotal = cart.totalAmount;
          return Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE3D5B8)), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x14173D2A), blurRadius: 12, offset: Offset(0, 4))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('🧾 Order Summary', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2, color: Color(0xFF173D2A))),
              const SizedBox(height: 6),
              if (_showRewardsSection) ...[
              if (_rewardPoints >= LoyaltyService.pointsPerReward)
                Material(color: Colors.transparent, child: SwitchListTile(contentPadding: EdgeInsets.zero,
                  title: const Text('Use \$10 member money'),
                  subtitle: Text('200 of your $_rewardPoints reward points'),
                  value: _useMemberMoney, onChanged: (v) => setState(() => _useMemberMoney = v)))
              else
                Text('Rewards: $_rewardPoints points. ${LoyaltyService.pointsToNextReward(_rewardPoints)} more for \$10 member money.',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              if (_giftBalance > 0)
                Material(color: Colors.transparent, child: SwitchListTile(contentPadding: EdgeInsets.zero,
                  title: Text('Use gift card balance A\$${_giftBalance.toStringAsFixed(2)}'),
                  value: _useGiftCard, onChanged: (v) => setState(() => _useGiftCard = v))),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _promoStream,
                builder: (context, snap) {
                  final docs = (snap.data?.docs ?? []).where((d) {
                    final until = d.data()['validUntil'];
                    return until is! num || DateTime.fromMillisecondsSinceEpoch(until.toInt()).isAfter(DateTime.now());
                  }).toList();
                  if (docs.isEmpty) return const SizedBox.shrink();
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Available promo codes', style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 8, runSpacing: 8, children: docs.map((doc) => ActionChip(
                      avatar: const Icon(Icons.local_offer, size: 16, color: Color(0xFF9A7B1A)), backgroundColor: const Color(0xFFFBF6E9), side: const BorderSide(color: Color(0xFFE3D5B8)),
                      label: Text('${doc.data()['code']} - ${doc.data()['title'] ?? ''} (${((doc.data()['usageLimit'] as num?)?.toInt() ?? 1)}x per customer)'),
                      onPressed: () { _promoController.text = doc.data()['code']?.toString() ?? ''; _applyPromo(); },
                    )).toList()),
                    const SizedBox(height: 8),
                  ]);
                }),
              Row(children: [
                Expanded(child: TextField(controller: _promoController, textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(labelText: 'Promo code', filled: true, fillColor: const Color(0xFFFBF8F1), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE3D5B8))), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE3D5B8))), focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFF173D2A), width: 1.5)), isDense: true,
                    suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() {
                      _promoController.clear(); _appliedPromoCode=''; _promoType=''; _promoValue=0; _promoMessage='';
                    }))))),
                const SizedBox(width: 8),
                ElevatedButton(onPressed: _applyPromo, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF173D2A), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: const Text('Apply')),
              ]),
              if (_promoMessage.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 6), child: Text(_promoMessage,
                    style: TextStyle(color: _appliedPromoCode.isEmpty ? Colors.red : Colors.green, fontWeight: FontWeight.w600))),
              ],
              const Divider(color: Color(0xFFE3D5B8)),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Items subtotal'), Text('A\$${subtotal.toStringAsFixed(2)}')]),
              if (_promoDiscount(subtotal) > 0)
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text('Discount ($_appliedPromoCode)'), Text('-A\$${_promoDiscount(subtotal).toStringAsFixed(2)}')]),
              if (_memberDiscount > 0)
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Discount (Member money)'), Text('-A\$${_memberDiscount.toStringAsFixed(2)}')]),
              if (_giftDiscount(subtotal) > 0)
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Discount (Gift card)'), Text('-A\$${_giftDiscount(subtotal).toStringAsFixed(2)}')]),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Payable total', style: TextStyle(fontWeight: FontWeight.w900)),
                Text('A\$${_payable(subtotal).toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
              ]),
            ]));
        }),
        ],
        const SizedBox(height: 12),
        Container(width: double.infinity, padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE3D5B8)), borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x14173D2A), blurRadius: 12, offset: Offset(0, 4))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('💳 Payment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, letterSpacing: 0.2, color: Color(0xFF173D2A))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(label: const Text('Pay Now'), selected: _paymentMethod == 'pay_now',
                  backgroundColor: Colors.white, selectedColor: const Color(0xFF173D2A), checkmarkColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: _paymentMethod == 'pay_now' ? const Color(0xFF173D2A) : const Color(0xFFE3D5B8))),
                  labelStyle: TextStyle(color: _paymentMethod == 'pay_now' ? Colors.white : const Color(0xFF173D2A), fontWeight: FontWeight.w700),
                  onSelected: (_) { setState(() => _paymentMethod = 'pay_now'); _saveSelection(); }),
              ChoiceChip(label: const Text('Pay at Counter'), selected: _paymentMethod == 'counter',
                  backgroundColor: Colors.white, selectedColor: const Color(0xFF173D2A), checkmarkColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: _paymentMethod == 'counter' ? const Color(0xFF173D2A) : const Color(0xFFE3D5B8))),
                  labelStyle: TextStyle(color: _paymentMethod == 'counter' ? Colors.white : const Color(0xFF173D2A), fontWeight: FontWeight.w700),
                  onSelected: (_) { setState(() => _paymentMethod = 'counter'); _saveSelection(); }),
            ]),
            Text(_paymentMethod == 'pay_now'
                ? 'Pay pre-order items online by card now.'
                : 'No payment now. Pay at the restaurant when you arrive.',
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7A70))),
          ])),
      ]))));
  }
}

// Scanner that finishes only once. MobileScanner can fire onDetect many
// times for the same code; popping repeatedly removed underlying screens
// and left a blank page. Manual entry is the fallback when the camera
// is unavailable (for example in a desktop browser).
class _TableQrScannerScreen extends StatefulWidget {
  const _TableQrScannerScreen();
  @override
  State<_TableQrScannerScreen> createState() => _TableQrScannerScreenState();
}

class _TableQrScannerScreenState extends State<_TableQrScannerScreen> {
  bool _done = false;

  void _finish(String code) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.pop(context, code);
  }

  Future<void> _enterManually() async {
    final controller = TextEditingController();
    final number = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFBF2),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE3D5B8))),
        title: const Text('Enter table number',
            style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Table number', hintText: '1'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, int.tryParse(controller.text.trim())),
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF173D2A), foregroundColor: Colors.white),
              child: const Text('Select table')),
        ],
      ),
    );
    if (number != null && number > 0) _finish('DELHINIGHTS_TABLE:$number');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: const Color(0xFF173D2A),
          foregroundColor: Colors.white,
          title: const Text('Scan Table QR Code')),
      body: Stack(children: [
        MobileScanner(onDetect: (capture) {
          for (final barcode in capture.barcodes) {
            final raw = barcode.rawValue;
            if (raw != null && raw.isNotEmpty) {
              _finish(raw);
              return;
            }
          }
        }),
        Positioned(
          left: 16, right: 16, bottom: 24,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xFFFFFBF2),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE3D5B8))),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Point the camera at the table QR code.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF173D2A))),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: _enterManually,
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF173D2A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999))),
                child: const Text('Enter table number manually'),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}