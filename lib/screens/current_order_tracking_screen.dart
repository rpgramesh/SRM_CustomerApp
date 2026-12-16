import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:restaurant_app/providers/auth_provider.dart';
import 'package:restaurant_app/services/order_service.dart';

class CurrentOrderTrackingScreen extends StatelessWidget {
  const CurrentOrderTrackingScreen({super.key});

  static const _orange = Color(0xFFFF4B0A);
  static const _ink = Color(0xFF211B18);
  static const _muted = Color(0xFF817772);
  static const _activeStatuses = {
    'pending',
    'confirmed',
    'preparing',
    'readyforpickup',
    'outfordelivery',
  };
  static const _steps = [
    ('Order placed', Icons.receipt_long_outlined),
    ('Confirmed', Icons.check_circle_outline),
    ('Preparing', Icons.restaurant_outlined),
    ('Ready for pickup', Icons.takeout_dining),
    ('On the way', Icons.delivery_dining),
    ('Delivered', Icons.home_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthProvider>().user?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F7),
      appBar: AppBar(
        title: const Text('Track Current Order', style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        foregroundColor: _ink,
        elevation: 0,
      ),
      body: userId == null
          ? _message(
              icon: Icons.person_outline,
              title: 'Sign in to track your order',
              subtitle: 'Your order progress is linked to your account.',
            )
          : StreamBuilder<
              List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
              stream:
                  context.read<OrderService>().getCustomerOrderDocuments(userId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _message(
                    icon: Icons.error_outline,
                    title: 'Unable to load order status',
                    subtitle: 'Please check your connection and try again.',
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: _orange),
                  );
                }

                final orders = (snapshot.data ?? [])
                    .where((document) => _isActive(document.data()))
                    .toList()
                  ..sort(
                    (first, second) =>
                        _orderDate(second.data())
                            .compareTo(_orderDate(first.data())),
                  );

                if (orders.isEmpty) {
                  return _message(
                    icon: Icons.delivery_dining_outlined,
                    title: 'No active orders',
                    subtitle:
                        'When you place an order, its live progress will appear here.',
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16,8,16,12),
                  itemCount: 1,
                  itemBuilder: (context, index) =>
                      _TrackingCard(document: orders[index]),
                );
              },
            ),
    );
  }

  static bool _isActive(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString().toLowerCase();
    return status != 'draft' && _activeStatuses.contains(status);
  }

  static Widget _message({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 60, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: _ink,
                fontSize: 19,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({required this.document});

  final QueryDocumentSnapshot<Map<String, dynamic>> document;

  static const _orange = Color(0xFFFF4B0A);
  static const _ink = Color(0xFF211B18);
  static const _muted = Color(0xFF817772);
  static const _steps = CurrentOrderTrackingScreen._steps;

  @override
  Widget build(BuildContext context) {
    final data = document.data();
    final status = (data['status'] ?? 'pending').toString().toLowerCase();
    final currentStep = _stepFor(status);
    final items = data['items'] is Iterable
        ? (data['items'] as Iterable).whereType<Map>().toList()
        : const <Map>[];
    final orderNumber = document.id.substring(0, document.id.length.clamp(0, 8));
    final currency = (data['currency'] ?? 'AUD').toString();
    final total = _number(data['totalAmount']).toStringAsFixed(2);
    final date = _orderDate(data);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFEDE5E1)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.receipt_long, color: _orange),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Order #$orderNumber',
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '$currency $total',
                  style: const TextStyle(
                    color: _orange,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              date.millisecondsSinceEpoch == 0
                  ? 'Order date unavailable'
                  : 'Placed ${date.day}/${date.month}/${date.year} '
                      'at ${date.hour.toString().padLeft(2, '0')}:'
                      '${date.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
            if (items.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                items
                    .map((item) =>
                        '${_number(item['quantity'], fallback: 1).toInt()} × ${item['name'] ?? 'Item'}')
                    .join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _ink, height: 1.35),
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1),
            ),
            for (var index = 0; index < _steps.length; index++)
              _buildStep(_steps[index], index, currentStep),
          ],
        ),
      ),
    );
  }

  Widget _buildStep(
    (String, IconData) step,
    int index,
    int currentStep,
  ) {
    final complete = index <= currentStep;
    final current = index == currentStep;
    final color = complete ? _orange : const Color(0xFFD8D1CD);
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        children: [
          Icon(step.$2, size: 20, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              step.$1,
              style: TextStyle(
                color: complete ? _ink : _muted,
                fontSize: 14,
                fontWeight: current ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
          ),
          if (current)
            const Text(
              'CURRENT',
              style: TextStyle(
                color: _orange,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
        ],
      ),
    );
  }

  static int _stepFor(String status) {
    switch (status) {
      case 'confirmed':
        return 1;
      case 'preparing':
        return 2;
      case 'readyforpickup':
        return 3;
      case 'outfordelivery':
        return 4;
      default:
        return 0;
    }
  }

  static double _number(Object? value, {double fallback = 0}) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? fallback;
  }
}

DateTime _orderDate(Map<String, dynamic> data) {
  final value = data['orderTime'] ?? data['createdAt'];
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}
