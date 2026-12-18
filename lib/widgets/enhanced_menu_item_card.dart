import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:restaurant_app/models/menu_item.dart';
import 'package:restaurant_app/theme/design_tokens.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/providers/favorites_provider.dart';
import 'package:provider/provider.dart';
import 'package:restaurant_app/widgets/dish_image.dart';


/// Targets in the Home header that favourite / add animations fly to.
/// Home assigns these keys to its top heart and cart icons.
class FlyTargets {
  static final GlobalKey favoriteKey = GlobalKey();
  static final GlobalKey cartKey = GlobalKey();
}

Offset? _centerOf(GlobalKey key) {
  final box = key.currentContext?.findRenderObject() as RenderBox?;
  if (box == null || !box.hasSize) return null;
  return box.localToGlobal(box.size.center(Offset.zero));
}

class EnhancedMenuItemCard extends StatefulWidget {
  final MenuItem item;
  final VoidCallback? onTap;

  const EnhancedMenuItemCard({
    super.key,
    required this.item,
    this.onTap,
  });

  @override
  State<EnhancedMenuItemCard> createState() => _EnhancedMenuItemCardState();
}

class _EnhancedMenuItemCardState extends State<EnhancedMenuItemCard>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  final GlobalKey _favoriteButtonKey = GlobalKey();
  final GlobalKey _addButtonKey = GlobalKey();
  final GlobalKey _stepperKey = GlobalKey();
  bool _favoriteFlying = false;
  bool _cartFlying = false;

  /// Fly [icon] from [sourceKey] to the header [targetKey], then run
  /// [onArrive] so the count increases when the icon lands.
  void _flyTo({
    required GlobalKey sourceKey,
    required GlobalKey targetKey,
    required IconData icon,
    required Color color,
    required VoidCallback onArrive,
  }) {
    final source = _centerOf(sourceKey);
    if (source == null) {
      onArrive();
      return;
    }
    // Pages like Favorites use PremiumHeaderBar, not Home header, so the
    // target key may not be in tree. Fly to the header icon position
    // at top-right instead: cart is left of heart in both headers.
    final size = MediaQuery.of(context).size;
    final target = _centerOf(targetKey) ??
        Offset(size.width - (targetKey == FlyTargets.cartKey ? 118 : 72), 52);
    final overlay = Overlay.of(context);
    final controller = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 650));
    late OverlayEntry entry;
    entry = OverlayEntry(builder: (context) {
      return AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(controller.value);
          final pos = Offset.lerp(source, target, t)! +
              Offset(0, -70 * math.sin(math.pi * t));
          final scale = 1.25 - 0.65 * t;
          return Positioned(
            left: pos.dx - 14,
            top: pos.dy - 14,
            child: IgnorePointer(
              child: Transform.scale(
                scale: scale,
                child: Container(
                  width: 28, height: 28,
                  decoration: BoxDecoration(
                    color: color, shape: BoxShape.circle,
                    boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3))],
                  ),
                  child: Icon(icon, size: 16, color: Colors.white),
                ),
              ),
            ),
          );
        },
      );
    });
    overlay.insert(entry);
    controller.forward().whenComplete(() {
      entry.remove();
      controller.dispose();
      if (mounted) onArrive();
    });
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: DesignTokens.durationFast,
      vsync: this,
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.97,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    _controller.forward();
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: GestureDetector(
            onTapDown: _handleTapDown,
            onTapUp: _handleTapUp,
            onTapCancel: _handleTapCancel,
            onTap: widget.onTap,
            child: Container(
              margin: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: DesignTokens.neutralWhite,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE4D5B7)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF173D2A).withValues(alpha: 0.12),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildImageSection(),
                  _buildContentSection(context),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Food image on top, no text inside it. Only the favourite
  // heart icon floats over the corner.
  Widget _buildImageSection() {
    return Stack(
      children: [
        SizedBox(
          height: 120,
          width: double.infinity,
          child: DishImage(
            imageUrl: widget.item.imageUrl.isNotEmpty
                ? widget.item.imageUrl
                : _categoryImage(widget.item),
            dishName: widget.item.name,
            width: double.infinity,
            height: 120,
          ),
        ),
        Positioned(
          top: DesignTokens.space8,
          right: DesignTokens.space8,
          child: _buildFavoriteButton(),
        ),
      ],
    );
  }

  // Most Truganina site items have no photo. Use a bundled category
  // image so every card still shows food, never a blank placeholder.
  String _categoryImage(MenuItem item) {
    switch (item.category) {
      case 'Sweets':
        return 'assets/images/category_sweets.jpg';
      case 'Snacks':
        return 'assets/images/category_snacks.jpg';
      case 'Jumbo Packs':
      case 'Bulk Packs':
        return 'assets/images/category_catering.jpg';
      case 'Tiffin Curries':
      case 'Tiffin Packs':
        return 'assets/images/category_tiffin.jpg';
      default:
        return '';
    }
  }

  Widget _buildFavoriteButton() {
    return Consumer<FavoritesProvider>(
      builder: (context, favoritesProvider, child) {
        final isFavorite = favoritesProvider.isFavorite(widget.item.id);

        return GestureDetector(
          key: _favoriteButtonKey,
          onTap: () {
            if (isFavorite) {
              favoritesProvider.toggleFavorite(widget.item);
            } else if (!_favoriteFlying) {
              _favoriteFlying = true;
              _flyTo(
                sourceKey: _favoriteButtonKey,
                targetKey: FlyTargets.favoriteKey,
                icon: Icons.favorite,
                color: DesignTokens.primaryRed,
                onArrive: () {
                  _favoriteFlying = false;
                  favoritesProvider.toggleFavorite(widget.item);
                },
              );
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.all(DesignTokens.space6),
            decoration: BoxDecoration(
              color: isFavorite
                  ? DesignTokens.primaryRed
                  : DesignTokens.neutralWhite.withValues(alpha: 0.9),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: DesignTokens.neutralBlack.withValues(alpha: 0.15),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              isFavorite ? Icons.favorite : Icons.favorite_border,
              size: 16,
              color: isFavorite
                  ? DesignTokens.neutralWhite
                  : DesignTokens.neutralGrey600,
            ),
          ),
        );
      },
    );
  }

  Widget _buildContentSection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildTitleRow(),
          const SizedBox(height: 4),
          _buildDescription(),
          const SizedBox(height: 8),
          _buildActionsRow(context),
        ],
      ),
    );
  }

  // Veg (green) or non-veg (red) dot next to the dish name.
  Widget _buildTitleRow() {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: widget.item.isVegetarian
                  ? DesignTokens.vegetarianGreen
                  : DesignTokens.primaryRed,
              width: 1.5,
            ),
          ),
          child: Center(
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.item.isVegetarian
                    ? DesignTokens.vegetarianGreen
                    : DesignTokens.primaryRed,
              ),
            ),
          ),
        ),
        const SizedBox(width: DesignTokens.space6),
        Expanded(
          child: Text(
            widget.item.name,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: DesignTokens.neutralGrey900,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // Single-line grey description.
  Widget _buildDescription() {
    return Text(
      widget.item.description,
      style: const TextStyle(
        fontSize: 13,
        color: DesignTokens.neutralGrey500,
        height: 1.3,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  // Price on the left, big Add button (min 44px) on the right.
  Widget _buildActionsRow(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
          widget.item.hasVariants
              ? 'A\$${widget.item.variants.first.price.toStringAsFixed(2)} - A\$${widget.item.variants.last.price.toStringAsFixed(2)}'
              : 'A\$${widget.item.price.toStringAsFixed(2)}',
          maxLines: 1,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: DesignTokens.primaryOrange,
          ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        _buildAddToCartButton(context),
      ],
    );
  }

  int _variantQuantity(CartProvider cart) {
    var total = cart.items[widget.item.id]?.quantity ?? 0;
    for (final variant in widget.item.variants) {
      total += cart.items['${widget.item.id}_${variant.label}']?.quantity ?? 0;
    }
    return total;
  }

  void _showVariantPicker(BuildContext context, CartProvider cart) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.item.name,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text('Choose size',
                    style: TextStyle(color: Color(0xFF8A7A72))),
                const SizedBox(height: 12),
                for (final variant in widget.item.variants)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(variant.label,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: Text(
                        'A\$${variant.price.toStringAsFixed(2)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFFF4F1A))),
                    onTap: () {
                      cart.addItem(widget.item.withVariant(variant));
                      Navigator.pop(sheetContext);
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAddToCartButton(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        final quantity = _variantQuantity(cart);

        return AnimatedSwitcher(
          duration: DesignTokens.durationFast,
          child: quantity == 0
              ? SizedBox(
                  key: const ValueKey('add'),
                  height: 36,
                  child: ElevatedButton(
                    key: _addButtonKey,
                    onPressed: () {
                      if (widget.item.hasVariants) {
                        _showVariantPicker(context, cart);
                      } else if (!_cartFlying) {
                        _cartFlying = true;
                        _flyTo(
                          sourceKey: _addButtonKey,
                          targetKey: FlyTargets.cartKey,
                          icon: Icons.add,
                          color: DesignTokens.primaryOrange,
                          onArrive: () {
                            _cartFlying = false;
                            cart.addItem(widget.item);
                          },
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DesignTokens.primaryOrange,
                      foregroundColor: DesignTokens.neutralWhite,
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                      elevation: DesignTokens.elevationSmall,
                      minimumSize: const Size(38, 38),
                    ),
                    child: const Icon(Icons.add, size: 22),
                  ),
                )
              : _buildQuantityControls(cart, quantity),
        );
      },
    );
  }

  // Quantity stepper appears in the same place as the Add button so the
  // card does not move or reflow when the user taps Add.
  Widget _buildQuantityControls(CartProvider cart, int quantity) {
    return Container(
      key: _stepperKey,
      width: 68,
      height: 36,
      decoration: BoxDecoration(
        color: DesignTokens.primaryOrange,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildQuantityButton(
            icon: Icons.remove,
            onPressed: () {
              if (widget.item.hasVariants) {
                for (final variant in widget.item.variants.reversed) {
                  final variantId = '${widget.item.id}_${variant.label}';
                  if ((cart.items[variantId]?.quantity ?? 0) > 0) {
                    cart.decreaseQuantity(variantId);
                    break;
                  }
                }
              } else {
                cart.decreaseQuantity(widget.item.id);
              }
            },
          ),
          Container(
            constraints: const BoxConstraints(minWidth: 20),
            alignment: Alignment.center,
            child: Text(
              quantity.toString(),
              style: const TextStyle(
                color: DesignTokens.neutralWhite,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
            ),
          ),
          _buildQuantityButton(
            icon: Icons.add,
            onPressed: () {
              if (widget.item.hasVariants) {
                _showVariantPicker(context, cart);
              } else if (!_cartFlying) {
                _cartFlying = true;
                _flyTo(
                  sourceKey: _stepperKey,
                  targetKey: FlyTargets.cartKey,
                  icon: Icons.add,
                  color: DesignTokens.primaryOrange,
                  onArrive: () {
                    _cartFlying = false;
                    cart.addItem(widget.item);
                  },
                );
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuantityButton({
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
        child: Container(
          width: 24,
          height: 36,
          alignment: Alignment.center,
          child: Icon(
            icon,
            color: DesignTokens.neutralWhite,
            size: 20,
          ),
        ),
      ),
    );
  }
}
