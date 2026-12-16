import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../config/design_tokens.dart';
import 'auth/auth_screens.dart';
import 'current_order_tracking_screen.dart';
import 'loyalty_points_screen.dart';
import 'promo_codes_screen.dart';
import 'refer_friend_screen.dart';
import 'reviews_screen.dart';
import 'order_history_screen.dart';
import 'notifications_screen.dart';
import 'payment_methods_screen.dart';
import 'gift_cards_screen.dart';
import 'personal_details_screen.dart';
import 'settings_screen.dart';
import 'help_center_screen.dart';

// Extension for DesignTokens to add missing properties
extension DesignTokensExtension on DesignTokens {
  static Color get textPrimary => Colors.black;
  static Color get textSecondary => Colors.grey[600]!;
  static double get spacingMedium => 16.0;
  static double get spacingLarge => 24.0;
  static Color get primaryColor => Color(0xFF2E7D32);
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  String? _profileUid;
  Future<DocumentSnapshot<Map<String, dynamic>>>? _profileFuture;

  void _loadProfileFor(User? user) {
    if (_profileUid == user?.uid) return;

    _profileUid = user?.uid;
    _profileFuture = user == null
        ? null
        : FirebaseFirestore.instance.collection('users').doc(user.uid).get();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;
    _loadProfileFor(user);

    return Scaffold(
      backgroundColor: DesignTokens.backgroundPrimary,
      appBar: AppBar(
        backgroundColor: DesignTokens.backgroundPrimary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              Navigator.of(context).pushReplacementNamed('/homeScreen');
            }
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildHeader(context, user, _profileFuture),
              _buildContent(context, user),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(
      BuildContext context, String title, List<Widget> children) {
    return Container(
      margin: EdgeInsets.only(bottom: DesignTokensExtension.spacingLarge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: DesignTokensExtension.spacingMedium,
              vertical: DesignTokensExtension.spacingMedium,
            ),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: DesignTokensExtension.textPrimary,
              ),
            ),
          ),
          ...children,
        ],
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context,
    String title,
    IconData icon, {
    String? trailing,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: DesignTokensExtension.spacingMedium,
        vertical: 2,
      ),
      child: ListTile(
        leading: Icon(
          icon,
          color: DesignTokensExtension.textSecondary,
          size: 24,
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 16,
            color: DesignTokensExtension.textPrimary,
            fontWeight: FontWeight.w400,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailing != null)
              Text(
                trailing,
                style: TextStyle(
                  fontSize: 14,
                  color: DesignTokensExtension.primaryColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            SizedBox(width: 8),
            Icon(
              Icons.chevron_right,
              color: DesignTokensExtension.textSecondary,
              size: 20,
            ),
          ],
        ),
        onTap: onTap,
        contentPadding: EdgeInsets.symmetric(
          horizontal: DesignTokensExtension.spacingMedium,
          vertical: 4,
        ),
      ),
    );
  }

  void _navigateToScreen(BuildContext context, Widget screen) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
  }

  void _showComingSoon(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Coming Soon'),
        content: Text('This feature will be available in a future update.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    User? user,
    Future<DocumentSnapshot<Map<String, dynamic>>>? profileFuture,
  ) {
    if (user == null) {
      return Container(
        padding: EdgeInsets.all(DesignTokensExtension.spacingLarge),
        child: Column(
          children: [
            Text(
              'Your profile',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: DesignTokensExtension.textPrimary,
              ),
            ),
            SizedBox(height: DesignTokensExtension.spacingMedium),
            Text(
              'Find your rewards and manage your profile by accessing your account',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: DesignTokensExtension.textSecondary,
              ),
            ),
            SizedBox(height: DesignTokensExtension.spacingLarge),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AuthSignInScreen(),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: DesignTokensExtension.primaryColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'Log in or sign up',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: profileFuture,
      builder: (context, snapshot) {
        final profile = snapshot.data?.data() ?? const <String, dynamic>{};
        final storedName = profile['fullName'];
        final storedEmail = profile['email'];
        final storedPhone = profile['phoneNumber'];
        final storedPhoto = profile['photoURL'];
        final name = storedName is String && storedName.trim().isNotEmpty
            ? storedName.trim()
            : user.displayName?.trim().isNotEmpty == true
                ? user.displayName!.trim()
                : 'User';
        final email = storedEmail is String && storedEmail.isNotEmpty
            ? storedEmail
            : user.email ?? 'No email';
        final phone = storedPhone is String ? storedPhone : '';
        final photoUrl = storedPhoto is String && storedPhoto.isNotEmpty
            ? storedPhoto
            : user.photoURL;

        return Container(
          padding: EdgeInsets.all(DesignTokensExtension.spacingLarge),
          child: Column(
            children: [
              Text(
                'Your profile',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: DesignTokensExtension.textPrimary,
                ),
              ),
              SizedBox(height: DesignTokensExtension.spacingMedium),
              CircleAvatar(
                radius: 40,
                backgroundImage: photoUrl != null && photoUrl.isNotEmpty
                    ? NetworkImage(photoUrl)
                    : null,
                child: photoUrl == null || photoUrl.isEmpty
                    ? Icon(Icons.person, size: 40, color: Colors.grey[600])
                    : null,
              ),
              SizedBox(height: DesignTokensExtension.spacingMedium),
              Text(
                name,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: DesignTokensExtension.textPrimary,
                ),
              ),
              Text(
                email,
                style: TextStyle(
                  fontSize: 14,
                  color: DesignTokensExtension.textSecondary,
                ),
              ),
              if (phone.isNotEmpty)
                Text(
                  phone,
                  style: TextStyle(
                    fontSize: 14,
                    color: DesignTokensExtension.textSecondary,
                  ),
                ),
              if (snapshot.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Could not load saved profile data: ${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                )
              else if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, user) {
    return Container(
      padding:
          EdgeInsets.symmetric(horizontal: DesignTokensExtension.spacingMedium),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSection(
            context,
            'Rewards',
            [
              if (user == null)
                _buildMenuItem(
                  context,
                  'Loyalty points',
                  Icons.stars_outlined,
                  onTap: () =>
                      _navigateToScreen(context, const LoyaltyPointsScreen()),
                )
              else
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
                    return _buildMenuItem(
                      context,
                      'Loyalty points',
                      Icons.stars_outlined,
                      trailing: '$points points',
                      onTap: () => _navigateToScreen(
                          context, const LoyaltyPointsScreen()),
                    );
                  },
                ),
              _buildMenuItem(
                context,
                'Promo codes',
                Icons.local_offer_outlined,
                onTap: () =>
                    _navigateToScreen(context, const PromoCodesScreen()),
              ),
              _buildMenuItem(
                context,
                'Refer a friend',
                Icons.person_add_outlined,
                onTap: () =>
                    _navigateToScreen(context, const ReferFriendScreen()),
              ),
            ],
          ),
          _buildSection(
            context,
            'Your activity',
            [
              _buildMenuItem(
                context,
                'Order history',
                Icons.history,
                onTap: () =>
                    _navigateToScreen(context, const OrderHistoryScreen()),
              ),
              _buildMenuItem(
                context,
                'Track current order',
                Icons.delivery_dining_outlined,
                onTap: () => _navigateToScreen(
                    context, const CurrentOrderTrackingScreen()),
              ),
              _buildMenuItem(
                context,
                'Notifications',
                Icons.notifications_outlined,
                onTap: () =>
                    _navigateToScreen(context, const NotificationsScreen()),
              ),
              _buildMenuItem(
                context,
                'Reviews',
                Icons.star_outline,
                onTap: () => _navigateToScreen(context, const ReviewsScreen()),
              ),
            ],
          ),
          _buildSection(
            context,
            'TheFork Pay',
            [
              _buildMenuItem(
                context,
                'Payment',
                Icons.credit_card_outlined,
                onTap: () =>
                    _navigateToScreen(context, const PaymentMethodsScreen()),
              ),
              _buildMenuItem(
                context,
                'Gift Cards',
                Icons.card_giftcard_outlined,
                onTap: () =>
                    _navigateToScreen(context, const GiftCardsScreen()),
              ),
            ],
          ),
          _buildSection(
            context,
            'About you',
            [
              _buildMenuItem(
                context,
                'Personal details',
                Icons.person_outline,
                onTap: () =>
                    _navigateToScreen(context, const PersonalDetailsScreen()),
              ),
              if (user != null) ...[
                _buildMenuItem(
                  context,
                  'Manage followers',
                  Icons.people_outline,
                  onTap: () => _showComingSoon(context),
                ),
                _buildMenuItem(
                  context,
                  'Settings',
                  Icons.settings_outlined,
                  onTap: () =>
                      _navigateToScreen(context, const SettingsScreen()),
                ),
              ],
            ],
          ),
          _buildSection(
            context,
            'Help center',
            [
              _buildMenuItem(
                context,
                'Get support',
                Icons.help_outline,
                onTap: () =>
                    _navigateToScreen(context, const HelpCenterScreen()),
              ),
            ],
          ),
          if (user != null) ...[
            SizedBox(height: DesignTokensExtension.spacingLarge),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () async {
                  try {
                    await Provider.of<AuthProvider>(context, listen: false)
                        .signOut();
                    if (context.mounted) {
                      Navigator.of(context).pushNamedAndRemoveUntil(
                        '/landingScreen',
                        (route) => false,
                      );
                    }
                  } catch (error) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content:
                                Text('Unable to log out. Please try again.')),
                      );
                    }
                  }
                },
                child: Text(
                  'Sign Out',
                  style: TextStyle(
                    color: Colors.red,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
          SizedBox(height: DesignTokensExtension.spacingLarge),
          Center(
            child: Text(
              '25.12.1',
              style: TextStyle(
                fontSize: 12,
                color: DesignTokensExtension.textSecondary,
              ),
            ),
          ),
          SizedBox(height: DesignTokensExtension.spacingLarge),
        ],
      ),
    );
  }
}
