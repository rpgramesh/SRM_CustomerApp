import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/cart_provider.dart';
import '../providers/favorites_provider.dart';

class PremiumHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final ValueChanged<String>? onSearch;
  final bool showBack;
  const PremiumHeaderBar({super.key, required this.title, this.onSearch, this.showBack = false});
  @override
  Size get preferredSize => const Size.fromHeight(92);
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFF102E20), Color(0xFF1E5631), Color(0xFF173D2A)]),
        border: Border(bottom: BorderSide(color: Color(0xFFC9A227), width: 2)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 8, 2),
          child: Column(children: [
            Row(children: [

              SizedBox(height: 34, width: 46, child: Image.asset('assets/images/delhinightslogo.png', fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(Icons.restaurant_menu, color: Color(0xFFE8C766), size: 30))),
              const SizedBox(width: 8),
              Expanded(child: Container(height: 40,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                child: TextField(onChanged: onSearch,
                  decoration: const InputDecoration(hintText: 'Search dishes', border: InputBorder.none,
                    prefixIcon: Icon(Icons.search_rounded, color: Color(0xFF173D2A), size: 20),
                    prefixIconConstraints: BoxConstraints(minWidth: 34, minHeight: 40),
                    contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                    hintStyle: TextStyle(fontSize: 13.5, color: Color(0xFF6B7A70))),
                  style: const TextStyle(fontSize: 14)))),
              IconButton(padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 36, minHeight: 40), icon: const Icon(Icons.qr_code_scanner_rounded, size: 22, color: Color(0xFFE8C766)),
                tooltip: 'Scan table QR code', onPressed: () => Navigator.pushNamed(context, '/homeScreen')),
              Stack(children: [
                IconButton(padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 36, minHeight: 40), icon: const Icon(Icons.shopping_cart_outlined, size: 22, color: Colors.white),
                  onPressed: () => Navigator.pushNamed(context, '/cart')),
                Consumer<CartProvider>(builder: (context, cart, _) => cart.itemCount == 0
                  ? const SizedBox()
                  : Positioned(right: 1, top: 2, child: Container(padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text('${cart.itemCount}', textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))))),
              ]),
              Stack(clipBehavior: Clip.none, children: [
                IconButton(padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 36, minHeight: 40), icon: const Icon(Icons.favorite_border_rounded, size: 22, color: Colors.white),
                  onPressed: () => Navigator.pushNamed(context, '/favoritesScreen')),
                Consumer<FavoritesProvider>(builder: (context, favorites, _) => favorites.favoriteCount == 0
                  ? const SizedBox.shrink()
                  : Positioned(right: 1, top: 2, child: Container(padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16), alignment: Alignment.center,
                      child: Text('${favorites.favoriteCount}',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))))),
              ]),
              IconButton(padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 36, minHeight: 40), icon: const Icon(Icons.person_outline_rounded, size: 23, color: Colors.white),
                onPressed: () => Navigator.pushNamed(context, '/profileScreen')),
            ]),
            Row(children: [
              if (showBack)
                IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white),
                  tooltip: 'Back', onPressed: () => Navigator.maybePop(context)),
              Expanded(child: Text(title, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800))),
              if (showBack) const SizedBox(width: 40),
            ]),
          ]),
        ),
      ),
    );
  }
}
