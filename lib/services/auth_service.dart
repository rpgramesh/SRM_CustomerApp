import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

class PhoneCodeSession {
  const PhoneCodeSession({
    this.verificationId,
    this.resendToken,
    this.confirmationResult,
  });

  final String? verificationId;
  final int? resendToken;
  final ConfirmationResult? confirmationResult;
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final GoogleSignIn? _googleSignIn =
      kIsWeb ? null : GoogleSignIn(scopes: ['email']);

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<User?> signInWithGoogle() async {
    User? user;
    if (kIsWeb) {
      final result = await _auth.signInWithPopup(GoogleAuthProvider());
      user = result.user;
    } else {
      final googleUser = await _googleSignIn!.signIn();
      if (googleUser == null) return null;
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      user = (await _auth.signInWithCredential(credential)).user;
    }
    if (user != null) await _ensureProfile(user);
    return user;
  }

  Future<User?> signInWithApple() async {
    final rawNonce = _generateNonce();
    final hashedNonce = sha256.convert(utf8.encode(rawNonce)).toString();
    final appleCredential = await SignInWithApple.getAppleIDCredential(
      scopes: const [
        AppleIDAuthorizationScopes.email,
        AppleIDAuthorizationScopes.fullName
      ],
      nonce: hashedNonce,
    );
    final oauthCredential = OAuthProvider('apple.com').credential(
      idToken: appleCredential.identityToken,
      rawNonce: rawNonce,
      accessToken: appleCredential.authorizationCode,
    );
    final user = (await _auth.signInWithCredential(oauthCredential)).user;
    if (user != null) {
      final name = [appleCredential.givenName, appleCredential.familyName]
          .whereType<String>()
          .where((part) => part.isNotEmpty)
          .join(' ');
      if (name.isNotEmpty && (user.displayName?.isEmpty ?? true)) {
        await user.updateDisplayName(name);
        await user.reload();
      }
      await _ensureProfile(user, fullName: name.isEmpty ? null : name);
    }
    return user;
  }

  Future<User?> signInWithFacebook() async {
    final provider = FacebookAuthProvider()
      ..addScope('email')
      ..addScope('public_profile');
    final result = kIsWeb
        ? await _auth.signInWithPopup(provider)
        : await _auth.signInWithProvider(provider);
    final user = result.user;
    if (user != null) await _ensureProfile(user);
    return user;
  }

