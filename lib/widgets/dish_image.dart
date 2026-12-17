import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../theme/design_tokens.dart';

/// Smart dish image that never shows a broken-image icon.
///
/// Resolution order:
/// 1. If [imageUrl] is a bundled asset that exists, show it
///    (SVG via SvgPicture.asset, PNG/JPG via Image.asset).
/// 2. If it is an http(s) URL, try Image.network, and on any error fall
///    back to the local asset matched by [dishName].
/// 3. If the asset path does not exist (for example a Firestore record
///    pointing at assets/images/goat_vindaloo.svg, which is not bundled),
///    use the name-to-asset map below.
/// 4. Final fallback: a warm orange/red gradient with a restaurant icon.
///    No Icons.image_not_supported / Icons.broken_image anywhere.
class DishImage extends StatelessWidget {
  final String imageUrl;
  final String dishName;
  final BoxFit fit;
  final double? width;
  final double? height;

  const DishImage({
    super.key,
    required this.imageUrl,
    required this.dishName,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  /// Bundled image assets that actually exist in assets/images/.
  /// Anything not in this set must never be passed to SvgPicture.asset
  /// or Image.asset, or Flutter will show a broken asset at runtime.
  static const Set<String> _knownAssets = {
    'assets/images/aloopuri.svg',
    'assets/images/biryani.svg',
    'assets/images/butter_chicken.svg',
    'assets/images/butter_naan.svg',
    'assets/images/cheese_naan.svg',
    'assets/images/chicken_biryani.svg',
    'assets/images/chicken_saag.svg',
    'assets/images/coconut_rice.svg',
    'assets/images/garlic_naan.svg',
    'assets/images/lamb_madras.svg',
    'assets/images/lemon_rice.svg',
    'assets/images/manchurian.svg',
    'assets/images/meat_biryani.svg',
    'assets/images/naan.svg',
    'assets/images/onion_kulcha.svg',
    'assets/images/paneer_tikka.svg',
    'assets/images/paratha.svg',
    'assets/images/plain_naan.svg',
    'assets/images/samosa.svg',
    'assets/images/samosa234.svg',
    'assets/images/steam_rice.svg',
    'assets/images/tandoori_roti.svg',
    'assets/images/veg_biryani.svg',
    'assets/images/veg_pulao.svg',
    'assets/images/delhinightslogo.png',
    'assets/images/delhinightslogo.svg',
    'assets/images/real/dessert.jpg',
    'assets/images/category_sweets.jpg',
    'assets/images/category_tiffin.jpg',
    'assets/images/category_catering.jpg',
    'assets/images/category_snacks.jpg',
  };

  /// Assets whose file name ends in .svg but which actually contain PNG or
  /// JPEG raster data. They MUST be rendered with Image.asset (which sniffs
  /// the real byte format), never with SvgPicture, or the SVG parser throws
  /// an XmlParserException and the dish shows a blank pale area.
  static const Set<String> _rasterAssets = {
    'assets/images/aloopuri.svg', // PNG
    'assets/images/butter_chicken.svg', // JPEG
    'assets/images/butter_naan.svg', // PNG
    'assets/images/chicken_biryani.svg', // PNG
    'assets/images/chicken_saag.svg', // JPEG
    'assets/images/lamb_madras.svg', // JPEG
    'assets/images/manchurian.svg', // JPEG
    'assets/images/samosa.svg', // JPEG
  };

  /// Dish name (normalised) -> bundled asset. Used when the item's own
  /// imageUrl is a remote URL, is empty, or points at a missing file.
  /// Keys are matched with [assetForDish] after normalising the name.
  static const Map<String, String> _dishAssetMap = {
    'butter chicken': 'assets/images/butter_chicken.svg',
    'paneer tikka': 'assets/images/paneer_tikka.svg',
    'palak paneer': 'assets/images/paneer_tikka.svg',
    'samosa': 'assets/images/samosa.svg',
    'veg samosa': 'assets/images/samosa.svg',
    'veg manchurian': 'assets/images/manchurian.svg',
    'manchurian': 'assets/images/manchurian.svg',
    'chicken saag': 'assets/images/chicken_saag.svg',
    'lamb madras': 'assets/images/lamb_madras.svg',
    'goat vindaloo': 'assets/images/lamb_madras.svg',
    'prawn masala': 'assets/images/lamb_madras.svg',
    'chicken biryani': 'assets/images/chicken_biryani.svg',
    'veg biryani': 'assets/images/veg_biryani.svg',
    'meat biryani': 'assets/images/meat_biryani.svg',
    'biryani': 'assets/images/veg_biryani.svg',
    'plain naan': 'assets/images/plain_naan.svg',
    'butter naan': 'assets/images/butter_naan.svg',
    'garlic naan': 'assets/images/garlic_naan.svg',
    'cheese naan': 'assets/images/cheese_naan.svg',
    'naan': 'assets/images/naan.svg',
    'steam rice': 'assets/images/steam_rice.svg',
    'coconut rice': 'assets/images/coconut_rice.svg',
    'lemon rice': 'assets/images/lemon_rice.svg',
    'veg pulao': 'assets/images/veg_pulao.svg',
    'aloo puri': 'assets/images/aloopuri.svg',
    'gulab jamun': 'assets/images/real/dessert.jpg',
  };

  /// Lower-case, strip punctuation and trailing numbers
  /// (so 'Veg  Samosa 333' matches 'veg samosa').
  static String _normalizeName(String name) {
    final String cleaned =
        name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), ' ');
    final List<String> words = cleaned
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .where((word) => int.tryParse(word) == null)
        .toList();
    return words.join(' ');
  }

