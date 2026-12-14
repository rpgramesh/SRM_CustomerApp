import 'dart:convert';
import 'package:flutter/material.dart';
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' if (dart.library.io) '../utils/html_stub.dart' as html;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import '../theme/design_tokens.dart';
import '../utils/stripe_preferences.dart';
import '../services/stripe_config_service.dart';
import '../providers/cart_provider.dart';

class CustomerDetailsScreen extends StatefulWidget {
  final String email;
  const CustomerDetailsScreen({super.key, required this.email});

  @override
  State<CustomerDetailsScreen> createState() => _CustomerDetailsScreenState();
}

class _CustomerDetailsScreenState extends State<CustomerDetailsScreen> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _cards = [];
  double _balance = 0;
  String _currency = 'AUD';

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final cart = Provider.of<CartProvider>(context, listen: false);
      final subtotal = cart.totalAmount;
      final deliveryFee = subtotal > 500 ? 0.0 : 40.0;
      final taxes = subtotal * 0.18;
      _balance = subtotal + deliveryFee + taxes;
      _currency = StripePreferences.currency;
      final res = await http.get(Uri.parse(
          '${StripeConfigService.baseUrl}/payment-methods?email=${Uri.encodeComponent(widget.email)}'));
      if (res.statusCode == 200) {
        final data = json.decode(res.body) as Map<String, dynamic>;
        final methods =
            (data['methods'] as List?)?.cast<Map<String, dynamic>>() ?? [];
        _cards = methods;
      } else {
        _error = 'Failed to load payment methods';
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  String _mask(String last4) {
    return '**** **** **** $last4';
  }

  String _formatAmount(double v) {
    final symbol = StripePreferences.currencySymbol;
    final f = NumberFormat.currency(symbol: symbol, decimalDigits: 2);
    return f.format(v);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer Details'),
        leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context)),
        actions: [
          IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loading ? null : _load),
          IconButton(icon: const Icon(Icons.edit), onPressed: () {}),
          IconButton(icon: const Icon(Icons.download), onPressed: _exportCsv),
        ],
        backgroundColor: DesignTokens.primaryOrange,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child:
                      Text(_error!, style: const TextStyle(color: Colors.red)))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionHeader(
                          'Customer Information', Icons.person_outline),
                      const SizedBox(height: 12),
                      _infoRow(Icons.email_outlined, widget.email),
                      const SizedBox(height: 8),
                      _infoRow(Icons.account_balance_wallet_outlined,
                          _formatAmount(_balance)),
                      const SizedBox(height: 8),
                      _infoRow(Icons.attach_money, _currency),
                      const SizedBox(height: 24),
                      _sectionHeader('Payment Card Details', Icons.credit_card),
                      const SizedBox(height: 12),
                      if (_cards.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4))
                            ],
                          ),
                          child: const Text('No saved cards'),
                        )
                      else
                        ..._cards.map((c) => _cardTile(c)),
                    ],
                  ),
                ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, color: DesignTokens.primaryOrange),
        const SizedBox(width: 8),
        Text(title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _infoRow(IconData icon, String value) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          Icon(icon, color: DesignTokens.neutralGrey600),
          const SizedBox(width: 12),
          Expanded(child: Text(value, style: const TextStyle(fontSize: 16))),
        ],
      ),
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color)),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }

  Widget _cardTile(Map<String, dynamic> c) {
    final brand = (c['brand'] as String?)?.toUpperCase() ?? 'CARD';
    final last4 = c['last4'] as String? ?? '';
    final name = c['name'] as String? ?? '';
    final expMonth = c['exp_month'] as int? ?? 0;
    final expYear = c['exp_year'] as int? ?? 0;
    final status = (c['status'] as String?) ?? 'active';
    final statusColor =
        status == 'expired' ? DesignTokens.errorRed : DesignTokens.successGreen;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 4))
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.credit_card, color: DesignTokens.neutralGrey700),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$brand • ${_mask(last4)}',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text('Exp $expMonth/$expYear • $name',
                    style: const TextStyle(
                        fontSize: 14, color: DesignTokens.neutralGrey600)),
              ],
            ),
          ),
          _chip(status == 'expired' ? 'Expired' : 'Active', statusColor),
        ],
      ),
    );
  }

  Future<void> _exportCsv() async {
    final rows = [
      ['Email', widget.email],
      ['Balance', _formatAmount(_balance)],
      ['Currency', _currency],
    ];
    for (final c in _cards) {
      rows.add([
        'Card',
        (c['brand'] ?? ''),
        (c['last4'] ?? ''),
        '${c['exp_month']}/${c['exp_year']}',
        (c['status'] ?? '')
      ]);
    }
    final csv = rows.map((r) => r.join(',')).join('\n');
    final bytes = utf8.encode(csv);
    if (Theme.of(context).platform == TargetPlatform.iOS ||
        Theme.of(context).platform == TargetPlatform.android) {
      return;
    }
    final uri = Uri.dataFromBytes(bytes, mimeType: 'text/csv');
    final a = html.AnchorElement(href: uri.toString())
      ..download = 'customer_details.csv';
    a.click();
  }
}
