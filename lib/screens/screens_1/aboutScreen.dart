import 'package:flutter/material.dart';
import 'package:restaurant_app/widgets/premium_header_bar.dart';
import 'package:restaurant_app/widgets/widgets_1/customNavBar.dart';

class AboutScreen extends StatelessWidget {
  static const routeName = '/aboutScreen';
  const AboutScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F7),
      bottomNavigationBar: const CustomNavBar(more: true),
      appBar: const PremiumHeaderBar(showBack: true, title: 'About Us'),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Container(padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [Color(0xFF102E20), Color(0xFF1E5631)])),
          child: Column(children: [
            SizedBox(height: 72, child: Image.asset('assets/images/delhinightslogo.png', fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(Icons.restaurant_menu, color: Color(0xFFE8C766), size: 56))),
            const SizedBox(height: 12),
            const Text('Delhi Nights', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            const Text('Rich Indian flavours, sweets, tiffin packs and catering for every celebration.',
              textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFE8C766))),
          ])),
        const SizedBox(height: 16),
        const _AboutCard('🍛', 'Our Food', 'Fresh curries, biryani, snacks, sweets and party packs made for pickup and table reservations.'),
        const _AboutCard('🎁', 'Rewards', 'Earn 1 point for every A\$1 spent. 200 points gives A\$10 member money.'),
        const _AboutCard('📍', 'Visit Us', 'Store address, opening hours and holiday status are shown live on the Home page.'),
      ]),
    );
  }
}
class _AboutCard extends StatelessWidget {
  final String emoji; final String title; final String text;
  const _AboutCard(this.emoji, this.title, this.text);
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20),
      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))]),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(emoji, style: const TextStyle(fontSize: 30,
        fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji'])),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(text, style: const TextStyle(color: Color(0xFF817772), height: 1.35)),
      ])),
    ]));
}
