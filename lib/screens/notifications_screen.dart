import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../widgets/premium_header_bar.dart';
import '../widgets/widgets_1/customNavBar.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/notification_service.dart';
import 'order_history_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  Map<String, bool> _prefs = {
    'push': true,
    'email': false,
    'orderUpdates': true,
    'promos': false,
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final user = context.read<AuthProvider>().user;
      if (user != null) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .get();
          final settings = doc.data()?['settings'];
          if (settings is Map && mounted) {
            setState(() {
              for (final key in _prefs.keys) {
                if (settings[key] is bool) {
                  _prefs[key] = settings[key] as bool;
                }
              }
            });
          }
        } catch (_) {}
      }
      // Push token only when Push Notifications enabled.
      if (_prefs['push'] == true) {
        NotificationService().registerPushToken();
      }
    });
  }

  bool _allowed(String type) {
    if (type == 'promo') return _prefs['promos'] == true;
    if (type == 'order_status') return _prefs['orderUpdates'] == true;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      bottomNavigationBar: const CustomNavBar(more: true),
      appBar: const PremiumHeaderBar(showBack: true, title: 'Notifications'),
      body: user == null
          ? const Center(child: Text('Sign in to view notifications.'))
          : StreamBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
              stream: NotificationService().customerStream(user.uid),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Notifications unavailable yet.\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!
                    .where((d) => _allowed(d.data()['type']?.toString() ?? ''))
                    .toList();
                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'No notifications yet.\nOrder, store and offer updates will appear here.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data();
                    final unread =
                        !((data['readBy'] as List?) ?? []).contains(user.uid);
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          _icon(data['type']?.toString() ?? ''),
                          color: unread ? Colors.green : Colors.grey,
                        ),
                        title: Text(
                          data['title']?.toString() ?? 'Notification',
                          style: TextStyle(
                            fontWeight:
                                unread ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                        subtitle: Text(data['body']?.toString() ?? ''),
                        trailing: unread
                            ? const Icon(Icons.circle,
                                size: 10, color: Colors.green)
                            : null,
                        onTap: () async {
                          await NotificationService().markRead(doc.id);
                          if (!context.mounted) return;
                          if (data['orderId'] != null) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const OrderHistoryScreen(),
                              ),
                            );
                          }
                        },
                      ),
                    );
                  },
                );
              },
            ),
    );
  }

  IconData _icon(String type) {
    switch (type) {
      case 'order_status':
        return Icons.receipt_long_outlined;
      case 'store':
        return Icons.storefront_outlined;
      case 'promo':
        return Icons.local_offer_outlined;
      case 'review_reply':
        return Icons.rate_review_outlined;
      default:
        return Icons.notifications_outlined;
    }
  }
}
