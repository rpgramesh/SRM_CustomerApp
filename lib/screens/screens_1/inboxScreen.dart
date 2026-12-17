import 'package:flutter/material.dart';
import 'package:restaurant_app/screens/notifications_screen.dart';
import 'package:restaurant_app/widgets/premium_header_bar.dart';
import 'package:restaurant_app/widgets/widgets_1/customNavBar.dart';
class InboxScreen extends StatelessWidget {
  static const routeName = '/inboxScreen';
  const InboxScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F7),
      bottomNavigationBar: const CustomNavBar(more: true),
      appBar: const PremiumHeaderBar(showBack: true, title: 'Inbox'),
      body: Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Text('✉️', style: TextStyle(fontSize: 64, fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji'])),
        const SizedBox(height: 16),
        const Text('No messages yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text('Order updates and offers appear in Notifications.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF817772))),
        const SizedBox(height: 20),
        FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF4B0A)), child: const Text('Open Notifications')),
      ]))),
    );
  }
}
