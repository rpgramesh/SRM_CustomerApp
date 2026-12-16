import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:restaurant_app/providers/auth_provider.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/services/notification_service.dart';
import 'elements_payment_screen.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class ReserveTableScreen extends StatefulWidget {
  final VoidCallback? onBrowseMenu;
  final int? initialTable;
  const ReserveTableScreen({super.key, this.onBrowseMenu, this.initialTable});
  @override
  State<ReserveTableScreen> createState() => _ReserveTableScreenState();
}

class _ReserveTableScreenState extends State<ReserveTableScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _specialRequestsController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  TimeOfDay _selectedTime = TimeOfDay.now();
  int _partySize = 2;
  int? _selectedTable;
  int _durationMinutes = 90;
  int _selectedTableCapacity = 0;
  String _paymentMethod = 'counter';
  static const _tables = <int, int>{1:2, 2:2, 3:2, 4:2, 5:4, 6:4, 7:4, 8:4, 9:6, 10:8};
  bool _signingIn = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialTable != null) _selectedTable = widget.initialTable;
    WidgetsBinding.instance.addPostFrameCallback((_) => _prefillContact());
  }

  @override
  void didUpdateWidget(ReserveTableScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTable != null && widget.initialTable != oldWidget.initialTable) {
      setState(() {
        _selectedTable = widget.initialTable;
        _selectedDate = DateTime.now();
        _selectedTime = TimeOfDay.now();
      });
    }
  }

  Future<void> _prefillContact() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    if (_emailController.text.isEmpty) _emailController.text = user.email ?? '';
    if (_nameController.text.isEmpty) _nameController.text = user.displayName ?? '';
    if (_phoneController.text.isEmpty) _phoneController.text = user.phoneNumber ?? '';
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
  }

  Future<void> _socialSignIn(bool facebook) async {
    setState(() => _signingIn = true);
    try {
      final auth = context.read<AuthProvider>();
      final ok = facebook ? await auth.signInWithFacebook() : await auth.signInWithGoogle();
      if (ok && mounted) await _prefillContact();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(facebook
              ? 'Facebook sign-in is not set up yet. Please use Google.'
              : 'Google sign-in could not be completed. Please try again.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _signingIn = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose(); _phoneController.dispose();
    _emailController.dispose(); _specialRequestsController.dispose();
    super.dispose();
  }


  Future<void> _scanTableQr() async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('Scan Table QR Code')),
        body: MobileScanner(onDetect: (capture) {
          for (final barcode in capture.barcodes) {
            final raw = barcode.rawValue;
            if (raw != null && raw.isNotEmpty) {
              Navigator.pop(context, raw);
              return;
            }
          }
        }),
      )));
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
      _selectedDate = DateTime.now();
      _selectedTime = TimeOfDay.now();
      _selectedTable = table;
      _selectedTableCapacity = capacity;
      if (capacity > 0 && _partySize > capacity) _partySize = capacity;
    });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Table $table selected. Choose duration, items and payment, then Reserve.')));
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(context: context, initialDate: _selectedDate,
        firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 30)));
    if (picked != null) setState(() { _selectedDate = picked; _selectedTable = null; });
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(context: context, initialTime: _selectedTime);
    if (picked != null) setState(() { _selectedTime = picked; _selectedTable = null; });
  }

  Future<void> _submitReservation() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedTable == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please select an available table.')));
      return;
    }
    final cart = context.read<CartProvider>();
    final user = context.read<AuthProvider>().user;
    final items = cart.items.values.map((i) => {
          'id': i.id, 'name': i.name, 'price': i.price,
          'quantity': i.quantity, 'total': i.price * i.quantity,
        }).toList();
    final when = DateTime(_selectedDate.year, _selectedDate.month,
        _selectedDate.day, _selectedTime.hour, _selectedTime.minute);
    try {
      final lockId = '${DateFormat('yyyy-MM-dd').format(_selectedDate)}_table${_selectedTable}_${when.hour.toString().padLeft(2, '0')}${when.minute.toString().padLeft(2, '0')}';
      final lockRef = FirebaseFirestore.instance.collection('tableLocks').doc(lockId);
      final existingLock = await lockRef.get();
      if (existingLock.exists) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('Table $_selectedTable was just booked. Please choose another table.')));
          setState(() => _selectedTable = null);
        }
        return;
      }
      await lockRef.set({'tableNumber': _selectedTable, 'date': DateFormat('yyyy-MM-dd').format(_selectedDate),
        'time': _selectedTime.format(context), 'createdAt': FieldValue.serverTimestamp()});
      String paymentIntentId = '';
      if (_paymentMethod == 'pay_now') {
        if (cart.totalAmount <= 0) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Add pre-order items first, or choose Pay by Cash / Pay at Counter.')));
          return;
        }
        final result = await Navigator.push<Object?>(context, MaterialPageRoute(
          builder: (_) => ElementsPaymentScreen(
            fixedAmount: cart.totalAmount,
            fixedTitle: 'Table $_selectedTable Reservation',
          )));
        final ok = result == true || (result is Map && result['success'] == true);
        paymentIntentId = result is Map ? result['paymentIntentId']?.toString() ?? '' : '';
        if (!ok || paymentIntentId.isEmpty) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Payment not completed. Table is held for this time - please try again or contact Delhi Nights.')));
          return;
        }
      }
      final doc = await FirebaseFirestore.instance.collection('reservations').add({
        'tableNumber': _selectedTable,
        'tableCapacity': _selectedTableCapacity, 'durationMinutes': _durationMinutes, 'tableLockId': lockId,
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
        'itemsTotal': cart.totalAmount, 'paymentMethod': _paymentMethod, 'paymentStatus': _paymentMethod == 'pay_now' ? 'paid' : 'unpaid', 'paymentIntentId': paymentIntentId,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await NotificationService().notifyAdmin(
        type: 'reservation',
        title: 'New table reservation',
        body: '${_nameController.text.trim()} - table for $_partySize, '
            '${DateFormat('EEE, MMM d').format(_selectedDate)} ${_selectedTime.format(context)}'
            '${items.isEmpty ? '' : ' - ${items.length} pre-order item(s) A\$${cart.totalAmount.toStringAsFixed(2)}'}',
        orderId: doc.id,
        dedupeKey: 'reservation_${doc.id}',
      );
      cart.clear();
      if (!mounted) return;
      showDialog(context: context, builder: (context) => AlertDialog(
        title: const Text('Table Reserved'),
        content: Text('Thank you ${_nameController.text.trim()}! Table $_selectedTable for $_partySize on '
            '${DateFormat('EEE, MMM d, yyyy').format(_selectedDate)} at ${_selectedTime.format(context)}.'
            '${items.isEmpty ? '' : '\n\nYour pre-order items will be kept ready when you arrive. Pay at the restaurant.'}'),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not save reservation: $e')));
    }
  }

  static const _emojiStyle = TextStyle(fontSize: 22, fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji']);

  Widget _dateTimeBox(String emoji, String label, String value, VoidCallback onTap) {
    return Expanded(child: Material(color: Colors.white, borderRadius: BorderRadius.circular(16),
      child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(16),
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE7C7BE), width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Text(emoji, style: _emojiStyle),
            const SizedBox(width: 8),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF735A52))),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                child: Text(value, maxLines: 1, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF2E211E)))),
            ])),
            const Icon(Icons.chevron_right, size: 20, color: Color(0xFF57433D)),
          ])))));
  }

  InputDecoration _dec(String label, String emoji) {
    final border = OutlineInputBorder(borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE7C7BE), width: 1.5));
    return InputDecoration(labelText: label, filled: true, fillColor: Colors.white,
      prefixIcon: Padding(padding: const EdgeInsets.all(12), child: Text(emoji, style: const TextStyle(fontSize: 18, fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji']))),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      labelStyle: const TextStyle(color: Color(0xFF735A52)),
      border: border, enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: const BorderSide(color: Color(0xFFB63D12), width: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(body: SingleChildScrollView(padding: const EdgeInsets.all(16),
      child: Form(key: _formKey, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _dateTimeBox('📅', 'Date', DateFormat('EEE, MMM d, yyyy').format(_selectedDate), _selectDate),
          const SizedBox(width: 10),
          _dateTimeBox('🕐', 'Time', _selectedTime.format(context), _selectTime),
        ]),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE7C7BE), width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [Text('👥', style: _emojiStyle), SizedBox(width: 8),
              Text('Party Size', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF2E211E)))]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [1,2,3,4,5,6,7,8].map((size) {
              final sel = _partySize == size;
              return ChoiceChip(label: Text('$size'), selected: sel,
                onSelected: (_) => setState(() { _partySize = size; _selectedTable = null; }),
                visualDensity: VisualDensity.compact,
                backgroundColor: Colors.white, selectedColor: const Color(0xFFB63D12), checkmarkColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: sel ? const Color(0xFFB63D12) : const Color(0xFFE7C7BE))),
                labelStyle: TextStyle(color: sel ? Colors.white : const Color(0xFF2E211E), fontWeight: FontWeight.w700));
            }).toList()),
          ])),


        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE7C7BE), width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const Text('🪑', style: _emojiStyle), const SizedBox(width: 8),
              const Expanded(child: Text('Select Table', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF2E211E)))),
              FilledButton.icon(onPressed: _scanTableQr, icon: const Icon(Icons.qr_code_scanner, size: 18),
                  label: const Text('Scan QR'))]),
            const Text('Booked tables and tables too small for your party cannot be selected.',
                style: TextStyle(fontSize: 12, color: Color(0xFF735A52))),
            const SizedBox(height: 8),
            Row(children: [
              const Text('Duration: ', style: TextStyle(fontWeight: FontWeight.w800)),
              ...[60, 90, 120].map((m) => Padding(padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: Text(m == 60 ? '1 hour' : m == 90 ? '1.5 hours' : '2 hours'),
                  selected: _durationMinutes == m, visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() { _durationMinutes = m; _selectedTable = null; })))),
            ]),
            Text('End time: ${TimeOfDay.fromDateTime(DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, _selectedTime.hour, _selectedTime.minute).add(Duration(minutes: _durationMinutes))).format(context)}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFB63D12))),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('reservations')
                  .where('date', isEqualTo: DateFormat('yyyy-MM-dd').format(_selectedDate)).snapshots(),
              builder: (context, snap) {
                final when = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day, _selectedTime.hour, _selectedTime.minute);
                final booked = <int>{};
                for (final d in snap.data?.docs ?? const <QueryDocumentSnapshot<Map<String, dynamic>>>[]) {
                  final data = d.data();
                  final status = (data['status'] ?? 'pending').toString();
                  if (status == 'cancelled' || status == 'completed') continue;
                  final ts = data['reservationAt'];
                  final table = data['tableNumber'];
                  if (ts is Timestamp && table is int) {
                    final start = ts.toDate();
                    final dur = (data['durationMinutes'] as num?)?.toInt() ?? 90;
                    final end = start.add(Duration(minutes: dur));
                    final newEnd = when.add(Duration(minutes: _durationMinutes));
                    if (when.isBefore(end) && start.isBefore(newEnd)) booked.add(table);
                  }
                }
                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance.collection('restaurantTables')
                      .orderBy('number').snapshots(),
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
                    return Wrap(spacing: 8, runSpacing: 8, children: tables.entries.map((e) {
                  final isBooked = booked.contains(e.key);
                  final tooSmall = e.value < _partySize;
                  final disabled = isBooked || tooSmall;
                  final selected = _selectedTable == e.key;
                  return ChoiceChip(
                    label: Text(isBooked ? 'Table ${e.key} - Booked' : 'Table ${e.key} (${e.value})'),
                    selected: selected,
                    onSelected: disabled ? null : (_) => setState(() { _selectedTable = e.key; _selectedTableCapacity = e.value; }),
                    selectedColor: const Color(0xFFB63D12),
                    labelStyle: TextStyle(color: selected ? Colors.white : disabled ? Colors.grey : const Color(0xFF2E211E),
                        fontWeight: FontWeight.w700, fontSize: 12),
                    visualDensity: VisualDensity.compact,
                  );
                    }).toList());
                  });
              }),
          ])),
        const SizedBox(height: 12),
        Consumer<CartProvider>(builder: (context, cart, _) {
          final items = cart.items.values.toList();
          return Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE7C7BE), width: 1.5), borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Text('🍽️', style: _emojiStyle), const SizedBox(width: 8),
                const Expanded(child: Text('Pre-order Items', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF2E211E)))),
                TextButton(onPressed: () {
                    if (widget.onBrowseMenu != null) { widget.onBrowseMenu!(); }
                    else { Navigator.pushNamed(context, '/homeScreen'); }
                  }, child: const Text('Browse Menu')),
              ]),
              const Text('Browse the menu and add items. We will keep them ready when you arrive. Pay at the restaurant.',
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
                  const Text('Items total (pay at restaurant)', style: TextStyle(fontWeight: FontWeight.w800)),
                  Text('A\$${cart.totalAmount.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w900, color: Color(0xFFB63D12))),
                ]),
              ],
            ]));
        }),
        const SizedBox(height: 16),
        const Text('Contact Information', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF2E211E))),
        const SizedBox(height: 10),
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
          const SizedBox(height: 6),
          const Text('Sign in to fill your contact details automatically, or type them below.',
              style: TextStyle(fontSize: 12, color: Color(0xFF735A52))),
          const SizedBox(height: 10),
        ],
        TextFormField(controller: _nameController, decoration: _dec('Full Name', '👤'),
          validator: (v) => v == null || v.isEmpty ? 'Please enter your name' : null),
        const SizedBox(height: 10),
        TextFormField(controller: _phoneController, decoration: _dec('Phone Number', '📞'),
          keyboardType: TextInputType.phone,
          validator: (v) => v == null || v.isEmpty ? 'Please enter your phone number' : null),
        const SizedBox(height: 10),
        TextFormField(controller: _emailController, decoration: _dec('Email Address', '✉️'),
          keyboardType: TextInputType.emailAddress,
          validator: (v) => v == null || !v.contains('@') ? 'Please enter a valid email' : null),
        const SizedBox(height: 10),
        TextFormField(controller: _specialRequestsController, decoration: _dec('Special Requests (Optional)', '📝'), maxLines: 2),
        const SizedBox(height: 12),
        Container(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE7C7BE), width: 1.5), borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('💳 Payment', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF2E211E))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(label: const Text('Pay Now'), selected: _paymentMethod == 'pay_now',
                  onSelected: (_) => setState(() => _paymentMethod = 'pay_now')),
              ChoiceChip(label: const Text('Pay by Cash'), selected: _paymentMethod == 'cash',
                  onSelected: (_) => setState(() => _paymentMethod = 'cash')),
              ChoiceChip(label: const Text('Pay at Counter'), selected: _paymentMethod == 'counter',
                  onSelected: (_) => setState(() => _paymentMethod = 'counter')),
            ]),
            Text(_paymentMethod == 'pay_now'
                ? 'Pay pre-order items online by card now.'
                : 'No payment now. Pay at the restaurant when you arrive.',
                style: const TextStyle(fontSize: 12, color: Color(0xFF735A52))),
          ])),
        const SizedBox(height: 16),
        SizedBox(width: double.infinity, height: 50, child: ElevatedButton(onPressed: _submitReservation,
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFB63D12), foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          child: Text(_paymentMethod == 'pay_now' ? 'Pay & Reserve Table' : 'Reserve Table', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)))),
      ]))));
  }
}
