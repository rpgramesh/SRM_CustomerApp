import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../screens/enhanced_home_screen.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  StreamSubscription<Uri>? _linkSubscription;
  bool _handlingLink = false;
  String? _lastHandledLink;

  @override
  void initState() {
    super.initState();
    final appLinks = AppLinks();
    _linkSubscription = appLinks.uriLinkStream.listen(
      _handleLink,
      onError: (_) {},
    );
    // Cold start: the tapped link that launched the app may not come
    // through the stream, so check for it once as well. _handleLink
    // ignores a duplicate if both paths deliver the same link.
    _checkInitialLink(appLinks);
  }

  Future<void> _checkInitialLink(AppLinks appLinks) async {
    try {
      final uri = await appLinks.getInitialLink();
      if (uri != null) await _handleLink(uri);
    } catch (_) {}
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  Future<void> _handleLink(Uri uri) async {
    final link = uri.toString();
    if (_handlingLink || link == _lastHandledLink) return;
    if (!mounted) return;

    // Mark it before awaiting: an email sign-in link is one-time, so a
    // duplicate delivery must not try to consume it a second time.
    _lastHandledLink = link;
    _handlingLink = true;
    final authProvider = context.read<AuthProvider>();

    try {
      final completed = await authProvider.completeEmailLinkSignIn(link);
      if (!mounted) return;

      if (completed) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Signed in with email link.')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to complete email-link sign-in.'),
        ),
      );
    } finally {
      _handlingLink = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return const EnhancedHomeScreen();
  }
}
