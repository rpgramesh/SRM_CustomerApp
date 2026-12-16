import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'elements_payment_screen.dart';

/// Real gift cards from Firestore gift_cards collection.
class GiftCardsScreen extends StatefulWidget {
  const GiftCardsScreen({super.key});

  @override
  State<GiftCardsScreen> createState() => _GiftCardsScreenState();
}

class _GiftCardsScreenState extends State<GiftCardsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _codeController = TextEditingController();
  String _message = '';
  double _buyAmount = 25;
  bool _buying = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _addGiftCard() async {
    final user = context.read<AuthProvider>().user;
    final code = _codeController.text.trim().toUpperCase();
    if (user == null) {
      setState(() => _message = 'Sign in first to add a gift card.');
      return;
    }
    if (code.isEmpty) return;
    try {
      // Firestore rules are not filters: a query by code alone could return
      // a card owned by someone else, so it is denied for normal customers
      // (staff accounts mask this). Constrain the query to unclaimed cards
      // (ownerId == '') so it matches the gift_cards read rule exactly.
      final query = await FirebaseFirestore.instance
          .collection('gift_cards')
          .where('code', isEqualTo: code)
          .where('ownerId', isEqualTo: '')
          .limit(1)
          .get();
      if (query.docs.isEmpty) {
        // Maybe this account already claimed it.
        final mine = await FirebaseFirestore.instance
            .collection('gift_cards')
            .where('code', isEqualTo: code)
            .where('ownerId', isEqualTo: user.uid)
            .limit(1)
            .get();
        setState(() => _message = mine.docs.isEmpty
            ? 'Gift card code not found.'
            : 'This gift card is already in your account.');
        return;
      }
      final doc = query.docs.first;
      await doc.reference.update({'ownerId': user.uid});
      setState(() {
        _message = 'Gift card added to your account.';
        _codeController.clear();
      });
    } catch (e) {
      setState(() => _message = 'Could not add gift card: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: AppBar(
        title: const Text('Gift Cards'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'My Gift Cards'),
            Tab(text: 'Buy Gift Card'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          user == null
              ? const Center(child: Text('Sign in to view your gift cards.'))
              : _myCards(user.uid),
          _buyTab(),
        ],
      ),
    );
  }

  Widget _myCards(String uid) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('gift_cards')
          .where('ownerId', isEqualTo: uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Gift cards unavailable: ${snapshot.error}'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = snapshot.data!.docs;
        final total = docs.fold<double>(
          0,
          (sum, d) => sum + ((d.data()['balance'] as num?)?.toDouble() ?? 0),
        );
        return ListView(
          padding: const EdgeInsets.fromLTRB(16,10,16,12),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16,10,16,12),
              decoration: BoxDecoration(
                color: Colors.green.shade700,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Total Gift Card Balance',
                      style: TextStyle(color: Colors.white)),
                  const SizedBox(height: 8),
                  Text(
                    'A\$${total.toStringAsFixed(2)}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text('${docs.length} gift cards',
                      style: const TextStyle(color: Colors.white)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Add gift card code',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _addGiftCard,
                  child: const Text('Add'),
                ),
              ],
            ),
            if (_message.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_message),
              ),
            const SizedBox(height: 12),
            if (docs.isEmpty)
              const Text('No gift cards yet. Add a code above.')
            else
              for (final doc in docs) _card(doc.data()),
          ],
        );
      },
    );
  }

  Widget _card(Map<String, dynamic> data) {
    final balance = (data['balance'] as num?)?.toDouble() ?? 0;
    final code = data['code']?.toString() ?? '';
    final expiry = data['expiresAt'];
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  data['title']?.toString() ?? 'Delhi Nights Gift Card',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold),
                ),
                Chip(label: Text(balance > 0 ? 'Active' : 'Used')),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'A\$${balance.toStringAsFixed(2)}',
              style: TextStyle(
                color: Colors.green.shade700,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            if (expiry is Timestamp)
              Text(
                'Expires ${expiry.toDate().day}/${expiry.toDate().month}/${expiry.toDate().year}',
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: Text(code)),
                IconButton(
                  icon: const Icon(Icons.copy),
                  onPressed: () =>
                      Clipboard.setData(ClipboardData(text: code)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _buyGiftCard() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) {
      setState(() => _message = 'Sign in first to buy a gift card.');
      return;
    }
    setState(() => _buying = true);
    try {
      final result = await Navigator.push<Object?>(
        context,
        MaterialPageRoute(
          builder: (_) => ElementsPaymentScreen(
            fixedAmount: _buyAmount,
            fixedTitle: 'Gift Card A\$${_buyAmount.toStringAsFixed(0)}',
          ),
        ),
      );
      if (result == true || (result is Map && result['success'] == true)) {
        final paymentIntentId =
            result is Map ? result['paymentIntentId']?.toString() ?? '' : '';
        if (paymentIntentId.isEmpty) {
          if (mounted) {
            setState(() => _message =
                'Payment finished but no payment reference was returned. '
                'Do not pay again - contact Delhi Nights.');
          }
          return;
        }
        final code =
            'DN${DateTime.now().millisecondsSinceEpoch.toRadixString(36).toUpperCase()}';
        // Document ID = paymentIntentId: the same Stripe payment can create
        // only one gift card. A second attempt is an update, which the
        // gift_cards update rule does not allow for creating balance.
        // NOTE: this stops replay, not a fabricated paymentIntentId.
        // Before live money, creation must move to the payment server
        // after it verifies the PaymentIntent with Stripe (see README).
        await FirebaseFirestore.instance
            .collection('gift_cards')
            .doc(paymentIntentId)
            .set({
          'code': code,
          'title': 'Delhi Nights Gift Card',
          'balance': _buyAmount,
          'initialBalance': _buyAmount,
          'ownerId': user.uid,
          'source': 'buy',
          'paymentIntentId': paymentIntentId,
          'expiresAt': Timestamp.fromDate(
              DateTime.now().add(const Duration(days: 365))),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (!mounted) return;
        setState(() => _message = 'Gift card bought: $code');
        _tabController.animateTo(0);
      }
    } catch (e) {
      if (mounted) setState(() => _message = 'Buy gift card failed: $e');
    } finally {
      if (mounted) setState(() => _buying = false);
    }
  }

  Widget _buyTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16,10,16,12),
      children: [
        const Text(
          'Buy a gift card',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        const Text('Choose amount, pay securely with Stripe, '
            'gift card is added to your account.'),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          children: [
            for (final amount in [25.0, 50.0, 75.0, 100.0])
              ChoiceChip(
                label: Text('A\$${amount.toStringAsFixed(0)}'),
                selected: _buyAmount == amount,
                onSelected: (_) => setState(() => _buyAmount = amount),
              ),
          ],
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 54,
          child: ElevatedButton(
            onPressed: _buying ? null : _buyGiftCard,
            child: Text(
                'Buy A\$${_buyAmount.toStringAsFixed(0)} gift card'),
          ),
        ),
        if (_message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(_message),
          ),
      ],
    );
  }
}
