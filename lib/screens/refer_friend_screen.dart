import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/loyalty_service.dart';

/// Refer a Friend: friend gets 100 points, referrer gets 200 points
/// (A$10 member money) after friend's first paid order.
class ReferFriendScreen extends StatefulWidget {
  const ReferFriendScreen({super.key});

  @override
  State<ReferFriendScreen> createState() => _ReferFriendScreenState();
}

class _ReferFriendScreenState extends State<ReferFriendScreen> {
  final _codeController = TextEditingController();
  String _message = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final user = context.read<AuthProvider>().user;
      if (user != null) {
        try {
          await LoyaltyService()
              .ensureReferralCode(userId: user.uid, name: user.displayName);
        } catch (_) {}
      }
      await _claimRewards();
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _claimRewards() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('referrals')
          .where('referrerId', isEqualTo: user.uid)
          .get();
      for (final doc in snapshot.docs) {
        final data = doc.data();
        if (data['status'] == 'completed' && data['referrerClaimed'] != true) {
          await LoyaltyService().awardBonus(
            userId: user.uid,
            recordId: 'referral_${doc.id}',
            points: 200,
            description: 'Referral reward',
          );
          await doc.reference.update({'referrerClaimed': true});
        }
      }
    } catch (_) {}
  }

  Future<void> _applyCode() async {
    final user = context.read<AuthProvider>().user;
    final code = _codeController.text.trim().toUpperCase();
    if (user == null) {
      setState(() => _message = 'Sign in first to use a referral code.');
      return;
    }
    if (code.isEmpty) return;
    if (code == LoyaltyService.memberId(user.uid)) {
      setState(() => _message = 'You cannot use your own referral code.');
      return;
    }
    try {
      // Direct lookup in referral_codes (signed-in read). Do not scan
      // users/user_loyalty_data: rules allow own/staff read only, so a
      // normal friend gets permission-denied.
      final codeDoc = await FirebaseFirestore.instance
          .collection('referral_codes')
          .doc(code)
          .get();
      String? referrerId;
      String referrerName = 'Friend';
      if (codeDoc.exists) {
        referrerId = codeDoc.data()?['referrerId']?.toString();
        referrerName =
            codeDoc.data()?['referrerName']?.toString() ?? referrerName;
      }
      if (referrerId == null) {
        setState(() => _message = 'Referral code not found.');
        return;
      }
      final referralRef =
          FirebaseFirestore.instance.collection('referrals').doc(user.uid);
      final existing = await referralRef.get();
      if (existing.exists) {
        setState(() => _message = 'Referral code already applied.');
        return;
      }
      await referralRef.set({
        'referrerId': referrerId,
        'referrerName': referrerName,
        'friendId': user.uid,
        'friendName': user.displayName ?? 'Customer',
        'friendEmail': user.email ?? '',
        'code': code,
        'status': 'pending',
        'referrerClaimed': false,
        'friendClaimed': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
      setState(() => _message =
          'Referral applied. You get 100 points after your first paid order.');
    } catch (e) {
      setState(() => _message = 'Could not apply referral code: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final code = user == null ? 'SIGN IN' : LoyaltyService.memberId(user.uid);
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, foregroundColor: const Color(0xFF30221E), centerTitle: true, title: const Text('Refer a Friend', style: TextStyle(fontWeight: FontWeight.w800))),
      body: user == null
          ? const Center(child: Text('Sign in to refer friends.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('referrals')
                  .where('referrerId', isEqualTo: user.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                final docs = snapshot.data?.docs ?? [];
                final completed =
                    docs.where((d) => d.data()['status'] == 'completed').length;
                final pending = docs.length - completed;
                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16,8,16,12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        color: const Color(0xFFF97316),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              const Icon(Icons.card_giftcard,
                                  color: Colors.white, size: 56),
                              const SizedBox(height: 12),
                              const Text(
                                'Share & Earn',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Friend gets 100 points. You get 200 points (A\$10 member money) after their first paid order.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white),
                              ),
                              const SizedBox(height: 12),
                              const Text('Your Referral Code',
                                  style: TextStyle(color: Colors.white70)),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    code,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 2,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.copy,
                                        color: Colors.white),
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(
                                          text:
                                              'Join Delhi Nights and use my referral code $code. You get 100 reward points after your first paid order.',
                                        ),
                                      );
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'Referral message copied. Paste it in WhatsApp or SMS.'),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _stat('${docs.length}', 'Total Referrals'),
                          _stat('$pending', 'Pending'),
                          _stat('${completed * 200}', 'Points Earned'),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Have a referral code?',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _codeController,
                              textCapitalization: TextCapitalization.characters,
                              decoration: const InputDecoration(
                                labelText: 'Enter referral code',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _applyCode,
                            child: const Text('Apply'),
                          ),
                        ],
                      ),
                      if (_message.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(_message),
                        ),
                      const SizedBox(height: 14),
                      const Text(
                        'Referral History',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 10),
                      if (docs.isEmpty)
                        const Text(
                            'No referrals yet. Share your code with friends.'),
                      for (final doc in docs)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              doc.data()['status'] == 'completed'
                                  ? Icons.check_circle_outline
                                  : Icons.hourglass_empty,
                              color: doc.data()['status'] == 'completed'
                                  ? Colors.green
                                  : Colors.orange,
                            ),
                            title: Text(
                                doc.data()['friendName']?.toString() ??
                                    'Customer'),
                            subtitle: Text(
                              doc.data()['status'] == 'completed'
                                  ? 'Completed'
                                  : 'Pending first order',
                            ),
                            trailing: Text(
                              doc.data()['status'] == 'completed'
                                  ? '+200 pts'
                                  : '200 pts',
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _stat(String value, String label) {
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Text(value,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w900)),
              Text(label, textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }
}
