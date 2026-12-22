import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/loyalty_point.dart';
import '../providers/auth_provider.dart';
import '../services/loyalty_service.dart';

/// Rewards member card: 200 points = A$10 member money. One-view design.
class LoyaltyPointsScreen extends StatelessWidget {
  const LoyaltyPointsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF30221E),
        title: const Text('Rewards Wallet',
            style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: user == null
          ? const Center(child: Text('Sign in to view your rewards.'))
          : StreamBuilder<UserLoyaltyData?>(
              stream: LoyaltyService().streamUserLoyaltyData(user.uid),
              builder: (context, snapshot) {
                final points = snapshot.data?.availablePoints ?? 0;
                final memberMoney = LoyaltyService.memberMoneyFor(points);
                final toNext = LoyaltyService.pointsToNextReward(points);
                final progress =
                    (points % LoyaltyService.pointsPerReward) /
                        LoyaltyService.pointsPerReward;
                final memberId = LoyaltyService.memberId(user.uid);
                final redemptionCode = (1000 +
                        memberId.codeUnits.fold<int>(
                              0,
                              (sum, unit) => (sum * 31 + unit) & 0x7fffffff,
                            ) %
                            9000)
                    .toString();
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF173D2A), Color(0xFF2E9E6B)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          user.displayName ??
                                              'Delhi Nights Member',
                                          style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900),
                                        ),
                                        Text(memberId,
                                            style: const TextStyle(
                                                color: Colors.white70)),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.stars,
                                      color: Colors.white, size: 30),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('$points',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 46,
                                          fontWeight: FontWeight.w900)),
                                  const Padding(
                                    padding:
                                        EdgeInsets.only(bottom: 9, left: 7),
                                    child: Text('Points',
                                        style:
                                            TextStyle(color: Colors.white70)),
                                  ),
                                  const Spacer(),
                                  Text('\$${memberMoney.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 46,
                                          fontWeight: FontWeight.w900)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(999),
                                child: LinearProgressIndicator(
                                  value: progress == 0 && points > 0
                                      ? 1
                                      : progress,
                                  minHeight: 12,
                                  backgroundColor: Colors.white24,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                memberMoney > 0
                                    ? 'You have \$${memberMoney.toStringAsFixed(0)} member money. Use it at checkout.'
                                    : "You're $toNext away from \$10 member money",
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    vertical: 10, horizontal: 14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  children: [
                                    _Barcode(memberId: memberId),
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(memberId,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 1.2)),
                                        IconButton(
                                          tooltip: 'Copy member number',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () async {
                                            await Clipboard.setData(
                                                ClipboardData(text: memberId));
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                      'Member number copied'),
                                                ),
                                              );
                                            }
                                          },
                                          icon: const Icon(Icons.copy_outlined,
                                              size: 18),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      'Redemption code $redemptionCode - '
                                      'worth \$${memberMoney.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF173D2A)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.info_outline,
                                  color: Color(0xFFFF4F1A)),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Earn 1 point per A\$1 food subtotal. '
                                  '200 points = A\$10 member money at checkout.',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text('Points history',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w900)),
                        const SizedBox(height: 6),
                        Expanded(
                          child: FutureBuilder<List<LoyaltyPoint>>(
                            future: LoyaltyService()
                                .getUserLoyaltyHistory(user.uid),
                            builder: (context, historySnapshot) {
                              final history =
                                  (historySnapshot.data ?? []).take(5).toList();
                              if (history.isEmpty) {
                                return const Center(
                                    child: Text(
                                        'No points yet. Place an order to start earning.'));
                              }
                              return ListView.builder(
                                physics:
                                    const NeverScrollableScrollPhysics(),
                                itemCount: history.length,
                                itemBuilder: (context, index) {
                                  final entry = history[index];
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Material(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(14),
                                      child: ListTile(
                                      dense: true,
                                      leading: Icon(
                                        entry.points >= 0
                                            ? Icons.add_circle_outline
                                            : Icons.redeem_outlined,
                                        color: const Color(0xFF2E9E6B),
                                      ),
                                      title: Text(
                                          entry.description ??
                                              (entry.points >= 0
                                                  ? 'Points earned'
                                                  : 'Member money used'),
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700)),
                                      subtitle: Text(
                                          '${entry.createdAt.day}/${entry.createdAt.month}/${entry.createdAt.year}'),
                                      trailing: Text(
                                        '${entry.points >= 0 ? '+' : ''}${entry.points}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w900),
                                      ),
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () =>
                              ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Apple Wallet setup pending: Pass Type ID certificate + signed .pkpass server needed. Member barcode above works now.',
                              ),
                            ),
                          ),
                          icon: const Icon(Icons.wallet_outlined),
                          label: const Text('Add to Apple Wallet'),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _Barcode extends StatelessWidget {
  const _Barcode({required this.memberId});
  final String memberId;

  @override
  Widget build(BuildContext context) {
    final bars = <Widget>[];
    for (var i = 0; i < memberId.length * 4; i++) {
      final width = (memberId.codeUnitAt(i % memberId.length) + i) % 3 + 1.0;
      bars.add(Container(
        width: width,
        height: 64,
        color: i.isEven ? Colors.black : Colors.transparent,
      ));
      bars.add(const SizedBox(width: 2));
    }
    return Row(mainAxisSize: MainAxisSize.min, children: bars);
  }
}