  Future<User> createAccount({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
  }) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = result.user!;
    await user.updateDisplayName(fullName.trim());
    await _ensureProfile(
      user,
      fullName: fullName.trim(),
      email: email.trim(),
      phoneNumber: phoneNumber,
    );
    return user;
  }

  Future<User?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final user = (await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    ))
        .user;
    if (user != null) await _ensureProfile(user);
    return user;
  }

  Future<PhoneCodeSession> requestPhoneCode({
    required String phoneNumber,
    required bool linkToCurrentUser,
    int? forceResendingToken,
    required VoidCallback onAutoVerified,
  }) async {
    if (kIsWeb) {
      // Registration: link the verified phone to the email/password
      // account just created, instead of creating a second phone-only user.
      final currentUser = _auth.currentUser;
      final confirmationResult = linkToCurrentUser && currentUser != null
          ? await currentUser.linkWithPhoneNumber(phoneNumber)
          : await _auth.signInWithPhoneNumber(phoneNumber);
      return PhoneCodeSession(confirmationResult: confirmationResult);
    }

    final completer = Completer<PhoneCodeSession>();
    await _auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      timeout: const Duration(seconds: 60),
      forceResendingToken: forceResendingToken,
      verificationCompleted: (credential) async {
        try {
          final currentUser = _auth.currentUser;
          if (linkToCurrentUser && currentUser != null) {
            await currentUser.linkWithCredential(credential);
            await _ensureProfile(currentUser,
                phoneNumber: phoneNumber, phoneVerified: true);
          } else {
            final user = (await _auth.signInWithCredential(credential)).user;
            if (user != null) {
              await _ensureProfile(user,
                  phoneNumber: phoneNumber, phoneVerified: true);
            }
          }
          onAutoVerified();
        } catch (_) {
          // Manual code entry remains available if automatic verification fails.
        }
      },
      verificationFailed: (error) {
        if (!completer.isCompleted) completer.completeError(error);
      },
      codeSent: (verificationId, resendToken) {
        if (!completer.isCompleted) {
          completer.complete(PhoneCodeSession(
            verificationId: verificationId,
            resendToken: resendToken,
          ));
        }
      },
      codeAutoRetrievalTimeout: (_) {},
    );
    return completer.future;
  }

  Future<User?> verifyPhoneCode({
    required PhoneCodeSession session,
    required String smsCode,
    required bool linkToCurrentUser,
    required String phoneNumber,
  }) async {
    UserCredential result;
    if (session.confirmationResult != null) {
      result = await session.confirmationResult!.confirm(smsCode);
    } else {
      final credential = PhoneAuthProvider.credential(
        verificationId: session.verificationId!,
        smsCode: smsCode,
      );
      final currentUser = _auth.currentUser;
      result = linkToCurrentUser && currentUser != null
          ? await currentUser.linkWithCredential(credential)
          : await _auth.signInWithCredential(credential);
    }
    if (result.user != null) {
      await _ensureProfile(result.user!,
          phoneNumber: phoneNumber, phoneVerified: true);
    }
    return result.user;
  }

  Future<void> updateProfile({required String fullName, String? email}) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('Sign in first.');
    await user.updateDisplayName(fullName.trim());
    await _ensureProfile(
      user,
      fullName: fullName.trim(),
      email: (email == null || email.trim().isEmpty) ? user.email : email.trim(),
      phoneNumber: user.phoneNumber,
      phoneVerified: user.phoneNumber != null,
    );
  }

  Future<void> sendPasswordResetEmail(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  Future<void> sendEmailSignInLink(String email) async {
    final trimmedEmail = email.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('emailForSignIn', trimmedEmail);

    final settings = ActionCodeSettings(
      url: 'https://delhinightsapps.firebaseapp.com/finishSignUp',
      handleCodeInApp: true,
      androidPackageName: 'com.delhinights.restaurant_app',
      androidInstallApp: true,
      androidMinimumVersion: '5',
    );

    await _auth.sendSignInLinkToEmail(
      email: trimmedEmail,
      actionCodeSettings: settings,
    );
  }

  bool isEmailSignInLink(String link) {
    return _auth.isSignInWithEmailLink(link);
  }

  Future<User?> completeEmailLinkSignIn(String link) async {
    if (!_auth.isSignInWithEmailLink(link)) {
      return null;
    }

    final prefs = await SharedPreferences.getInstance();
    final email = prefs.getString('emailForSignIn');

    if (email == null || email.isEmpty) {
      throw StateError('No saved email for sign-in link');
    }

    final credential = await _auth.signInWithEmailLink(
      email: email,
      emailLink: link,
    );

    await prefs.remove('emailForSignIn');

    final user = credential.user;
    if (user != null) await _ensureProfile(user);
    return user;
  }

  Future<void> signOut() async {
    if (_googleSignIn != null) {
      try {
        await _googleSignIn!.signOut();
      } catch (_) {
        // Firebase sign-out should still complete if the Google session is unavailable.
      }
    }
    await _auth.signOut();
  }

  Future<void> _ensureProfile(
    User user, {
    String? fullName,
    String? email,
    String? phoneNumber,
    bool? phoneVerified,
  }) async {
    final profile = _firestore.collection('users').doc(user.uid);
    final existing = await profile.get();
    final data = <String, Object?>{
      'uid': user.uid,
      'email': email ?? user.email,
      'updatedAt': FieldValue.serverTimestamp(),
    };
    final resolvedName = fullName ?? user.displayName;
    if (resolvedName != null && resolvedName.isNotEmpty) {
      data['fullName'] = resolvedName;
      // Admin Users / orders read 'name'.
      data['name'] = resolvedName;
    }
    final resolvedPhone = phoneNumber ?? user.phoneNumber;
    if (resolvedPhone != null && resolvedPhone.isNotEmpty) {
      data['phoneNumber'] = resolvedPhone;
    }
    if (phoneVerified != null) data['phoneVerified'] = phoneVerified;
    if (!existing.exists) data['createdAt'] = FieldValue.serverTimestamp();
    await profile.set(data, SetOptions(merge: true));
  }

  String _generateNonce([int length = 32]) {
    const characters =
        '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._';
    final random = Random.secure();
    return List.generate(
        length, (_) => characters[random.nextInt(characters.length)]).join();
  }
}
