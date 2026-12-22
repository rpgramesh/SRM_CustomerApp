import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../models/special_deal.dart';
import '../providers/cart_provider.dart';
import '../services/branch_service.dart';
import 'enhanced_cart_screen.dart';

const _green = Color(0xFF173D2A);
const _gold = Color(0xFFC9A227);
const _cream = Color(0xFFF7F3EF);
const _border = Color(0xFFE3D5B8);

Stream<List<SpecialDeal>> publishedDealsStream() => FirebaseFirestore.instance
    .collection('special_deals')
    .where('isPublished', isEqualTo: true)
    .snapshots()
    .map((s) {
      final deals = s.docs.map(SpecialDeal.fromDoc).where((d) => d.isLiveNow).toList()
        ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
      return deals;
    });

String _money(double v) => 'A\$${v.toStringAsFixed(2)}';

Widget _dealImage(SpecialDeal deal, {double height = 120}) {
  final url = deal.imageUrl.trim();
  if (url.startsWith('http')) {
    return Image.network(url, height: height, width: double.infinity, fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackImage(deal, height));
  }
  if (url.startsWith('assets/')) {
    return Image.asset(url, height: height, width: double.infinity, fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackImage(deal, height));
  }
  return _fallbackImage(deal, height);
}

Widget _fallbackImage(SpecialDeal deal, double height) {
  final emoji = deal.type == 'party' ? '🎉' : deal.type == 'bulk' ? '🍲' : '🥡';
  return Container(
    height: height, width: double.infinity, color: _green,
    alignment: Alignment.center,
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(emoji, style: const TextStyle(fontSize: 42)),
      const Text('DELHI NIGHTS', style: TextStyle(color: _gold, fontWeight: FontWeight.w900, letterSpacing: 2)),
    ]),
  );
}

class SpecialDealCard extends StatelessWidget {
  final SpecialDeal deal;
  final bool compact;
  const SpecialDealCard({super.key, required this.deal, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white, elevation: 0, clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _border)),
      child: InkWell(
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => SpecialDealDetailScreen(deal: deal))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            _dealImage(deal, height: compact ? 92 : 132),
            Positioned(left: 10, top: 10, child: Chip(
              label: Text(deal.typeLabel, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
              backgroundColor: _green, side: BorderSide.none,
              visualDensity: VisualDensity.compact,
            )),
            if (deal.pickupOnly)
              const Positioned(right: 10, top: 10, child: Chip(
                label: Text('PICKUP ONLY', style: TextStyle(fontWeight: FontWeight.w900, color: _green, fontSize: 11)),
                backgroundColor: _gold, side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              )),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(deal.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _green)),
              if (deal.serves.isNotEmpty)
                Text('Perfect for ${deal.serves}', style: const TextStyle(color: Color(0xFF5F6F66), fontWeight: FontWeight.w700)),
              if (!compact && deal.description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(deal.description, maxLines: 2, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 8),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(_money(deal.price),
                    style: const TextStyle(fontSize: 34, height: 1, fontWeight: FontWeight.w900, color: _green)),
                if (deal.oldPrice != null && deal.oldPrice! > deal.price) ...[
                  const SizedBox(width: 8),
                  Text(_money(deal.oldPrice!),
                      style: const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.grey, fontWeight: FontWeight.w700)),
                ],
                const Spacer(),
                const CircleAvatar(backgroundColor: _green, child: Icon(Icons.add, color: Colors.white)),
              ]),
              Text('Pre-order ${deal.preorderLeadHours}h ahead · ${deal.branchName}${deal.isSample ? ' · Sample price' : ''}',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF5F6F66))),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Home strip: Party / Bulk / Takeaway deals published by Admin.
