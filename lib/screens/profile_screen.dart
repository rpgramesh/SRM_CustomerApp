import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import 'auth/auth_screens.dart';
import 'current_order_tracking_screen.dart';
import 'gift_cards_screen.dart';
import 'help_center_screen.dart';
import 'loyalty_points_screen.dart';
import 'notifications_screen.dart';
import 'order_history_screen.dart';
import 'payment_methods_screen.dart';
import 'personal_details_screen.dart';
import 'promo_codes_screen.dart';
import 'refer_friend_screen.dart';
import 'reviews_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: const Color(0xFF30221E),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              Navigator.of(context).pushReplacementNamed('/homeScreen');
            }
          },
        ),
        title: const Text('Your profile',
            style: TextStyle(fontWeight: FontWeight.w800)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 760;
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                children: [
                  _header(context, user, compact),
                  SizedBox(height: compact ? 10 : 16),
                  Expanded(child: _grid(context, user, compact)),
                  if (user != null)
                    TextButton.icon(
                      onPressed: () async {
                        await context.read<AuthProvider>().signOut();
                        if (!context.mounted) return;
                        Navigator.of(context).pushNamedAndRemoveUntil(
                            '/landingScreen', (_) => false);
                      },
                      icon: const Icon(Icons.logout, color: Colors.red),
                      label: const Text('Sign Out',
                          style: TextStyle(color: Colors.red)),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context, user, bool compact) {
    if (user == null) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.all(compact ? 14 : 20),
        decoration: _cardDecoration(),
        child: Column(
          children: [
            const CircleAvatar(
              radius: 30,
              backgroundColor: Color(0xFFFFE3D6),
              child: Icon(Icons.person, size: 32, color: Color(0xFFFF4F1A)),
            ),
            const SizedBox(height: 10),
            const Text('Welcome to Delhi Nights',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Sign in for rewards, offers and order tracking.',
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF4F1A),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => const AuthSignInScreen()),
                ),
                child: const Text('Log in or sign up'),
              ),
            ),
          ],
        ),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.data?.data() ?? {};
        final name =
            (data['name'] ?? data['fullName'] ?? user.displayName ?? 'Customer')
                .toString();
        final photo = (data['photoURL'] ?? user.photoURL ?? '').toString();
        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(compact ? 12 : 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF30221E), Color(0xFF6B2D1B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: compact ? 28 : 34,
                backgroundColor: const Color(0xFFFF4F1A),
                backgroundImage:
                    photo.isNotEmpty ? NetworkImage(photo) : null,
                child: photo.isEmpty
                    ? Text(
                        name.isEmpty ? 'D' : name[0].toUpperCase(),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w900),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900)),
                    Text(user.email ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white70)),
                    const SizedBox(height: 8),
                    StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                      stream: FirebaseFirestore.instance
                          .collection('user_loyalty_data')
                          .doc(user.uid)
                          .snapshots(),
                      builder: (context, loyalty) {
                        final points = (loyalty.data?.data()?['availablePoints']
                                    as num?)
                                ?.toInt() ??
                            0;
                        return Wrap(
                          spacing: 8,
                          children: [
                            _chip(Icons.stars, '$points points'),
                            _chip(Icons.attach_money,
                                '\$${(points ~/ 200) * 10} member money'),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _chip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFFFFB59E)),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.05),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  Widget _grid(BuildContext context, user, bool compact) {
    final items = <(IconData, String, String, Widget)>[
      (
        Icons.stars_outlined,
        'Loyalty points',
        'Rewards',
        const LoyaltyPointsScreen()
      ),
      (
        Icons.local_offer_outlined,
        'Promo codes',
        'Offers',
        const PromoCodesScreen()
      ),
      (
        Icons.person_add_outlined,
        'Refer a friend',
        'Earn 200 pts',
        const ReferFriendScreen()
      ),
      (
        Icons.card_giftcard_outlined,
        'Gift Cards',
        'Balance',
        const GiftCardsScreen()
      ),
      (
        Icons.receipt_long_outlined,
        'Order history',
        'Past orders',
        const OrderHistoryScreen()
      ),
      (
        Icons.delivery_dining_outlined,
        'Track order',
        'Live status',
        const CurrentOrderTrackingScreen()
      ),
      (
        Icons.notifications_outlined,
        'Notifications',
        'Updates',
        const NotificationsScreen()
      ),
      (
        Icons.star_outline,
        'Reviews',
        'Your ratings',
        const ReviewsScreen()
      ),
      (
        Icons.credit_card_outlined,
        'Payment',
        'Methods',
        const PaymentMethodsScreen()
      ),
      (
        Icons.person_outline,
        'Personal details',
        'Address',
        const PersonalDetailsScreen()
      ),
      (
        Icons.settings_outlined,
        'Settings',
        'Preferences',
        const SettingsScreen()
      ),
      (
        Icons.help_outline,
        'Get support',
        'Help center',
        const HelpCenterScreen()
      ),
    ];

    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: compact ? 0.92 : 0.82,
      ),
      itemBuilder: (context, index) {
        final item = items[index];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => item.$4),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: compact ? 38 : 44,
                    height: compact ? 38 : 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEFE8),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(item.$1,
                        color: const Color(0xFFFF4F1A),
                        size: compact ? 21 : 24),
                  ),
                  const SizedBox(height: 8),
                  Text(item.$2,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: compact ? 12 : 13,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF30221E))),
                  const SizedBox(height: 2),
                  Text(item.$3,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF8A7A72))),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
