import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:restaurant_app/models/menu_item.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/services/offer_service.dart';
import 'package:restaurant_app/widgets/enhanced_menu_item_card.dart';
import 'package:restaurant_app/widgets/widgets_1/customNavBar.dart';

class OfferScreen extends StatelessWidget {
  static const routeName = "/offerScreen";

  const OfferScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF30221E),
        centerTitle: true,
        title: const Text('Special Offers',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          Consumer<CartProvider>(
            builder: (context, cart, _) => Stack(
              children: [
                IconButton(
                  onPressed: () => Navigator.pushNamed(context, '/cart'),
                  icon: const Icon(Icons.shopping_cart_outlined),
                ),
                if (cart.itemCount > 0)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFF4F1A),
                        shape: BoxShape.circle,
                      ),
                      child: Text('${cart.itemCount}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 10)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: StreamBuilder<List<MenuItem>>(
        stream: OfferService().getOfferItems(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          final items = snapshot.data ?? [];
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
              childAspectRatio: 0.72,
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
