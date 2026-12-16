import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';

class PersonalDetailsScreen extends StatefulWidget {
  const PersonalDetailsScreen({super.key});

  @override
  State<PersonalDetailsScreen> createState() => _PersonalDetailsScreenState();
}

class _PersonalDetailsScreenState extends State<PersonalDetailsScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _suburb = TextEditingController();
  final _state = TextEditingController(text: 'VIC');
  final _postcode = TextEditingController();
  bool _loaded = false;
  bool _saving = false;
  String _message = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = doc.data() ?? {};
      _name.text =
          (data['name'] ?? data['fullName'] ?? user.displayName ?? '')
              .toString();
      _phone.text = (data['phoneNumber'] ?? data['phone'] ?? '').toString();
      _address.text = (data['address'] ?? '').toString();
      _suburb.text = (data['suburb'] ?? '').toString();
      _state.text = (data['state'] ?? 'VIC').toString();
      _postcode.text = (data['postcode'] ?? '').toString();
    } catch (_) {}
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'name': _name.text.trim(),
        'fullName': _name.text.trim(),
        'email': user.email,
        'phoneNumber': _phone.text.trim(),
        'address': _address.text.trim(),
        'suburb': _suburb.text.trim(),
        'state': _state.text.trim().toUpperCase(),
        'postcode': _postcode.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      try {
        await user.updateDisplayName(_name.text.trim());
      } catch (_) {}
      if (mounted) setState(() => _message = 'Personal details saved.');
    } catch (e) {
      if (mounted) setState(() => _message = 'Save failed: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    final user = context.read<AuthProvider>().user;
    if (user?.email == null) return;
    await FirebaseAuth.instance.sendPasswordResetEmail(email: user!.email!);
    if (mounted) {
      setState(() =>
          _message = 'Password reset email sent to ${user.email}.');
    }
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: const Text(
            'This permanently deletes your Delhi Nights account. '
            'Order history may be kept for business records.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .delete();
      await user.delete();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
          '/landingScreen', (_) => false);
    } catch (e) {
      if (mounted) {
        setState(() => _message =
            'Delete needs recent sign-in. Sign out, sign in again, '
            'then delete. ($e)');
      }
    }
  }

  Widget _field(String label, TextEditingController c,
      {TextInputType? keyboard, bool readOnly = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        readOnly: readOnly,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _address, _suburb, _state, _postcode]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      appBar: AppBar(backgroundColor: Colors.transparent, elevation: 0, foregroundColor: const Color(0xFF30221E), centerTitle: true, title: const Text('Personal Details', style: TextStyle(fontWeight: FontWeight.w800))),
      body: user == null
          ? const Center(child: Text('Sign in to view personal details.'))
          : !_loaded
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    const CircleAvatar(
                      radius: 42,
                      child: Icon(Icons.person, size: 42),
                    ),
                    const SizedBox(height: 24),
                    const Text('Basic Information',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 14),
                    _field('Full name', _name),
                    TextField(
                      readOnly: true,
                      controller: TextEditingController(text: user.email ?? ''),
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _field('Phone Number (04xx xxx xxx)', _phone,
                        keyboard: TextInputType.phone),
                    const SizedBox(height: 10),
                    const Text('Address Information',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 14),
                    _field('Street Address', _address),
                    _field('Suburb', _suburb),
                    Row(
                      children: [
                        Expanded(child: _field('State', _state)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _field('Postcode', _postcode,
                              keyboard: TextInputType.number),
                        ),
                      ],
                    ),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: const Text('Save details'),
                      ),
                    ),
                    if (_message.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_message),
                      ),
                    const SizedBox(height: 28),
                    const Text('Account Settings',
                        style: TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold)),
                    ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: const Text('Change Password'),
                      subtitle:
                          const Text('Send password reset email'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _changePassword,
                    ),
                    ListTile(
                      leading:
                          const Icon(Icons.delete_outline, color: Colors.red),
                      title: const Text('Delete Account',
                          style: TextStyle(color: Colors.red)),
                      subtitle:
                          const Text('Permanently delete your account'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: _deleteAccount,
                    ),
                  ],
                ),
    );
  }
}
