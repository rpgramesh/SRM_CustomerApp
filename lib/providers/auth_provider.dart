import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  User? _user;
  bool _isLoading = false;
  bool _phoneVerified = false;
  PhoneCodeSession? _phoneCodeSession;
  String? _pendingPhoneNumber;
  bool _linkPhoneToCurrentUser = false;

  AuthProvider() {
    _init();
  }

  void _init() {
    _user = _authService.currentUser;
    _authStateSubscription = _authService.authStateChanges.listen((User? user) {
      _user = user;
      notifyListeners();
    });
  }

  late final StreamSubscription<User?> _authStateSubscription;

  User? get user => _user;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;
  bool get phoneVerified => _phoneVerified;
  String? get pendingPhoneNumber => _pendingPhoneNumber;

  Future<bool> signInWithGoogle() async {
    return _withLoading(
        () async => await _authService.signInWithGoogle() != null);
  }

  Future<bool> signInWithApple() async =>
      _withLoading(() async => await _authService.signInWithApple() != null);

  Future<bool> signInWithFacebook() async =>
      _withLoading(() async => await _authService.signInWithFacebook() != null);

  Future<void> signInWithEmail(String email, String password) async {
    await _withLoading(() async {
      await _authService.signInWithEmail(email: email, password: password);
    });
  }

  Future<void> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    await _withLoading(() async {
      _pendingPhoneNumber = phoneNumber;
      _phoneVerified = false;
      // Mobile is saved as a contact number only. No SMS OTP (cost).
      await _authService.createAccount(
        fullName: fullName,
        email: email,
        phoneNumber: phoneNumber,
        password: password,
      );
    });
  }

  Future<void> sendPhoneCode(String phoneNumber) async {
    await _withLoading(() async {
      _linkPhoneToCurrentUser = false;
      _pendingPhoneNumber = phoneNumber;
      _phoneVerified = false;
      await _requestPhoneCode();
    });
  }

  Future<void> resendPhoneCode() async {
    final phoneNumber = _pendingPhoneNumber;
    if (phoneNumber == null) return;
    await _withLoading(_requestPhoneCode);
  }

  Future<void> verifyPhoneCode(String code) async {
    final session = _phoneCodeSession;
    final phoneNumber = _pendingPhoneNumber;
    if (session == null || phoneNumber == null) {
      throw StateError('Request a verification code before submitting it.');
    }
    await _withLoading(() async {
      _user = await _authService.verifyPhoneCode(
        session: session,
        smsCode: code,
        linkToCurrentUser: _linkPhoneToCurrentUser,
        phoneNumber: phoneNumber,
      );
      _phoneVerified = true;
    });
  }

  Future<void> updateProfile({required String fullName, String? email}) async {
    await _withLoading(() async {
      await _authService.updateProfile(fullName: fullName, email: email);
      _user = _authService.currentUser;
    });
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _withLoading(() => _authService.sendPasswordResetEmail(email));
  }
Future<void> sendEmailSignInLink(String email) async {
  await _withLoading(() => _authService.sendEmailSignInLink(email));
}
  
  Future<bool> completeEmailLinkSignIn(String link) async {
  if (!_authService.isEmailSignInLink(link)) return false;

  await _withLoading(() async {
    await _authService.completeEmailLinkSignIn(link);
  });

  return _authService.currentUser != null;
}
  Future<void> _requestPhoneCode() async {
    _phoneCodeSession = await _authService.requestPhoneCode(
      phoneNumber: _pendingPhoneNumber!,
      linkToCurrentUser: _linkPhoneToCurrentUser,
      forceResendingToken: _phoneCodeSession?.resendToken,
      onAutoVerified: () {
        _phoneVerified = true;
        _user = _authService.currentUser;
        notifyListeners();
      },
    );
    notifyListeners();
  }

  Future<T> _withLoading<T>(Future<T> Function() action) async {
    _isLoading = true;
    notifyListeners();
    try {
      return await action();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _withLoading(_authService.signOut);
  }

  @override
  void dispose() {
    _authStateSubscription.cancel();
    super.dispose();
  }
}
