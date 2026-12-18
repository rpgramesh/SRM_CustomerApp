import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../services/saved_cards_service.dart';
import '../web/stripe_elements_stub.dart'
    if (dart.library.html) '../web/stripe_elements_widget.dart';
import '../widgets/premium_header_bar.dart';
import '../widgets/widgets_1/customNavBar.dart';

class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});
  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  List<SavedCard> _cards = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _cards = await SavedCardsService.list();
    } catch (e) {
      _error = e.toString().replaceFirst('Bad state: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _addCard() async {
    final user = context.read<AuthProvider>().user;
    Future<void> Function()? submit;
    var processing = false;
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(builder: (ctx) => Scaffold(
        backgroundColor: const Color(0xFFF7F3EF),
        appBar: AppBar(backgroundColor: const Color(0xFF173D2A),
            foregroundColor: Colors.white, title: const Text('Add card')),
        body: StatefulBuilder(builder: (ctx, setLocal) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Card is stored securely by Stripe. '
                'Card number is never stored in this app.',
                style: TextStyle(color: Color(0xFF5F6F66))),
            const SizedBox(height: 16),
            if (kIsWeb)
              StripeElementsWidget(
                amountCents: 0, currency: 'aud', setupOnly: true,
                customerEmail: user?.email ?? '',
                customerName: user?.displayName,
                onSubmitReady: (fn) => submit = fn,
                onProcessingChanged: (v) => setLocal(() => processing = v),
              )
            else
              const Text('Add a card at checkout on this device.'),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
              onPressed: processing ? null : () => submit?.call(),
              child: Text(processing ? 'Saving...' : 'Save card'),
            ),
          ],
        )),
      )),
    );
    if (result?['success'] == true) {
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Card saved for future orders')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      bottomNavigationBar: const CustomNavBar(more: true),
      appBar: const PremiumHeaderBar(showBack: true, title: 'Payment Methods'),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Row(children: [
            Icon(Icons.credit_card, size: 20, color: Color(0xFF173D2A)),
            SizedBox(width: 8),
            Text('Saved cards', style: TextStyle(fontSize: 18,
                fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
          ]),
          const SizedBox(height: 12),
          if (user == null)
            const Text('Sign in to save a card for future orders.',
                style: TextStyle(color: Color(0xFF5F6F66)))
          else if (_loading)
            const Center(child: CircularProgressIndicator(color: Color(0xFF173D2A)))
          else if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red))
          else if (_cards.isEmpty)
            const Text('No saved cards yet. Add a card, or tick '
                '"Save this card for future orders" at checkout.',
                style: TextStyle(color: Color(0xFF5F6F66)))
          else
            for (final card in _cards)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE3D5B8))),
                child: ListTile(
                  leading: const Icon(Icons.credit_card, color: Color(0xFF173D2A)),
                  title: Text(card.label, style: const TextStyle(
                      fontWeight: FontWeight.w800, color: Color(0xFF173D2A))),
                  subtitle: Text(card.isDefault ? 'Default card' : 'Saved card'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) async {
                      try {
                        if (v == 'default') await SavedCardsService.setDefault(card.id);
                        if (v == 'delete') await SavedCardsService.delete(card.id);
                        await _load();
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString())));
                        }
                      }
                    },
                    itemBuilder: (_) => [
                      if (!card.isDefault)
                        const PopupMenuItem(value: 'default', child: Text('Set as default')),
                      const PopupMenuItem(value: 'delete', child: Text('Delete card')),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 16),
          if (user != null)
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
              onPressed: _addCard,
              icon: const Icon(Icons.add_card),
              label: const Text('Add card'),
            ),
          const SizedBox(height: 20),
          const Card(child: ListTile(
            leading: Icon(Icons.phone_iphone, size: 32, color: Color(0xFF173D2A)),
            title: Text('Apple Pay / Google Pay'),
            subtitle: Text('Shown at checkout on supported phones and browsers.'),
          )),
        ],
      ),
    );
  }
}
