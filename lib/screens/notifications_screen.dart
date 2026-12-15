import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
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
  @override
  void initState() {
    super.initState();
    NotificationService().registerPushToken();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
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
                final docs = snapshot.data!;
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
