import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/cart_item.dart';
import '../models/menu_item.dart';

class CartProvider with ChangeNotifier {
  String _mode = 'delivery';
  final Map<String, Map<String, CartItem>> _carts = {
    'delivery': <String, CartItem>{},
    'reserve': <String, CartItem>{},
  };
  Map<String, CartItem> get _items => _carts[_mode]!;
  String get mode => _mode;
  void setMode(String mode) {
    if (_mode == mode || !_carts.containsKey(mode)) return;
    _mode = mode;
    notifyListeners();
  }
  int countFor(String mode) => (_carts[mode]?.values ?? const <CartItem>[]).fold(0, (sum, i) => sum + i.quantity);
  Future<void> _writeQueue = Future<void>.value();
  String? _userId;
  int _userChangeGeneration = 0;
  bool _isLoadingUserCart = false;

  Map<String, CartItem> get items => {..._items};
  bool get isRestoringSavedCart => _isLoadingUserCart;

  int get itemCount => _items.values.fold(0, (sum, i) => sum + i.quantity);

  int get totalItems {
    int total = 0;
    _items.forEach((key, cartItem) {
      total += cartItem.quantity;
    });
    return total;
  }

  double get totalAmount {
    double total = 0.0;
    _items.forEach((key, cartItem) {
      total += cartItem.price * cartItem.quantity;
    });
    return total;
  }

  void setUserId(String? userId) {
    if (_userId == userId) return;

    final keepGuest = _userId == null && userId != null;
    _userId = userId;
    final generation = ++_userChangeGeneration;
    if (!keepGuest) {
      _carts['delivery']!.clear();
      _carts['reserve']!.clear();
    }

    if (userId == null) {
      _isLoadingUserCart = false;
      notifyListeners();
      return;
    }

    _isLoadingUserCart = true;
    notifyListeners();
    unawaited(_loadUserCart(userId, generation));
  }

  Future<void> _loadUserCart(String userId, int generation) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      if (_userId != userId || generation != _userChangeGeneration) return;

      final savedItems = <String, CartItem>{};
      final data = snapshot.data();
      final rawItems = data?['deliveryCartItems'] ?? data?['cartItems'];
      if (rawItems is List) {
        for (final rawItem in rawItems) {
          if (rawItem is! Map) continue;
          try {
            final item = CartItem.fromJson(
              Map<String, dynamic>.from(rawItem),
            );
            if (item.id.isNotEmpty && item.quantity > 0) {
              savedItems[item.id] = item;
            }
          } catch (error) {
            debugPrint('Skipping invalid saved cart item: $error');
          }
        }
      }

      for (final entry in _items.entries) {
        final savedItem = savedItems[entry.key];
        final localItem = entry.value;
        savedItems[entry.key] = savedItem == null
            ? localItem
            : CartItem(
                id: localItem.id,
                name: localItem.name,
                price: localItem.price,
                quantity: savedItem.quantity + localItem.quantity,
                imageUrl: localItem.imageUrl,
              );
      }

      _carts['delivery']!
        ..clear()
        ..addAll(savedItems);
      final rawReserve = data?['reserveCartItems'];
      if (rawReserve is List) {
        final reserveItems = <String, CartItem>{};
        for (final rawItem in rawReserve) {
          if (rawItem is! Map) continue;
          try {
            final item = CartItem.fromJson(Map<String, dynamic>.from(rawItem));
            if (item.id.isNotEmpty && item.quantity > 0) reserveItems[item.id] = item;
          } catch (_) {}
        }
        _carts['reserve']!
          ..clear()
          ..addAll(reserveItems);
      }
      _isLoadingUserCart = false;
      notifyListeners();
      _persistCart();
    } on FirebaseException catch (error) {
      if (_userId != userId || generation != _userChangeGeneration) return;
      _isLoadingUserCart = false;
      notifyListeners();
      debugPrint(
        'Could not restore cart for user $userId '
        '(${error.code}): ${error.message}',
      );
    } catch (error) {
      if (_userId != userId || generation != _userChangeGeneration) return;
      _isLoadingUserCart = false;
      notifyListeners();
      debugPrint('Could not restore cart for user $userId: $error');
    }
  }

  void _changed() {
    notifyListeners();
    _persistCart();
  }

  void _persistCart() {
    final userId = _userId;
    if (userId == null || _isLoadingUserCart) return;

    final deliveryItems = _carts['delivery']!.values.map((item) => item.toJson()).toList();
    final reserveItems = _carts['reserve']!.values.map((item) => item.toJson()).toList();
    _writeQueue = _writeQueue.then((_) async {
      if (_userId != userId) return;
      await FirebaseFirestore.instance.collection('users').doc(userId).set({
        'deliveryCartItems': deliveryItems,
        'reserveCartItems': reserveItems,
        'cartItems': deliveryItems,
        'cartUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }).catchError((Object error, StackTrace stackTrace) {
      debugPrint('Could not save cart for user $userId: $error');
    });
  }

  void addItem(MenuItem menuItem) {
    if (_items.containsKey(menuItem.id)) {
      _items.update(
        menuItem.id,
        (existingCartItem) => CartItem(
          id: menuItem.id,
          name: existingCartItem.name,
          price: existingCartItem.price,
          quantity: existingCartItem.quantity + 1,
          imageUrl: existingCartItem.imageUrl,
        ),
      );
    } else {
      _items.putIfAbsent(
        menuItem.id,
        () => CartItem(
          id: menuItem.id,
          name: menuItem.name,
          price: menuItem.price,
          quantity: 1,
          imageUrl: menuItem.imageUrl,
        ),
      );
    }
    _changed();
  }

  void removeItem(String menuItemId) {
    final itemKey = _resolveItemKey(menuItemId);
    if (itemKey == null) return;

    _items.remove(itemKey);
    _changed();
  }

  void decreaseQuantity(String menuItemId) {
    final itemKey = _resolveItemKey(menuItemId);
    if (itemKey == null) return;

    if (_items[itemKey]!.quantity > 1) {
      _items.update(
        itemKey,
        (existingCartItem) => CartItem(
          id: existingCartItem.id,
          name: existingCartItem.name,
          price: existingCartItem.price,
          quantity: existingCartItem.quantity - 1,
          imageUrl: existingCartItem.imageUrl,
        ),
      );
    } else {
      _items.remove(itemKey);
    }
    _changed();
  }

  void updateQuantity(String itemId, int quantity) {
    if (quantity <= 0) {
      removeItem(itemId);
      return;
    }

    final itemKey = _resolveItemKey(itemId);
    if (itemKey != null) {
      _items.update(
        itemKey,
        (existingCartItem) => CartItem(
          id: existingCartItem.id,
          name: existingCartItem.name,
          price: existingCartItem.price,
          quantity: quantity,
          imageUrl: existingCartItem.imageUrl,
        ),
      );
      _changed();
    }
  }

  String? _resolveItemKey(String id) {
    if (_items.containsKey(id)) return id;

    for (final entry in _items.entries) {
      if (entry.value.id == id) return entry.key;
    }

    return null;
  }

  void clear() {
    _items.clear();
    _changed();
  }
}
