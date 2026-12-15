import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Shared in-app notifications + FCM token registration.
/// Push delivery itself needs a server/Cloud Functions sender (Blaze);
/// in-app notifications work from Firestore streams now.
class NotificationService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('notifications');

  Future<void> notifyAdmin({
    required String type,
    required String title,
    required String body,
    String? orderId,
    String? dedupeKey,
  }) async {
    try {
      final data = {
        'audience': 'admin',
        'userId': null,
        'type': type,
        'title': title,
        'body': body,
        'orderId': orderId,
        'readBy': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
      };
      if (dedupeKey != null) {
        await _col.doc(dedupeKey).set(data, SetOptions(merge: true));
      } else {
        await _col.add(data);
      }
    } catch (_) {}
  }

  Stream<List<QueryDocumentSnapshot<Map<String, dynamic>>>> customerStream(
      String userId) {
    return _col
        .where('audience', isEqualTo: 'customer')
        .snapshots()
        .map((s) => s.docs
            .where((d) =>
                d.data()['userId'] == null || d.data()['userId'] == userId)
            .toList()
          ..sort((a, b) => _date(b.data()).compareTo(_date(a.data()))));
  }

  Future<void> markRead(String docId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _col.doc(docId).update({
      'readBy': FieldValue.arrayUnion([uid]),
    });
  }

  Future<void> registerPushToken() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      final token = await messaging.getToken();
      if (token == null || token.isEmpty) return;
      await _db.collection('users').doc(user.uid).set({
        'fcmTokens': FieldValue.arrayUnion([token]),
        'pushPlatform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  static DateTime _date(Map<String, dynamic> d) {
    final v = d['createdAt'];
    return v is Timestamp ? v.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
  }
}
