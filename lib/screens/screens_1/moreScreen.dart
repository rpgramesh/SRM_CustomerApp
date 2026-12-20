import 'package:flutter/material.dart';
import 'package:restaurant_app/screens/notifications_screen.dart';
import 'package:restaurant_app/screens/order_history_screen.dart';
import 'package:restaurant_app/screens/payment_methods_screen.dart';
import 'package:restaurant_app/screens/screens_1/aboutScreen.dart';
import 'package:restaurant_app/screens/screens_1/inboxScreen.dart';
import 'package:restaurant_app/widgets/premium_header_bar.dart';
import 'package:restaurant_app/widgets/widgets_1/customNavBar.dart';
import 'package:restaurant_app/theme/responsive_layout.dart';

class MoreScreen extends StatelessWidget {
  static const routeName = '/moreScreen';
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final items = <(String, String, String, Widget)>[
      ('💳', 'Payment Details', 'Cards, gift cards and payment options', const PaymentMethodsScreen()),
      ('🛍️', 'My Orders', 'Pickup orders and table reservations', const OrderHistoryScreen()),
      ('🔔', 'Notifications', 'Order updates, offers and rewards', const NotificationsScreen()),
      ('✉️', 'Inbox', 'Messages from Delhi Nights', const InboxScreen()),
      ('ℹ️', 'About Us', 'Delhi Nights story and store details', const AboutScreen()),
    ];
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F7),
      appBar: const PremiumHeaderBar(title: 'More'),
      bottomNavigationBar: const CustomNavBar(more: true),
      body: DesktopContent(child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final (emoji, title, subtitle, page) = items[i];
          return Material(
            color: Colors.white, borderRadius: BorderRadius.circular(20),
            elevation: 2, shadowColor: const Color(0x22000000),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)),
              child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [
                Container(width: 56, height: 56,
                  decoration: const BoxDecoration(shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [Color(0xFF173D2A), Color(0xFF1E5631)])),
                  alignment: Alignment.center,
                  child: Text(emoji, style: const TextStyle(fontSize: 26,
                    fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji']))),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF211B18))),
                  const SizedBox(height: 3),
                  Text(subtitle, style: const TextStyle(color: Color(0xFF817772))),
                ])),
                const Icon(Icons.chevron_right, color: Color(0xFFFF4B0A)),
              ])),
            ),
          );
        },
      )),
    );
  }
}
