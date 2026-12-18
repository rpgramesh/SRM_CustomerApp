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
  Size get preferredSize => const Size.fromHeight(100);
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
          padding: const EdgeInsets.fromLTRB(16, 2, 12, 4),
          child: Column(children: [
            Row(children: [

              SizedBox(height: 36, width: 54, child: Image.asset('assets/images/delhinightslogo.png', fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(Icons.restaurant_menu, color: Color(0xFFE8C766), size: 30))),
              const SizedBox(width: 10),
              Expanded(child: Container(height: 40,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
                child: TextField(onChanged: onSearch,
                  decoration: const InputDecoration(hintText: 'Search for dishes...', border: InputBorder.none,
                    prefixIcon: Padding(padding: EdgeInsets.all(10), child: Text('🔍', style: TextStyle(fontSize: 18,
                      fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji']))),
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8), hintStyle: TextStyle(fontSize: 14)),
                  style: const TextStyle(fontSize: 14)))),
              IconButton(icon: const Icon(Icons.qr_code_scanner, size: 26, color: Color(0xFFE8C766)),
                tooltip: 'Scan table QR code', onPressed: () => Navigator.pushNamed(context, '/homeScreen')),
              Stack(children: [
                IconButton(icon: const Text('🛒', style: TextStyle(fontSize: 22,
                  fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji'])),
                  onPressed: () => Navigator.pushNamed(context, '/cart')),
                Consumer<CartProvider>(builder: (context, cart, _) => cart.itemCount == 0
                  ? const SizedBox()
                  : Positioned(right: 4, top: 4, child: Container(padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text('${cart.itemCount}', textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))))),
              ]),
              Stack(clipBehavior: Clip.none, children: [
                IconButton(icon: const Text('❤️', style: TextStyle(fontSize: 22,
                  fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji'])),
                  onPressed: () => Navigator.pushNamed(context, '/favoritesScreen')),
                Consumer<FavoritesProvider>(builder: (context, favorites, _) => favorites.favoriteCount == 0
                  ? const SizedBox.shrink()
                  : Positioned(right: 4, top: 4, child: Container(padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16), alignment: Alignment.center,
                      child: Text('${favorites.favoriteCount}',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))))),
              ]),
              IconButton(icon: const Text('👤', style: TextStyle(fontSize: 22,
                fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji'])),
                onPressed: () => Navigator.pushNamed(context, '/profileScreen')),
            ]),
            Row(children: [
              if (showBack)
                IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white),
                  tooltip: 'Back', onPressed: () => Navigator.maybePop(context)),
              Expanded(child: Text(title, textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800))),
              if (showBack) const SizedBox(width: 48),
            ]),
          ]),
        ),
      ),
    );
  }
}
