import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:restaurant_app/providers/auth_provider.dart';
import 'package:restaurant_app/services/order_service.dart';
import '../widgets/premium_header_bar.dart';
import '../widgets/dish_image.dart';
import '../widgets/widgets_1/customNavBar.dart';

class OrderHistoryScreen extends StatelessWidget {
  const OrderHistoryScreen({super.key});

  static const _orange = Color(0xFFFF4B0A);
  static const _ink = Color(0xFF211B18);
  static const _muted = Color(0xFF817772);
  static const _canvas = Color(0xFFFFF8F7);

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthProvider>().user?.uid;

    return Scaffold(
      backgroundColor: _canvas,
      bottomNavigationBar: const CustomNavBar(more: true),
      appBar: const PremiumHeaderBar(showBack: true, title: 'My Orders'),
      body: userId == null
          ? _buildSignInPrompt(context)
          : StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
              stream: context
                  .read<OrderService>()
                  .getCustomerOrderDocuments(userId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _buildMessage(
                    icon: Icons.error_outline,
                    title: 'Unable to load orders',
                    subtitle: snapshot.error.toString(),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: _orange),
                  );
                }

                final orders = [...?snapshot.data]
                    .where((doc) =>
                        doc.data()['paymentStatus'] == 'succeeded' ||
                        doc.data()['paymentStatus'] == null)
                    .toList();
                orders.sort(
                  (first, second) => _orderDate(second.data())
                      .compareTo(_orderDate(first.data())),
                );

                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance.collection('reservations')
                      .where('userId', isEqualTo: userId).snapshots(),
                  builder: (context, resSnap) {
                    final reservations = [...?resSnap.data?.docs];
                    DateTime resDate(Map<String, dynamic> d) {
                      final v = d['createdAt'] ?? d['reservationAt'];
                      return v is Timestamp ? v.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
                    }
                    final entries = <(DateTime, Widget)>[
                      for (final o in orders) (_orderDate(o.data()), _OrderCard(document: o)),
                      for (final r in reservations) (resDate(r.data()), _ReservationCard(document: r)),
                    ]..sort((a, b) => b.$1.compareTo(a.$1));
                    if (entries.isEmpty) {
                      return _buildMessage(
                        icon: Icons.receipt_long,
                        title: 'No orders yet',
                        subtitle: 'Your order and table reservation history will appear here',
                      );
                    }
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16,8,16,12),
                      children: entries.map((e) => e.$2).toList(),
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildSignInPrompt(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.person_outline, size: 56, color: _muted),
            const SizedBox(height: 16),
            const Text(
              'Sign in to view your orders',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _ink,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Drafts and completed payments are saved to your account.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _muted, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.pushNamed(context, '/loginScreen'),
              style: FilledButton.styleFrom(backgroundColor: _orange),
              child: const Text('Sign in'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessage({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _muted,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.document});

  final QueryDocumentSnapshot<Map<String, dynamic>> document;

  static const _orange = Color(0xFFFF4B0A);
  static const _ink = Color(0xFF211B18);
  static const _muted = Color(0xFF817772);

  @override
  Widget build(BuildContext context) {
    final data = document.data();
    final paymentStatus =
        (data['paymentStatus'] ?? '').toString().toLowerCase();
    final orderStatus = (data['status'] ?? '').toString().toLowerCase();
    final isPaid = paymentStatus == 'succeeded';
    final isDraft = orderStatus == 'draft' || paymentStatus == 'unpaid';
    final statusLabel = isPaid
        ? 'Paid'
        : isDraft
            ? 'Draft · unpaid'
            : _capitalize(orderStatus.isEmpty ? 'pending' : orderStatus);
    final statusColor = isPaid
        ? const Color(0xFF27834A)
        : isDraft
            ? const Color(0xFFB36B00)
            : _orange;
    final items = _orderItems(data['items']);
    final total = _number(data['totalAmount']);
    final currency = (data['currency'] ?? 'AUD').toString();

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFEDE5E1)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16,8,16,12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Order #${document.id.substring(0, document.id.length.clamp(0, 8))}',
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _formatOrderDate(data),
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
            if (items.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Divider(height: 1),
              ),
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${_number(item['quantity'], fallback: 1).toInt()} × ${item['name'] ?? 'Item'}',
                          style: const TextStyle(color: _ink, fontSize: 14),
                        ),
                      ),
                      Text(
                        '$currency ${(_number(item['price']) * _number(item['quantity'], fallback: 1)).toStringAsFixed(2)}',
                        style: const TextStyle(color: _muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1),
            ),
            Row(
              children: [
                Text(
                  isPaid
                      ? 'Payment successful'
                      : isDraft
                          ? 'Payment pending'
                          : 'Total',
                  style: TextStyle(
                    color: isPaid ? const Color(0xFF27834A) : _muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                Text(
                  '$currency ${total.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: _orange,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _formatOrderDate(Map<String, dynamic> data) {
    final date = _orderDate(data);
    if (date.millisecondsSinceEpoch == 0) return 'Date unavailable';
    return 'Ordered ${date.day}/${date.month}/${date.year} at '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  static double _number(Object? value, {double fallback = 0}) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static List<Map<String, dynamic>> _orderItems(Object? value) {
    if (value is! Iterable) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';
}

DateTime _orderDate(Map<String, dynamic> data) {
  final value = data['orderTime'] ?? data['createdAt'];
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}


class _ReservationCard extends StatelessWidget {
  const _ReservationCard({required this.document});
  final QueryDocumentSnapshot<Map<String, dynamic>> document;
  static const _orange = Color(0xFFFF4B0A);
  static const _ink = Color(0xFF211B18);
  static const _muted = Color(0xFF817772);

  Widget _symbolText(IconData icon, String text) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16, color: const Color(0xFF173D2A)),
      const SizedBox(width: 5),
      Text(text, style: const TextStyle(color: _muted, fontSize: 13, fontWeight: FontWeight.w600)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final d = document.data();
    final status = (d['status'] ?? 'pending').toString();
    final paid = d['paymentStatus'] == 'paid';
    final items = (d['items'] as List?) ?? const [];
    double numOf(Object? v) => v is num ? v.toDouble() : 0;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      color: Colors.white, elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE3D5B8))),
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(
              '🪑 Table Reservation #${document.id.substring(0, document.id.length.clamp(0, 8))}',
              style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w700))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: const Color(0xFF27834A).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20)),
              child: Text(status.toUpperCase(),
                  style: const TextStyle(color: Color(0xFF27834A), fontSize: 12, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 14, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            _symbolText(Icons.table_restaurant, '${(d['tableNumbers'] is List && (d['tableNumbers'] as List).isNotEmpty) ? (d['tableNumbers'] as List).map((v) => 'Table $v').join(' + ') : 'Table ${d['tableNumber'] ?? '-'}'} for ${d['partySize'] ?? ''}'),
            _symbolText(Icons.calendar_month, '${d['date'] ?? ''}'),
            _symbolText(Icons.schedule, '${d['time'] ?? ''}'),
            _symbolText(Icons.timer_outlined, '${d['durationMinutes'] ?? 90} min'),
          ]),
          if (items.isNotEmpty) ...[
            const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1)),
            ...items.map((raw) {
              final it = Map<String, dynamic>.from(raw as Map);
              return Padding(padding: const EdgeInsets.only(bottom: 7), child: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(8),
                  child: DishImage(imageUrl: (it['image'] ?? it['imageUrl'] ?? '').toString(),
                      dishName: (it['name'] ?? 'Item').toString(), width: 36, height: 36)),
                const SizedBox(width: 10),
                Expanded(child: Text('${numOf(it['quantity']).toInt()} × ${it['name'] ?? 'Item'}',
                    style: const TextStyle(color: _ink, fontSize: 14))),
                Text('AUD ${numOf(it['total']).toStringAsFixed(2)}',
                    style: const TextStyle(color: _muted, fontSize: 13)),
              ]));
            }),
            if (numOf(d['promoDiscount']) > 0)
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Discount (${d['promoCode']})'), Text('-AUD ${numOf(d['promoDiscount']).toStringAsFixed(2)}')]),
            if (numOf(d['memberMoneyDiscount']) > 0)
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Discount (Member money)'), Text('-AUD ${numOf(d['memberMoneyDiscount']).toStringAsFixed(2)}')]),
            if (numOf(d['giftCardDiscount']) > 0)
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Discount (Gift card)'), Text('-AUD ${numOf(d['giftCardDiscount']).toStringAsFixed(2)}')]),
          ],
          const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1)),
          Row(children: [
            Text(paid ? 'Paid (${d['paymentMethod'] == 'pay_now' ? 'online' : d['paymentMethod']})' : 'Pay at restaurant',
                style: TextStyle(color: paid ? const Color(0xFF27834A) : _muted,
                    fontSize: 13, fontWeight: FontWeight.w600)),
            const Spacer(),
            Text('AUD ${numOf(d['payableTotal'] ?? d['itemsTotal']).toStringAsFixed(2)}',
                style: const TextStyle(color: Color(0xFF173D2A), fontSize: 16, fontWeight: FontWeight.w800)),
          ]),
        ])),
    );
  }
}