class SpecialDealsSection extends StatelessWidget {
  const SpecialDealsSection({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SpecialDeal>>(
      stream: publishedDealsStream(),
      builder: (context, snap) {
        final deals = (snap.data ?? const <SpecialDeal>[])
            .where((d) => d.availableAtBranch(BranchService.current.id)).toList();
        if (deals.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text('Party, Bulk & Takeaway Deals',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: _green)),
          ),
          SizedBox(
            height: 252,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: deals.length,
              itemBuilder: (_, i) => SizedBox(width: 260,
                  child: Padding(padding: const EdgeInsets.only(right: 12),
                      child: SpecialDealCard(deal: deals[i], compact: true))),
            ),
          ),
          const SizedBox(height: 8),
        ]);
      },
    );
  }
}

/// Full deals list used at the top of the Offers tab.
class SpecialDealsList extends StatelessWidget {
  const SpecialDealsList({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<SpecialDeal>>(
      stream: publishedDealsStream(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
        }
        final deals = (snap.data ?? const <SpecialDeal>[])
            .where((d) => d.availableAtBranch(BranchService.current.id)).toList();
        if (deals.isEmpty) return const SizedBox.shrink();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text('Special Deals', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: _green)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text('Party deals, bulk orders and takeaway specials. Pickup only, pre-order required.',
                style: TextStyle(color: Color(0xFF5F6F66))),
          ),
          for (final deal in deals)
            Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: SpecialDealCard(deal: deal)),
          const SizedBox(height: 16),
        ]);
      },
    );
  }
}

class SpecialDealDetailScreen extends StatefulWidget {
  final SpecialDeal deal;
  const SpecialDealDetailScreen({super.key, required this.deal});
  @override
  State<SpecialDealDetailScreen> createState() => _SpecialDealDetailScreenState();
}

class _SpecialDealDetailScreenState extends State<SpecialDealDetailScreen> {
  final Map<String, Set<String>> _choices = {};
  final Set<String> _addons = {};
  int _qty = 1;
  DateTime? _pickupAt;

  SpecialDeal get deal => widget.deal;
  double get _unitPrice => deal.price +
      deal.addons.where((a) => _addons.contains(a.name)).fold(0.0, (s, a) => s + a.price);
  bool get _choicesComplete => deal.choiceGroups.every(
      (g) => (_choices[g.label]?.length ?? 0) == g.choose);

