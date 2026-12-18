import 'package:flutter/material.dart';
import '../models/cart_item.dart';
import 'dish_image.dart';

/// Compact cart item row, same structure as My Orders / Reorder:
/// tiny image, quantity x name, Food - price each, amount right,
/// compact pill stepper. No big card.
class EnhancedCartItemCard extends StatelessWidget {
  final CartItem cartItem;
  final Function(int) onQuantityChanged;
  final VoidCallback onRemove;

  const EnhancedCartItemCard({
    super.key,
    required this.cartItem,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final totalPrice = cartItem.price * cartItem.quantity;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE3D5B8)),
      ),
      child: Row(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: DishImage(
            imageUrl: cartItem.imageUrl,
            dishName: cartItem.name,
            width: 36,
            height: 36,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${cartItem.quantity} × ${cartItem.title}',
                style: const TextStyle(fontSize: 14, color: Color(0xFF211B18)),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            Text('Food · A\$${cartItem.price.toStringAsFixed(2)} each',
                style: const TextStyle(fontSize: 12, color: Color(0xFF817772))),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('A\$${totalPrice.toStringAsFixed(2)}',
              style: const TextStyle(fontSize: 13, color: Color(0xFF817772))),
          const SizedBox(height: 4),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF7F3EF),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFE3D5B8)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                icon: Icon(
                    cartItem.quantity == 1
                        ? Icons.delete_outline
                        : Icons.remove,
                    size: 16,
                    color: cartItem.quantity == 1 ? Colors.red : null),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
                onPressed: () => cartItem.quantity == 1
                    ? onRemove()
                    : onQuantityChanged(cartItem.quantity - 1),
              ),
              Text('${cartItem.quantity}',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              IconButton(
                icon: const Icon(Icons.add, size: 16),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
                onPressed: () => onQuantityChanged(cartItem.quantity + 1),
              ),
            ]),
          ),
        ]),
      ]),
    );
  }
}
