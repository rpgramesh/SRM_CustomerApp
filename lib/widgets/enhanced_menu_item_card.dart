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
            imageUrl: widget.item.imageUrl,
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
      children: [
        Flexible(
          child: Text(
          'A\$${widget.item.price.toStringAsFixed(2)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: DesignTokens.primaryOrange,
          ),
          ),
        ),
        const SizedBox(width: 6),
        _buildAddToCartButton(context),
      ],
    );
  }

  Widget _buildAddToCartButton(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, child) {
        final quantity = cart.items[widget.item.id]?.quantity ?? 0;

        return AnimatedSwitcher(
          duration: DesignTokens.durationFast,
          child: quantity == 0
              ? SizedBox(
                  key: const ValueKey('add'),
                  height: 40,
                  child: ElevatedButton(
                    onPressed: () => cart.addItem(widget.item),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: DesignTokens.primaryOrange,
                      foregroundColor: DesignTokens.neutralWhite,
                      padding: const EdgeInsets.symmetric(
                        horizontal: DesignTokens.space16,
                        vertical: DesignTokens.space8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(DesignTokens.radiusLarge),
                      ),
                      elevation: DesignTokens.elevationSmall,
                      minimumSize: const Size(58, 40),
                    ),
                    child: const Text(
                      'Add',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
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
      width: 76,
      height: 40,
      decoration: BoxDecoration(
        color: DesignTokens.primaryOrange,
        borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildQuantityButton(
            icon: Icons.remove,
            onPressed: () => cart.decreaseQuantity(widget.item.id),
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
            onPressed: () => cart.addItem(widget.item),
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
          width: 28,
          height: 40,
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
