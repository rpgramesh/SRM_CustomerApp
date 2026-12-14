import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:restaurant_app/providers/auth_provider.dart';
import 'package:restaurant_app/screens/order_history_screen.dart';
import 'package:restaurant_app/services/order_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _orange = Color(0xFFFF4B0A);
  static const _ink = Color(0xFF211B18);
  static const _muted = Color(0xFF817772);
  static const _filters = ['All', 'Active', 'Payments'];

  String _selectedFilter = 'All';

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthProvider>().user?.uid;

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F7),
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: _orange,
        foregroundColor: _ink,
        elevation: 0,
      ),
      body: userId == null
          ? _buildEmptyState(
              icon: Icons.person_outline,
              title: 'Sign in to view order updates',
              subtitle: 'Updates for your orders will appear here.',
            )
          : StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
              stream: context
                  .read<OrderService>()
                  .getCustomerOrderDocuments(userId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _buildEmptyState(
                    icon: Icons.error_outline,
                    title: 'Unable to load updates',
                    subtitle: 'Please check your connection and try again.',
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(color: _orange),
                  );
                }

                final orders = [...?snapshot.data]..sort(
                    (first, second) => _orderDate(second.data())
                        .compareTo(_orderDate(first.data())),
                  );
                final filtered = orders.where((document) {
                  final data = document.data();
                  switch (_selectedFilter) {
                    case 'Active':
                      return _isActive(data);
                    case 'Payments':
                      return _hasPaymentUpdate(data);
                    default:
                      return true;
                  }
                }).toList();

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          spacing: 8,
                          children: _filters.map((filter) {
                            final selected = filter == _selectedFilter;
                            return ChoiceChip(
                              label: Text(filter),
                              selected: selected,
                              selectedColor: _orange.withValues(alpha: 0.15),
                              labelStyle: TextStyle(
                                color: selected ? _orange : _muted,
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) =>
                                  setState(() => _selectedFilter = filter),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    Expanded(
                      child: filtered.isEmpty
                          ? _buildEmptyState(
                              icon: Icons.notifications_none,
                              title: 'No updates yet',
                              subtitle:
                                  'Updates for your orders will appear here.',
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                              itemCount: filtered.length,
                              itemBuilder: (context, index) => _OrderUpdateCard(
                                document: filtered[index],
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const OrderHistoryScreen(),
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ],
                );
              },
            ),
    );
  }

  Widget _buildEmptyState({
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

  static bool _isActive(Map<String, dynamic> data) {
    const active = {
      'pending',
      'confirmed',
      'preparing',
      'readyforpickup',
      'outfordelivery',
    };
    final status = (data['status'] ?? '').toString().toLowerCase();
    return status != 'draft' && active.contains(status);
  }

  static bool _hasPaymentUpdate(Map<String, dynamic> data) =>
      data['paymentStatus'] != null;
}

class _OrderUpdateCard extends StatelessWidget {
  const _OrderUpdateCard({required this.document, required this.onTap});

  final QueryDocumentSnapshot<Map<String, dynamic>> document;
  final VoidCallback onTap;

  static const _orange = Color(0xFFFF4B0A);
  static const _muted = Color(0xFF817772);

  @override
  Widget build(BuildContext context) {
    final data = document.data();
    final status = (data['status'] ?? 'pending').toString();
    final paymentStatus =
        (data['paymentStatus'] ?? '').toString().toLowerCase();
    final isPaid = paymentStatus == 'succeeded';
    final isDraft =
        status.toLowerCase() == 'draft' || paymentStatus == 'unpaid';
    final title = isPaid
        ? 'Payment successful'
        : isDraft
            ? 'Order saved as draft'
            : 'Order ${_statusText(status)}';
    final message = isPaid
        ? 'Your payment has been received. Your order is being processed.'
        : isDraft
            ? 'This order is saved to your account, but payment is not complete.'
            : 'Your order status has been updated.';
    final icon = isPaid
        ? Icons.verified_outlined
        : isDraft
            ? Icons.pending_outlined
            : Icons.restaurant_outlined;
    final color = isPaid
        ? const Color(0xFF27834A)
        : isDraft
            ? const Color(0xFFB36B00)
            : _orange;
    final orderNumber =
        document.id.substring(0, document.id.length.clamp(0, 8));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFEDE5E1)),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.1),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              const SizedBox(height: 5),
              Text(
                'Order #$orderNumber · ${_formatDate(_orderDate(data))}',
                style: const TextStyle(color: _muted, fontSize: 12),
              ),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: _muted),
      ),
    );
  }

  static String _statusText(String status) {
    final normalized = status.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (match) => '${match[1]} ${match[2]}',
    );
    return normalized[0].toUpperCase() + normalized.substring(1);
  }

  static String _formatDate(DateTime date) {
    if (date.millisecondsSinceEpoch == 0) return 'Date unavailable';
    return '${date.day}/${date.month}/${date.year}';
  }
}

DateTime _orderDate(Map<String, dynamic> data) {
  final value = data['updatedAt'] ?? data['orderTime'] ?? data['createdAt'];
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}
