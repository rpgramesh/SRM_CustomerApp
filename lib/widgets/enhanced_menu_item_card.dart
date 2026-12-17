import 'package:flutter/material.dart';
import 'package:restaurant_app/models/menu_item.dart';
import 'package:restaurant_app/theme/design_tokens.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/providers/favorites_provider.dart';
import 'package:provider/provider.dart';
import 'package:restaurant_app/widgets/dish_image.dart';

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
                borderRadius:
                    BorderRadius.circular(DesignTokens.radiusXLarge),
                boxShadow: [
                  BoxShadow(
                    color: DesignTokens.neutralGrey900.withValues(alpha: 0.08),
                    blurRadius: DesignTokens.elevationMedium,
                    offset: const Offset(0, 2),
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
        return 'assets/images/real/dessert.jpg';
      case 'Snacks':
        return 'assets/images/samosa.svg';
      case 'Jumbo Packs':
        return item.isVegetarian
            ? 'assets/images/veg_biryani.svg'
            : 'assets/images/butter_chicken.svg';
      case 'Bulk Packs':
        return item.isVegetarian
            ? 'assets/images/paneer_tikka.svg'
            : 'assets/images/lamb_madras.svg';
      case 'Tiffin Curries':
      case 'Tiffin Packs':
        return item.isVegetarian
            ? 'assets/images/paneer_tikka.svg'
            : 'assets/images/butter_chicken.svg';
      default:
        return '';
    }
  }

  Widget _buildFavoriteButton() {
    return Consumer<FavoritesProvider>(
      builder: (context, favoritesProvider, child) {
        final isFavorite = favoritesProvider.isFavorite(widget.item.id);

        return GestureDetector(
          onTap: () => favoritesProvider.toggleFavorite(widget.item),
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
                    onPressed: () => widget.item.hasVariants
                        ? _showVariantPicker(context, cart)
                        : cart.addItem(widget.item),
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
      key: const ValueKey('stepper'),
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
            onPressed: () => widget.item.hasVariants
                ? _showVariantPicker(context, cart)
                : cart.addItem(widget.item),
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
