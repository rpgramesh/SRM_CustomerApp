import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/loyalty_point.dart';

/// Delhi Nights Rewards: earn 1 point per A$1 of order subtotal.
/// 200 points = A$10 member money at checkout.
class LoyaltyService {
  static final LoyaltyService _instance = LoyaltyService._internal();
  factory LoyaltyService() => _instance;
  LoyaltyService._internal();

  static const int pointsPerReward = 200;
  static const double rewardValue = 10;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _points =>
      _firestore.collection('loyalty_points');
  CollectionReference<Map<String, dynamic>> get _userData =>
      _firestore.collection('user_loyalty_data');

  static int memberMoneyFor(int points) =>
      (points ~/ pointsPerReward) * rewardValue.toInt();

  static int pointsToNextReward(int points) =>
      pointsPerReward - (points % pointsPerReward);

  static String memberId(String uid) =>
      'DN${uid.substring(0, uid.length > 8 ? 8 : uid.length).toUpperCase()}';

  /// Publish this user's referral code so a friend (normal customer,
  /// not staff) can look it up. users/user_loyalty_data are own-read
  /// only in Firestore rules, so scanning them fails for friends.
  Future<void> ensureReferralCode({
    required String userId,
    String? name,
  }) async {
    final code = memberId(userId);
    await _firestore.collection('referral_codes').doc(code).set({
      'code': code,
      'referrerId': userId,
      'referrerName': (name == null || name.isEmpty) ? 'Friend' : name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<UserLoyaltyData> getUserLoyaltyData(String userId) async {
    final doc = await _userData.doc(userId).get();
    if (doc.exists && doc.data() != null) {
      return UserLoyaltyData.fromMap(doc.data()!);
    }
    final initial = UserLoyaltyData(
      userId: userId,
      totalPoints: 0,
      usedPoints: 0,
      availablePoints: 0,
      lastUpdated: DateTime.now(),
      redeemedRewards: [],
    );
    await _userData.doc(userId).set(initial.toMap());
    return initial;
  }

  Stream<UserLoyaltyData?> streamUserLoyaltyData(String userId) {
    return _userData.doc(userId).snapshots().map((doc) {
      final data = doc.data();
      return data == null ? null : UserLoyaltyData.fromMap(data);
    });
  }

  Future<List<LoyaltyPoint>> getUserLoyaltyHistory(String userId) async {
    final snapshot = await _points.where('userId', isEqualTo: userId).get();
    final history = snapshot.docs
        .map((doc) => LoyaltyPoint.fromMap({...doc.data(), 'id': doc.id}))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return history;
  }

  Future<int> awardForOrder({
    required String userId,
    required String orderId,
    required double subtotal,
  }) async {
    final points = subtotal.floor();
    if (points <= 0) return 0;
    final recordRef = _points.doc('${orderId}_earn');
    final userRef = _userData.doc(userId);
    return _firestore.runTransaction<int>((tx) async {
      final existing = await tx.get(recordRef);
      if (existing.exists) return 0;
      final userDoc = await tx.get(userRef);
      tx.set(recordRef, {
        'id': recordRef.id,
        'userId': userId,
        'points': points,
        'source': 'order',
        'orderId': orderId,
        'description': 'Earned from order',
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });
      if (userDoc.exists) {
        tx.update(userRef, {
          'totalPoints': FieldValue.increment(points),
          'availablePoints': FieldValue.increment(points),
          'lastUpdated': DateTime.now().millisecondsSinceEpoch,
        });
      } else {
        tx.set(userRef, {
          'userId': userId,
          'totalPoints': points,
          'usedPoints': 0,
          'availablePoints': points,
          'redeemedRewards': <String>[],
          'lastUpdated': DateTime.now().millisecondsSinceEpoch,
        });
      }
      return points;
    });
  }

  Future<int> awardBonus({
    required String userId,
    required String recordId,
    required int points,
    required String description,
  }) async {
    final recordRef = _points.doc(recordId);
    final userRef = _userData.doc(userId);
    return _firestore.runTransaction<int>((tx) async {
      final existing = await tx.get(recordRef);
      if (existing.exists) return 0;
      final userDoc = await tx.get(userRef);
      tx.set(recordRef, {
        'id': recordRef.id,
        'userId': userId,
        'points': points,
        'source': 'referral',
        'orderId': null,
        'description': description,
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });
      if (userDoc.exists) {
        tx.update(userRef, {
          'totalPoints': FieldValue.increment(points),
          'availablePoints': FieldValue.increment(points),
          'lastUpdated': DateTime.now().millisecondsSinceEpoch,
        });
      } else {
        tx.set(userRef, {
          'userId': userId,
          'totalPoints': points,
          'usedPoints': 0,
          'availablePoints': points,
          'redeemedRewards': <String>[],
          'lastUpdated': DateTime.now().millisecondsSinceEpoch,
        });
      }
      return points;
    });
  }

  Future<bool> redeemForOrder({
    required String userId,
    required String orderId,
  }) async {
    final recordRef = _points.doc('${orderId}_redeem');
    final userRef = _userData.doc(userId);
    return _firestore.runTransaction<bool>((tx) async {
      final existing = await tx.get(recordRef);
      if (existing.exists) return true;
      final userDoc = await tx.get(userRef);
      final available =
          (userDoc.data()?['availablePoints'] as num?)?.toInt() ?? 0;
      if (available < pointsPerReward) return false;
      tx.set(recordRef, {
        'id': recordRef.id,
        'userId': userId,
        'points': -pointsPerReward,
        'source': 'redemption',
        'orderId': orderId,
        'description': 'A\$10 member money',
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      });
      tx.update(userRef, {
        'usedPoints': FieldValue.increment(pointsPerReward),
        'availablePoints': FieldValue.increment(-pointsPerReward),
        'lastUpdated': DateTime.now().millisecondsSinceEpoch,
      });
      return true;
    });
  }
}
