import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/menu_item.dart';
import '../providers/cart_provider.dart';
import '../widgets/widgets_1/customNavBar.dart';
import '../widgets/premium_header_bar.dart';

class ReorderScreen extends StatefulWidget {
  const ReorderScreen({super.key});
  static const routeName = '/reorderScreen';
  @override
  State<ReorderScreen> createState() => _ReorderScreenState();
}

class _ReorderScreenState extends State<ReorderScreen> {
  final Map<String, int> _qty = {};
  String _query = '';
  int _quantity(String key, int original) => _qty[key] ?? original;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: PremiumHeaderBar(title: 'Reorder', onSearch: (v) => setState(() => _query = v.trim().toLowerCase())),
      bottomNavigationBar: const CustomNavBar(
          home: false, menu: false, offer: false, profile: true, more: false),
      body: uid == null
          ? const Center(child: Text('Sign in to see your previous orders'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance.collection('orders')
                  .where('userId', isEqualTo: uid).snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final docs = snap.data!.docs.where((d) =>
                    d.data()['paymentStatus'] == 'succeeded' ||
                    d.data()['paymentStatus'] == null).toList()
                  ..sort((a, b) {
                    final at = (a.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
                    final bt = (b.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
                    return bt.compareTo(at);
                  });
                final visibleDocs = docs.where((d) {
                  if (_query.isEmpty) return true;
                  final items = (d.data()['items'] as List?) ?? const [];
                  return items.any((it) => it is Map && (it['name']?.toString().toLowerCase().contains(_query) ?? false));
                }).toList();
                if (visibleDocs.isEmpty) {
                  return const Center(child: Text('No previous orders yet'));
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: visibleDocs.length,
                  itemBuilder: (context, i) {
                    final data = visibleDocs[i].data();
                    final items = (data['items'] as List?) ?? const [];
                    final total = (data['total'] as num?)?.toDouble() ??
                        (data['totalAmount'] as num?)?.toDouble() ?? 0;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                      decoration: BoxDecoration(color: Colors.white,
                          border: Border.all(color: const Color(0xFFE7C7BE), width: 1.5),
                          borderRadius: BorderRadius.circular(16)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Order #${docs[i].id.substring(0, 8)}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        for (var idx = 0; idx < items.length; idx++)
                          if (items[idx] is Map)
                            Builder(builder: (context) { final raw = items[idx] as Map; final key = '${docs[i].id}_$idx'; final qty = _quantity(key, (raw['quantity'] as num?)?.toInt() ?? 1); return
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: (raw['imageUrl']?.toString() ?? '').startsWith('http')
                                      ? Image.network(raw['imageUrl'].toString(), width: 64, height: 64, fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => const Icon(Icons.restaurant, size: 44))
                                      : (raw['imageUrl']?.toString() ?? '').isNotEmpty
                                          ? Image.asset(raw['imageUrl'].toString(), width: 64, height: 64, fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) => const Icon(Icons.restaurant, size: 44))
                                          : const Icon(Icons.restaurant, size: 44),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(raw['name']?.toString() ?? 'Item',
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                  Text('Food \u00b7 A\$${((raw['price'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} each',
                                      style: const TextStyle(color: Color(0xFF8A7A72))),
                                ])),
                                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text('A\$${(((raw['price'] as num?)?.toDouble() ?? 0) * qty).toStringAsFixed(2)}',
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 6),
                                  Container(
                                    decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE7C7BE)),
                                        borderRadius: BorderRadius.circular(10)),
                                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                                      IconButton(icon: const Icon(Icons.remove, size: 18),
                                          onPressed: qty > 0 ? () => setState(() => _qty[key] = qty - 1) : null),
                                      Text('$qty', style: const TextStyle(fontWeight: FontWeight.w800)),
                                      IconButton(icon: const Icon(Icons.add, size: 18),
                                          onPressed: () => setState(() => _qty[key] = qty + 1)),
                                    ]),
                                  ),
                                ]),
                              ]),
                            ); }),
                        const SizedBox(height: 8),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Text('A\$${total.toStringAsFixed(2)}',
                              style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFFFF4F1A))),
                          FilledButton(
                            onPressed: () {
                              final cart = context.read<CartProvider>();
                              cart.setMode('delivery');
                              for (var idx = 0; idx < items.length; idx++) {
                                final raw = items[idx];
                                if (raw is! Map) continue;
                                final qty = _quantity('${docs[i].id}_$idx', (raw['quantity'] as num?)?.toInt() ?? 1);
                                for (var q = 0; q < qty; q++) {
                                  cart.addItem(MenuItem(
                                    id: raw['id']?.toString() ?? raw['name'].toString(),
                                    name: raw['name']?.toString() ?? 'Item',
                                    description: '',
                                    price: (raw['price'] as num?)?.toDouble() ?? 0,
                                    imageUrl: raw['imageUrl']?.toString() ?? '',
                                    category: 'General',
                                  ));
                                }
                              }
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                                  content: Text('Added to Pickup cart')));
                            },
                            child: const Text('Reorder'),
                          ),
                        ]),
                      ]),
                    );
                  },
                );
              }),
    );
  }
}
