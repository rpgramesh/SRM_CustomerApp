import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final Map<String, bool> _prefs = {
    'push': true,
    'email': false,
    'orderUpdates': true,
    'promos': false,
  };
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final user = context.read<AuthProvider>().user;
    if (user != null) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final settings = doc.data()?['settings'];
        if (settings is Map) {
          for (final key in _prefs.keys) {
            if (settings[key] is bool) _prefs[key] = settings[key] as bool;
          }
        }
      } catch (_) {}
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _setPref(String key, bool value) async {
    setState(() => _prefs[key] = value);
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {
          'settings': {key: value},
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }

  void _showText(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _toggle(String key, String title, String subtitle) {
    return Material(
      color: Colors.transparent,
      child: SwitchListTile(
        title: Text(title),
        subtitle: Text(subtitle),
        value: _prefs[key] ?? false,
        onChanged: (v) => _setPref(key, v),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, foregroundColor: const Color(0xFF30221E), centerTitle: true, title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w800))),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text('Notifications',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                _toggle('push', 'Push Notifications',
                    'Receive notifications on your device'),
                _toggle('email', 'Email Notifications',
                    'Receive updates via email'),
                _toggle('orderUpdates', 'Order Updates',
                    'Get notified about order status'),
                _toggle('promos', 'Promotional Offers',
                    'Receive special deals and offers'),
                const SizedBox(height: 24),
                const Text('App Preferences',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const ListTile(
                  title: Text('Language'),
                  subtitle: Text('App display language'),
                  trailing: Text('English'),
                ),
                const ListTile(
                  title: Text('Currency'),
                  subtitle: Text('Prices shown in'),
                  trailing: Text('AUD A\$'),
                ),
                const SizedBox(height: 24),
                const Text('Privacy & Security',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showText(
                    'Privacy Policy',
                    'Delhi Nights collects your name, contact details, '
                        'delivery address and order history to prepare and '
                        'deliver your orders, run rewards, and send order '
                        'updates. Card payments are processed by Stripe; '
                        'card numbers are not stored in this app. '
                        'Contact the restaurant to access or delete your '
                        'personal information.',
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms of Service'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _showText(
                    'Terms of Service',
                    'Orders are confirmed after payment. Preparation times '
                        'are estimates and may change in busy periods. '
                        'Promo codes, member money and gift cards cannot '
                        'be exchanged for cash. Gift cards expire 12 months '
                        'after issue unless stated otherwise.',
                  ),
                ),
                const SizedBox(height: 24),
                const Text('Account',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('Change Password'),
                  subtitle: const Text('Send password reset email'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    if (user?.email == null) return;
                    await FirebaseAuth.instance
                        .sendPasswordResetEmail(email: user!.email!);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                          content: Text(
                              'Password reset email sent to ${user.email}')),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.link),
                  title: const Text('Linked Accounts'),
                  subtitle: Text(user?.email ?? 'Not signed in'),
                ),
                const SizedBox(height: 24),
                const Text('About',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('App Version'),
                  subtitle: Text('v1.0.1 (Build 5)'),
                ),
                ListTile(
                  leading: const Icon(Icons.support_agent),
                  title: const Text('Contact Support'),
                  subtitle: const Text('Delhi Nights restaurant'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final doc = await FirebaseFirestore.instance
                        .collection('storeSettings')
                        .doc('main')
                        .get();
                    final data = doc.data() ?? {};
                    if (!context.mounted) return;
                    _showText(
                      'Contact Support',
                      '${data['restaurantName'] ?? 'Delhi Nights'}\n'
                          '${data['address'] ?? ''}\n'
                          'Phone: ${data['phone'] ?? 'See store page'}',
                    );
                  },
                ),
              ],
            ),
    );
  }
}
