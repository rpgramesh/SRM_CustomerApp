import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'stripe_config_service.dart';

class SavedCard {
  final String id;
  final String brand;
  final String last4;
  final int expMonth;
  final int expYear;
  final bool isDefault;
  const SavedCard({required this.id, required this.brand, required this.last4,
      required this.expMonth, required this.expYear, required this.isDefault});
  String get label {
    final b = brand.isEmpty ? 'Card' : '${brand[0].toUpperCase()}${brand.substring(1)}';
    final mm = expMonth.toString().padLeft(2, '0');
    final yy = (expYear % 100).toString().padLeft(2, '0');
    return '$b \u2022\u2022\u2022\u2022 $last4 \u00b7 Expires $mm/$yy';
  }
  factory SavedCard.fromJson(Map<String, dynamic> j) => SavedCard(
        id: j['id']?.toString() ?? '',
        brand: j['brand']?.toString() ?? 'card',
        last4: j['last4']?.toString() ?? '',
        expMonth: (j['expMonth'] as num?)?.toInt() ?? 0,
        expYear: (j['expYear'] as num?)?.toInt() ?? 0,
        isDefault: j['isDefault'] == true,
      );
}

class SavedCardsService {
  static Future<Map<String, String>> authHeaders() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {'Content-Type': 'application/json'};
    final token = await user.getIdToken();
    return {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'};
  }

  static bool get isSignedIn => FirebaseAuth.instance.currentUser != null;
  static String get currentEmail => FirebaseAuth.instance.currentUser?.email?.trim() ?? '';

  static Future<List<SavedCard>> list() async {
    if (!isSignedIn) return [];
    final res = await http.get(Uri.parse('${StripeConfigService.baseUrl}/saved-cards'),
        headers: await authHeaders()).timeout(const Duration(seconds: 15));
    final data = json.decode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200) throw StateError(data['error']?.toString() ?? 'Could not load saved cards.');
    return ((data['cards'] as List?) ?? [])
        .map((e) => SavedCard.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  static Future<void> setDefault(String id) async {
    final res = await http.post(Uri.parse('${StripeConfigService.baseUrl}/saved-cards/default'),
        headers: await authHeaders(), body: json.encode({'paymentMethodId': id}))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      final data = json.decode(res.body) as Map<String, dynamic>;
      throw StateError(data['error']?.toString() ?? 'Could not set default card.');
    }
  }

  static Future<void> delete(String id) async {
    final res = await http.delete(Uri.parse('${StripeConfigService.baseUrl}/saved-cards/$id'),
        headers: await authHeaders()).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      final data = json.decode(res.body) as Map<String, dynamic>;
      throw StateError(data['error']?.toString() ?? 'Could not delete card.');
    }
  }
}
