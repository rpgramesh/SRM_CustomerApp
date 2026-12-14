import 'package:flutter_test/flutter_test.dart';
import 'package:restaurant_app/models/menu_item.dart';
import 'package:restaurant_app/providers/cart_provider.dart';

void main() {
  group('CartProvider item identity', () {
    late CartProvider cart;
    late MenuItem menuItem;

    setUp(() {
      cart = CartProvider();
      menuItem = MenuItem(
        id: 'dish-1',
        name: 'Aloo Puri',
        description: 'Crispy puri with curry',
        price: 12.99,
        imageUrl: '',
        category: 'Main Course',
      );
    });

    tearDown(() => cart.dispose());

    test('removing the final row clears the cart total', () {
      cart.addItem(menuItem);

      final row = cart.items.values.single;
      expect(row.id, menuItem.id);
      expect(cart.totalAmount, 12.99);

      cart.removeItem(row.id);

      expect(cart.items, isEmpty);
      expect(cart.itemCount, 0);
      expect(cart.totalItems, 0);
      expect(cart.totalAmount, 0);
    });

    test('quantity updates using the cart row ID update the total', () {
      cart.addItem(menuItem);

      final row = cart.items.values.single;
      cart.updateQuantity(row.id, 2);

      expect(cart.items.values.single.quantity, 2);
      expect(cart.totalAmount, 25.98);
    });
  });
}