  /// Bundled asset for a dish name, or null if there is no mapped asset.
  static String? assetForDish(String dishName) {
    final String normalized = _normalizeName(dishName);
    if (_dishAssetMap.containsKey(normalized)) {
      return _dishAssetMap[normalized];
    }
    // Partial match: 'Chicken Saag Curry' should still find 'chicken saag'.
    for (final MapEntry<String, String> entry in _dishAssetMap.entries) {
      if (normalized.contains(entry.key) || entry.key.contains(normalized)) {
        return entry.value;
      }
    }
    return null;
  }

  /// Resolve [imageUrl] to a bundled asset path that is safe to load.
  /// Returns null only when there is no usable local asset at all, in
  /// which case the caller should use the gradient fallback.
  static String? resolveLocalAsset(String imageUrl, String dishName) {
    final String url = imageUrl.trim();
    if (url.startsWith('assets/')) {
      if (_knownAssets.contains(url)) {
        return url;
      }
      return assetForDish(dishName);
    }
    if (url.isEmpty) {
      return assetForDish(dishName);
    }
    // Remote URL: no local asset is guaranteed, but the name map gives
    // the fallback to use if the network image fails.
    return assetForDish(dishName);
  }

  /// True when this item can be displayed: either a bundled/mapped asset
  /// exists, or the gradient fallback can be shown (any non-empty name).
  static bool canDisplay(String imageUrl, String dishName) {
    return resolveLocalAsset(imageUrl, dishName) != null ||
        dishName.trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final String url = imageUrl.trim();

    // 1. If the item's own imageUrl is a bundled asset that exists, use it.
    if (url.startsWith('assets/') && _knownAssets.contains(url)) {
      return _buildAssetWidget(url);
    }

    // 2. Always prefer the local food SVG matched by dish name. This is the
    //    key fix for Firestore offers: even when imageUrl is empty or points
    //    at a missing/remote file, the local SVG shows immediately and the
    //    user never sees a blank pale area or broken-image icon.
    final String? localAsset = assetForDish(dishName);
    if (localAsset != null && _knownAssets.contains(localAsset)) {
      return _buildAssetWidget(localAsset);
    }

    // 3. If there is still no local match but the URL is remote, try the
    //    network image with a warm gradient as the loading + error fallback.
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return _buildGradientFallback();
        },
        errorBuilder: (context, error, stackTrace) =>
            _buildGradientFallback(),
      );
    }

    // 4. Final fallback for anything else (empty / unknown local path).
    return _buildGradientFallback();
  }

  Widget _buildAssetWidget(String asset) {
    // Raster files mislabeled as .svg must go through Image.asset.
    if (asset.endsWith('.svg') && !_rasterAssets.contains(asset)) {
      return SizedBox(
        width: width,
        height: height,
        child: SvgPicture.asset(
          asset,
          fit: fit,
          // Safety net: if an SVG ever fails to parse, show the warm
          // gradient instead of a blank area.
          errorBuilder: (context, error, stackTrace) =>
              _buildGradientFallback(),
        ),
      );
    }
    return Image.asset(
      asset,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stackTrace) =>
          _buildGradientFallback(),
    );
  }

  Widget _buildGradientFallback() {
    return Container(
      width: width,
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            DesignTokens.primaryOrange,
            DesignTokens.primaryRed,
          ],
        ),
      ),
      child: const Center(
        child: Icon(
          Icons.restaurant_menu,
          size: 40,
          color: DesignTokens.neutralWhite,
        ),
      ),
    );
  }
}
