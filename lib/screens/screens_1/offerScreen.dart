import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:restaurant_app/models/menu_item.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/services/offer_service.dart';
import 'package:restaurant_app/widgets/enhanced_menu_item_card.dart';
import 'package:restaurant_app/widgets/widgets_1/customNavBar.dart';
import 'package:restaurant_app/widgets/premium_header_bar.dart';

class OfferScreen extends StatefulWidget {
  static const routeName = "/offerScreen";

  const OfferScreen({super.key});

  @override
  State<OfferScreen> createState() => _OfferScreenState();
}
class _OfferScreenState extends State<OfferScreen> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: PremiumHeaderBar(title: 'Special Offers', onSearch: (v) => setState(() => _query = v.trim().toLowerCase())),
      body: StreamBuilder<List<MenuItem>>(
        stream: OfferService().getOfferItems(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final items = (snapshot.data ?? []).where((i) => _query.isEmpty || i.name.toLowerCase().contains(_query)).toList();
          if (items.isEmpty) {
            return const Center(
                child: Text('No special offers available right now!'));
          }
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            itemCount: items.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.98,
            ),
            itemBuilder: (context, index) =>
                EnhancedMenuItemCard(item: items[index]),
          );
        },
      ),
      bottomNavigationBar: const CustomNavBar(
          home: false, menu: false, offer: true, profile: false, more: false),
    );
  }
}
