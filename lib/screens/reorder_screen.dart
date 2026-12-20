import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/menu_item.dart';
import '../providers/cart_provider.dart';
import '../widgets/widgets_1/customNavBar.dart';
import '../widgets/premium_header_bar.dart';
import '../widgets/dish_image.dart';
import '../theme/responsive_layout.dart';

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
      body: DesktopContent(child: uid == null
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
                    final status = (data['status'] ?? 'completed').toString();
                    final created = data['createdAt'] is Timestamp
                        ? (data['createdAt'] as Timestamp).toDate() : null;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      decoration: BoxDecoration(color: Colors.white,
                          border: Border.all(color: const Color(0xFFE3D5B8)),
                          borderRadius: BorderRadius.circular(18)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Expanded(child: Text('🧾 Order #${visibleDocs[i].id.substring(0, 8)}',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF211B18)))),
                          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: const Color(0xFF27834A).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20)),
                            child: Text(status.toUpperCase(),
                                style: const TextStyle(color: Color(0xFF27834A), fontSize: 12, fontWeight: FontWeight.w700))),
                        ]),
                        if (created != null) ...[
                          const SizedBox(height: 8),
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.calendar_month, size: 16, color: Color(0xFF173D2A)),
                            const SizedBox(width: 5),
                            Text('${created.year}-${created.month.toString().padLeft(2, '0')}-${created.day.toString().padLeft(2, '0')}',
                                style: const TextStyle(color: Color(0xFF817772), fontSize: 13, fontWeight: FontWeight.w600)),
                          ]),
                        ],
                        const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider(height: 1)),
                        for (var idx = 0; idx < items.length; idx++)
                          if (items[idx] is Map)
                            Builder(builder: (context) { final raw = items[idx] as Map; final key = '${visibleDocs[i].id}_$idx'; final qty = _quantity(key, (raw['quantity'] as num?)?.toInt() ?? 1); return
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(children: [
                                ClipRRect(borderRadius: BorderRadius.circular(8),
                                  child: DishImage(
                                    imageUrl: raw['imageUrl']?.toString() ?? '',
                                    dishName: raw['name']?.toString() ?? 'Item',
                                    width: 36, height: 36)),
                                const SizedBox(width: 10),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('$qty × ${raw['name']?.toString() ?? 'Item'}',
                                      style: const TextStyle(fontSize: 14, color: Color(0xFF211B18))),
                                  Text('Food · A\$${((raw['price'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)} each',
                                      style: const TextStyle(color: Color(0xFF817772), fontSize: 12)),
                                ])),
                                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                  Text('A\$${(((raw['price'] as num?)?.toDouble() ?? 0) * qty).toStringAsFixed(2)}',
                                      style: const TextStyle(fontSize: 13, color: Color(0xFF817772))),
                                  const SizedBox(height: 4),
                                  Container(
                                    decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE3D5B8)),
                                        borderRadius: BorderRadius.circular(999)),
                                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                                      IconButton(icon: const Icon(Icons.remove, size: 16),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
                                          onPressed: qty > 0 ? () => setState(() => _qty[key] = qty - 1) : null),
                                      Text('$qty', style: const TextStyle(fontWeight: FontWeight.w800)),
                                      IconButton(icon: const Icon(Icons.add, size: 16),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(minWidth: 30, minHeight: 28),
                                          onPressed: () => setState(() => _qty[key] = qty + 1)),
                                    ]),
                                  ),
                                ]),
                              ]),
                            ); }),
                        const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Divider(height: 1)),
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text('Total', style: TextStyle(color: Color(0xFF817772), fontSize: 13, fontWeight: FontWeight.w600)),
                            Text('A\$${total.toStringAsFixed(2)}',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
                          ]),
                          FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A),
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
                            onPressed: () {
                              final cart = context.read<CartProvider>();
                              cart.setMode('delivery'); // internal Pickup cart mode
                              for (var idx = 0; idx < items.length; idx++) {
                                final raw = items[idx];
                                if (raw is! Map) continue;
                                final qty = _quantity('${visibleDocs[i].id}_$idx', (raw['quantity'] as num?)?.toInt() ?? 1);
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
              })),
    );
  }
}
