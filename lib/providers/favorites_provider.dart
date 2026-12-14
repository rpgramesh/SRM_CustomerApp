import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/menu_item.dart';

class FavoritesProvider with ChangeNotifier {
  final Set<String> _favoriteIds = <String>{};
  final Map<String, MenuItem> _favoriteItems = <String, MenuItem>{};
  Future<void> _writeQueue = Future<void>.value();
  String? _userId;
  int _userChangeGeneration = 0;
  bool _isLoadingUserFavorites = false;
  bool _canPersist = false;

  Set<String> get favoriteIds => Set.unmodifiable(_favoriteIds);
  List<MenuItem> get favoriteItems => _favoriteItems.values.toList();
  bool get isRestoringSavedFavorites => _isLoadingUserFavorites;

  bool isFavorite(String itemId) {
    return _favoriteIds.contains(itemId);
  }

  Future<void> toggleFavorite(MenuItem item) async {
    if (_favoriteIds.contains(item.id)) {
      _favoriteIds.remove(item.id);
      _favoriteItems.remove(item.id);
    } else {
      _favoriteIds.add(item.id);
      _favoriteItems[item.id] = item;
    }

    notifyListeners();
    _persistFavorites();
  }

  void setUserId(String? userId) {
    if (_userId == userId) return;

    final guestItems = _userId == null && userId != null
        ? Map<String, MenuItem>.from(_favoriteItems)
        : <String, MenuItem>{};
    _userId = userId;
    final generation = ++_userChangeGeneration;
    _favoriteItems
      ..clear()
      ..addAll(guestItems);
    _favoriteIds
      ..clear()
      ..addAll(guestItems.keys);
    _canPersist = false;

    if (userId == null) {
      _isLoadingUserFavorites = false;
      notifyListeners();
      return;
    }

    _isLoadingUserFavorites = true;
    notifyListeners();
    unawaited(_loadUserFavorites(userId, generation));
  }

  Future<void> loadFavorites() async {
    final userId = _userId;
    if (userId == null) return;
    final generation = ++_userChangeGeneration;
    _isLoadingUserFavorites = true;
    await _loadUserFavorites(userId, generation);
  }

  Future<void> _loadUserFavorites(String userId, int generation) async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      if (_userId != userId || generation != _userChangeGeneration) return;

      final savedItems = <String, MenuItem>{};
      final rawItems = snapshot.data()?['favoriteItems'];
      if (rawItems is List) {
        for (final rawItem in rawItems) {
          if (rawItem is! Map) continue;
          try {
            final item = MenuItem.fromMap(
              rawItem['id']?.toString() ?? '',
              Map<String, dynamic>.from(rawItem),
            );
            if (item.id.isNotEmpty) savedItems[item.id] = item;
          } catch (error) {
            debugPrint('Skipping invalid saved favorite: $error');
          }
        }
      }

      savedItems.addAll(_favoriteItems);
      _favoriteItems
        ..clear()
        ..addAll(savedItems);
      _favoriteIds
        ..clear()
        ..addAll(savedItems.keys);
      _isLoadingUserFavorites = false;
      _canPersist = true;
      notifyListeners();
      _persistFavorites();
    } on FirebaseException catch (error) {
      if (_userId != userId || generation != _userChangeGeneration) return;
      _isLoadingUserFavorites = false;
      _canPersist = false;
      notifyListeners();
      debugPrint(
        'Could not restore favorites for user $userId '
        '(${error.code}): ${error.message}',
      );
    } catch (error) {
      if (_userId != userId || generation != _userChangeGeneration) return;
      _isLoadingUserFavorites = false;
      _canPersist = false;
      notifyListeners();
      debugPrint('Could not restore favorites for user $userId: $error');
    }
  }

  void _persistFavorites() {
    final userId = _userId;
    if (userId == null || _isLoadingUserFavorites || !_canPersist) return;

    final savedItems =
        _favoriteItems.values.map((item) => item.toJson()).toList();
    _writeQueue = _writeQueue.then((_) async {
      if (_userId != userId) return;
      await FirebaseFirestore.instance.collection('users').doc(userId).set({
        'favoriteItems': savedItems,
        'favoritesUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }).catchError((Object error, StackTrace stackTrace) {
      debugPrint('Could not save favorites for user $userId: $error');
    });
  }

  void clearFavorites() {
    _favoriteIds.clear();
    _favoriteItems.clear();
    notifyListeners();
    _persistFavorites();
  }

  int get favoriteCount => _favoriteIds.length;
}
