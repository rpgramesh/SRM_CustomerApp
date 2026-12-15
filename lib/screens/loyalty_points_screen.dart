import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/loyalty_point.dart';
import '../providers/auth_provider.dart';
import '../services/loyalty_service.dart';

/// Rewards member card: 200 points = A$10 member money.
class LoyaltyPointsScreen extends StatelessWidget {
  const LoyaltyPointsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      appBar: AppBar(title: const Text('Rewards')),
      body: user == null
          ? const Center(child: Text('Sign in to view your rewards.'))
          : StreamBuilder<UserLoyaltyData?>(
              stream: LoyaltyService().streamUserLoyaltyData(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final points = snapshot.data?.availablePoints ?? 0;
                final memberMoney = LoyaltyService.memberMoneyFor(points);
                final toNext = LoyaltyService.pointsToNextReward(points);
                final progress =
                    (points % LoyaltyService.pointsPerReward) /
                        LoyaltyService.pointsPerReward;
                final memberId = LoyaltyService.memberId(user.uid);
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.displayName ?? 'Delhi Nights Member',
                                style: const TextStyle(
                                  color: Color(0xFF2E9E6B),
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(memberId,
                                  style: const TextStyle(fontSize: 16)),
                              const SizedBox(height: 28),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '$points',
                                    style: const TextStyle(
                                      color: Color(0xFF2E9E6B),
                                      fontSize: 52,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.only(bottom: 12, left: 8),
                                    child: Text('Points',
                                        style: TextStyle(fontSize: 18)),
                                  ),
                                  const Spacer(),
                                  Text(
                                    '\$$memberMoney',
                                    style: const TextStyle(
                                      color: Color(0xFF2E9E6B),
                                      fontSize: 52,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: progress == 0 && points > 0
                                      ? 1
                                      : progress,
                                  minHeight: 22,
                                  backgroundColor: Colors.grey.shade300,
                                  color: const Color(0xFF2E9E6B),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Center(
                                child: Text(
                                  memberMoney > 0
                                      ? 'You have \$$memberMoney member money. Use it at checkout.'
                                      : "You're $toNext away from \$10 member money",
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              const Divider(height: 36),
                              const Center(
                                child: Text('Scan card',
                                    style: TextStyle(fontSize: 17)),
                              ),
                              const SizedBox(height: 14),
                              Center(child: _Barcode(memberId: memberId)),
                              const SizedBox(height: 8),
                              Center(child: Text(memberId)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'How rewards work',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Earn 1 point for every A\$1 of food subtotal on paid orders. '
                        'Every 200 points becomes A\$10 member money you can apply at checkout.',
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        'Points history',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      FutureBuilder<List<LoyaltyPoint>>(
                        future: LoyaltyService()
                            .getUserLoyaltyHistory(user.uid),
                        builder: (context, historySnapshot) {
                          final history = historySnapshot.data ?? [];
                          if (history.isEmpty) {
                            return const Text(
                                'No points yet. Place an order to start earning.');
                          }
                          return Column(
                            children: [
                              for (final entry in history)
                                ListTile(
                                  leading: Icon(
                                    entry.points >= 0
                                        ? Icons.add_circle_outline
                                        : Icons.redeem_outlined,
                                    color: const Color(0xFF2E9E6B),
                                  ),
                                  title: Text(entry.description ??
                                      (entry.points >= 0
                                          ? 'Points earned'
                                          : 'Member money used')),
                                  subtitle: Text(
                                    '${entry.createdAt.day}/${entry.createdAt.month}/${entry.createdAt.year}',
                                  ),
                                  trailing: Text(
                                    '${entry.points >= 0 ? '+' : ''}${entry.points}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      const Center(
                        child: Text(
                          'ADD TO LOYALTY WALLET',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed: () => ScaffoldMessenger.of(context)
                            .showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Apple Wallet pass needs Apple Developer setup. Coming soon.',
                            ),
                          ),
                        ),
                        icon: const Icon(Icons.wallet_outlined),
                        label: const Text('Add to Apple Wallet'),
                      ),
                    ],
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
