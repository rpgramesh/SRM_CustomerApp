import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../widgets/premium_header_bar.dart';
import '../widgets/widgets_1/customNavBar.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/loyalty_service.dart';

/// Payment methods. Card numbers are never stored in the app or
/// Firestore: cards are entered securely with Stripe at checkout.
class PaymentMethodsScreen extends StatefulWidget {
  const PaymentMethodsScreen({super.key});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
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
          Card(
            child: ListTile(
              leading: const Icon(Icons.credit_card, size: 32),
              title: const Text('Debit / Credit card'),
              subtitle: const Text(
                'Visa, Mastercard, Amex. Entered securely at checkout '
                'with Stripe. Card numbers are not stored in this app.',
              ),
              trailing: const Icon(Icons.lock_outline, color: Colors.green),
            ),
          ),
          const SizedBox(height: 12),
          const Card(
            child: ListTile(
              leading: Icon(Icons.phone_iphone, size: 32),
              title: Text('Apple Pay / Google Pay'),
              subtitle: Text(
                'Shown at checkout on supported phones and browsers.',
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (user != null)
            StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('user_loyalty_data')
                  .doc(user.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                final points =
                    (snapshot.data?.data()?['availablePoints'] as num?)
                            ?.toInt() ??
                        0;
                final money = LoyaltyService.memberMoneyFor(points);
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.stars, size: 32),
                    title: const Text('Member money'),
                    subtitle: Text(
                      money > 0
                          ? 'A\$${money.toStringAsFixed(0)} available '
                              '($points points). Turn it on in Cart.'
                          : '$points points. '
                              '${LoyaltyService.pointsToNextReward(points)} '
                              'more points for \$10 member money.',
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 20),
          const Text(
            'Saved cards',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'No saved cards yet. Saving a card for one-tap checkout '
            'needs Stripe Customer setup on the payment server. '
            'Until then, enter your card at checkout or use '
            'Apple Pay / Google Pay.',
          ),
        ],
      ),
    );
  }
}