  Future<void> _pickPickup() async {
    final earliest = DateTime.now().add(Duration(hours: deal.preorderLeadHours));
    final date = await showDatePicker(context: context,
        initialDate: earliest, firstDate: earliest,
        lastDate: DateTime.now().add(const Duration(days: 60)));
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context,
        initialTime: TimeOfDay.fromDateTime(earliest));
    if (time == null) return;
    final picked = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (picked.isBefore(earliest)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Please pre-order at least ${deal.preorderLeadHours} hours ahead.')));
      return;
    }
    setState(() => _pickupAt = picked);
  }

  Future<void> _addToCart() async {
    if (!_choicesComplete) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Please choose all included options.')));
      return;
    }
    if (_pickupAt == null) {
      await _pickPickup();
      if (_pickupAt == null) return;
    }
    // Deal branch wins; delivery stays disabled, pickup only.
    if (deal.branchId != 'all') {
      final branch = BranchService.branches.firstWhere((b) => b.id == deal.branchId,
          orElse: () => BranchService.current);
      await BranchService.select(branch);
    }
    if (!mounted) return;
    final choiceLines = [
      for (final g in deal.choiceGroups)
        '${g.label}: ${(_choices[g.label] ?? const <String>{}).join(', ')}',
    ];
    final addonLines = [
      for (final a in deal.addons.where((a) => _addons.contains(a.name)))
        '${a.name} (+${_money(a.price)})',
    ];
    final cart = context.read<CartProvider>();
    cart.setMode('delivery'); // internal Pickup cart mode
    cart.addDealItem(CartItem(
      id: 'deal_${deal.id}_${DateTime.now().millisecondsSinceEpoch}',
      name: '${deal.typeLabel}: ${deal.title}',
      price: _unitPrice, quantity: _qty, imageUrl: deal.imageUrl,
      dealId: deal.id, dealType: deal.type, dealTitle: deal.title,
      dealChoices: choiceLines, dealAddons: addonLines,
      dealPickupTime: _pickupAt!.toIso8601String(),
      dealBranchId: deal.branchId == 'all' ? BranchService.current.id : deal.branchId,
    ));
    await Navigator.push(context, MaterialPageRoute(
        builder: (_) => EnhancedCartScreen(orderType: 'pickup', scheduledFor: _pickupAt)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(backgroundColor: _green, foregroundColor: Colors.white,
          title: Text(deal.typeLabel, style: const TextStyle(fontWeight: FontWeight.w900))),
      body: ListView(padding: const EdgeInsets.only(bottom: 110), children: [
        _dealImage(deal, height: 210),
        Padding(padding: const EdgeInsets.all(16), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(deal.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _green)),
            if (deal.serves.isNotEmpty)
              Text('Perfect for ${deal.serves}', style: const TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF5F6F66))),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(_money(deal.price), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w900, color: _green)),
              if (deal.oldPrice != null && deal.oldPrice! > deal.price) ...[
                const SizedBox(width: 10),
                Text(_money(deal.oldPrice!), style: const TextStyle(decoration: TextDecoration.lineThrough, color: Colors.grey, fontSize: 18)),
              ],
            ]),
            Text('Pickup only · Pre-order ${deal.preorderLeadHours} hours ahead · ${deal.branchName}'
                '${deal.isSample ? ' · Sample price, owner to confirm' : ''}',
                style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF5F6F66))),
            if (deal.description.isNotEmpty) ...[
              const SizedBox(height: 10), Text(deal.description),
            ],
            if (deal.includes.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('Deal includes', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: _green)),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final item in deal.includes)
                  Chip(label: Text(item), backgroundColor: Colors.white, side: const BorderSide(color: _border)),
              ]),
            ],
            for (final group in deal.choiceGroups) ...[
              const SizedBox(height: 18),
              Text('${group.label} (choose ${group.choose})',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: _green)),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final option in group.options)
                  FilterChip(
                    label: Text(option),
                    selected: _choices[group.label]?.contains(option) ?? false,
                    selectedColor: _green,
                    labelStyle: TextStyle(
                        color: (_choices[group.label]?.contains(option) ?? false) ? Colors.white : _green,
                        fontWeight: FontWeight.w700),
                    onSelected: (selected) => setState(() {
                      final set = _choices.putIfAbsent(group.label, () => <String>{});
                      if (selected) {
                        if (group.choose == 1) set.clear();
                        if (set.length < group.choose) set.add(option);
                      } else {
                        set.remove(option);
                      }
                    }),
                  ),
              ]),
            ],
            if (deal.addons.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('Add-ons', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: _green)),
              for (final addon in deal.addons)
                Card(color: Colors.white, elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: _border)),
                    child: CheckboxListTile(
                      value: _addons.contains(addon.name),
                      activeColor: _green,
                      title: Text(addon.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('Add for only ${_money(addon.price)}'),
                      onChanged: (v) => setState(() =>
                          v == true ? _addons.add(addon.name) : _addons.remove(addon.name)),
                    )),
            ],
            const SizedBox(height: 18),
            Row(children: [
              const Text('Quantity', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _green)),
              const Spacer(),
              IconButton.filledTonal(onPressed: _qty > 1 ? () => setState(() => _qty--) : null,
                  icon: const Icon(Icons.remove)),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text('$_qty', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
              IconButton.filledTonal(onPressed: () => setState(() => _qty++), icon: const Icon(Icons.add)),
            ]),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickPickup,
              icon: const Icon(Icons.schedule),
              label: Text(_pickupAt == null
                  ? 'Choose pickup date & time'
                  : 'Pickup: ${_pickupAt!.day}/${_pickupAt!.month}/${_pickupAt!.year} '
                      '${TimeOfDay.fromDateTime(_pickupAt!).format(context)}'),
            ),
          ],
        )),
      ]),
      bottomNavigationBar: SafeArea(child: Padding(
        padding: const EdgeInsets.all(16),
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
          onPressed: _addToCart,
          child: Text('Add deal to Pickup cart · ${_money(_unitPrice * _qty)}',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        ),
      )),
    );
  }
}
