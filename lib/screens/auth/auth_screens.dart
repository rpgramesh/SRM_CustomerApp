import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:provider/provider.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import '../../providers/auth_provider.dart';
import '../enhanced_home_screen.dart';

const _authInk = Color(0xFF211B18);
const _authMuted = Color(0xFF746A65);
const _authOrange = Color(0xFFE95B27);
const _authPurple = Color(0xFF7956C4);
const _authSelected = Color(0xFFEDE3FA);
const _authLine = Color(0xFFE8E1DD);
const _authCanvas = Color(0xFFFBF8F5);

class AuthWelcomeScreen extends StatelessWidget {
  const AuthWelcomeScreen({
    super.key,
    this.requiresAuthentication = false,
    this.onAuthenticated,
  });

  final bool requiresAuthentication;
  final VoidCallback? onAuthenticated;

  @override
  Widget build(BuildContext context) {
    final isApplePlatform =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    return Scaffold(
      backgroundColor: _authCanvas,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 740;
          return SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                children: [
                  SizedBox(
                    height: compact ? 340 : constraints.maxHeight * 0.53,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          'assets/images/real/pizza.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Container(color: _authInk),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0x22000000), Color(0xCC120C09)],
                            ),
                          ),
                        ),
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(26, 22, 26, 30),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: _authOrange,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Text(
                                    'DELHI NIGHTS',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.4,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 15),
                                Text(
                                  requiresAuthentication
                                      ? 'Your order is almost ready.'
                                      : 'A table, a feast,\nyour kind of night.',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 34,
                                    height: 1.08,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Order in, pick up, or save your seat.',
                                  style: TextStyle(
                                      color: Colors.white70, fontSize: 15),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              requiresAuthentication
                                  ? 'Sign in to continue.'
                                  : 'Good food,\nmade easy.',
                              style: TextStyle(
                                color: _authInk,
                                height: 1.06,
                                fontSize: 30,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              requiresAuthentication
                                  ? 'Sign in or create an account to securely complete your order.'
                                  : 'Discover the menu, place an order, or book a table.',
                              style: TextStyle(
                                  color: _authMuted, fontSize: 15, height: 1.4),
                            ),
                            const SizedBox(height: 20),
                            _PrimaryAuthButton(
                              label: requiresAuthentication
                                  ? 'Sign in'
                                  : 'Continue with phone or email',
                              icon: Icons.arrow_forward_rounded,
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => AuthSignInScreen(
                                          onAuthenticated: onAuthenticated,
                                        )),
                              ),
                            ),
                            ...[
                              const SizedBox(height: 11),
                              OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => AuthSignUpScreen(
                                      onAuthenticated: onAuthenticated,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.person_add_alt_1),
                                label: const Text('Create account'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: _authInk,
                                  minimumSize: const Size.fromHeight(52),
                                  side: const BorderSide(color: _authLine),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 11),
                            OutlinedButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => AuthSignInScreen(
                                    onAuthenticated: onAuthenticated,
                                    startInPhoneMode: true,
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.sms_outlined),
                              label: const Text('Continue with mobile OTP'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _authInk,
                                minimumSize: const Size.fromHeight(52),
                                side: const BorderSide(color: _authLine),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                            const SizedBox(height: 11),
                            _SocialAuthButton(
                              label: 'Continue with Google',
                              icon: Icons.g_mobiledata_rounded,
                              onPressed: () => _runSocialAuth(
                                context,
                                apple: false,
                                onAuthenticated: onAuthenticated,
                              ),
                            ),
                            if (isApplePlatform) ...[
                              const SizedBox(height: 11),
                              SizedBox(
                                height: 52,
                                child: SignInWithAppleButton(
                                  text: 'Continue with Apple',
                                  style: SignInWithAppleButtonStyle.black,
                                  onPressed: () => _runSocialAuth(
                                    context,
                                    apple: true,
                                    onAuthenticated: onAuthenticated,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            if (!requiresAuthentication)
                              TextButton(
                                onPressed: () =>
                                    Navigator.of(context).pushAndRemoveUntil(
                                  MaterialPageRoute(
                                      builder: (_) =>
                                          const EnhancedHomeScreen()),
                                  (_) => false,
                                ),
                                child: const Text(
                                  'Continue as guest',
                                  style: TextStyle(
                                      color: _authInk,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class AuthSignInScreen extends StatefulWidget {
  const AuthSignInScreen({
    super.key,
    this.onAuthenticated,
    this.startInPhoneMode = false,
  });

  final VoidCallback? onAuthenticated;
  final bool startInPhoneMode;

  @override
  State<AuthSignInScreen> createState() => _AuthSignInScreenState();
}

class _AuthSignInScreenState extends State<AuthSignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  String _countryCode = '+61';
  late bool _phoneMode = widget.startInPhoneMode;
  bool _showPassword = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<AuthProvider>();
    try {
      if (_phoneMode) {
        final phone = _e164Phone(_countryCode, _phoneController.text);
        await auth.sendPhoneCode(phone);
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => AuthOtpScreen(
              phoneNumber: phone,
              onAuthenticated: widget.onAuthenticated,
            ),
          ),
        );
      } else {
        await auth.signInWithEmail(
            _emailController.text, _passwordController.text);
        if (mounted) _completeSignIn();
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(context, _authErrorMessage(error));
    } catch (error) {
      if (mounted) {
        _showMessage(context, 'Unable to sign in. Please try again.');
      }
    }
  }

  void _completeSignIn() {
    final onAuthenticated = widget.onAuthenticated;
    if (onAuthenticated != null) {
      onAuthenticated();
    } else {
      _goHome();
    }
  }

  Future<void> _forgotPassword() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      _showMessage(context, 'Enter your email address first.');
      return;
    }
    try {
      await context.read<AuthProvider>().sendPasswordResetEmail(email);
      if (mounted) {
        _showMessage(context, 'Password reset email sent. Check your inbox.');
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(context, _authErrorMessage(error));
    }
  }

  Future<void> _sendEmailSignInLink() async {
  final email = _emailController.text.trim();
  if (email.isEmpty || !email.contains('@')) {
    _showMessage(context, 'Enter your email address first.');
    return;
  }

  try {
    await context.read<AuthProvider>().sendEmailSignInLink(email);
    if (mounted) {
      _showMessage(context, 'Sign-in link sent. Check your inbox.');
    }
  } on FirebaseAuthException catch (error) {
    if (mounted) _showMessage(context, _authErrorMessage(error));
  } catch (_) {
    if (mounted) {
      _showMessage(context, 'Unable to send the sign-in link. Try again.');
    }
  }
}

  void _handleBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacementNamed('/homeScreen');
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      eyebrow: 'WELCOME BACK',
      title: 'Sign in',
      subtitle: 'Pick up where your next meal begins.',
      titleSize: 44,
      subtitleSize: 18,
      onBack: _handleBack,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Email')),
                ButtonSegment(value: true, label: Text('Phone OTP')),
              ],
              selected: {_phoneMode},
              onSelectionChanged: (value) =>
                  setState(() => _phoneMode = value.first),
              showSelectedIcon: true,
              style: ButtonStyle(
                minimumSize:
                    WidgetStateProperty.all(const Size.fromHeight(58)),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? _authPurple
                      : _authInk,
                ),
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.selected)
                      ? _authSelected
                      : _authCanvas,
                ),
                textStyle: WidgetStateProperty.all(
                  const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 32),
            if (_phoneMode) ...[
              _PhoneNumberField(
                controller: _phoneController,
                countryCode: _countryCode,
                onCountryChanged: (value) =>
                    setState(() => _countryCode = value),
              ),
            ] else ...[
              _AuthTextField(
                controller: _emailController,
                label: 'Email address',
                hint: 'Email address',
                largeStyle: true,
                keyboardType: TextInputType.emailAddress,
                validator: _validateEmail,
                prefixIcon: Icons.alternate_email_rounded,
              ),
              const SizedBox(height: 14),
              _AuthTextField(
                controller: _passwordController,
                label: 'Password',
                hint: 'Password',
                largeStyle: true,
                obscureText: !_showPassword,
                prefixIcon: Icons.lock_outline_rounded,
                suffix: IconButton(
                  tooltip: _showPassword ? 'Hide password' : 'Show password',
                  onPressed: () =>
                      setState(() => _showPassword = !_showPassword),
                  icon: Icon(
                      _showPassword ? Icons.visibility_off : Icons.visibility),
                ),
                validator: (value) => value == null || value.isEmpty
                    ? 'Enter your password'
                    : null,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _forgotPassword,
                  style: TextButton.styleFrom(
                    foregroundColor: _authPurple,
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('Forgot password?'),
                ),
              ),
              OutlinedButton.icon(
                onPressed: _sendEmailSignInLink,
                icon: const Icon(Icons.mail_outline_rounded),
                label: const Text('Email me a sign-in link'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _authPurple,
                  minimumSize: const Size.fromHeight(58),
                  side: const BorderSide(color: _authMuted),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Consumer<AuthProvider>(
              builder: (context, auth, _) => _PrimaryAuthButton(
                label: _phoneMode ? 'Send verification code' : 'Sign in',
                icon: Icons.arrow_forward_rounded,
                isLoading: auth.isLoading,
                onPressed: _submit,
                height: 68,
              ),
            ),
            const SizedBox(height: 24),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('New to Delhi Nights? ',
                      style: TextStyle(color: _authMuted)),
                  TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => AuthSignUpScreen(
                                onAuthenticated: widget.onAuthenticated,
                              )),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: _authPurple,
                      textStyle: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text('Create account'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _goHome() => Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const EnhancedHomeScreen()),
        (_) => false,
      );
}

class AuthSignUpScreen extends StatefulWidget {
  const AuthSignUpScreen({super.key, this.onAuthenticated});

  final VoidCallback? onAuthenticated;

  @override
  State<AuthSignUpScreen> createState() => _AuthSignUpScreenState();
}

class _AuthSignUpScreenState extends State<AuthSignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  String _countryCode = '+61';
  bool _showPassword = false;
  bool _acceptedPolicies = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_acceptedPolicies) {
      _showMessage(
          context, 'Please accept the Terms of Service and Privacy Policy.');
      return;
    }
    final phone = _e164Phone(_countryCode, _phoneController.text);
    try {
      await context.read<AuthProvider>().register(
            fullName: _nameController.text.trim(),
            email: _emailController.text.trim(),
            phoneNumber: phone,
            password: _passwordController.text,
          );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => AuthOtpScreen(
                  phoneNumber: phone,
                  isRegistration: true,
                  onAuthenticated: widget.onAuthenticated,
                )),
      );
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(context, _authErrorMessage(error));
    } catch (error) {
      if (mounted) {
        _showMessage(
            context, 'Could not create your account. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strength = _passwordStrength(_passwordController.text);
    return _AuthPage(
      eyebrow: 'JOIN THE TABLE',
      title: 'Create account',
      subtitle: 'One account for orders, pickup, and reservations.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _AuthTextField(
              controller: _nameController,
              label: 'Full name',
              hint: 'Your name',
              textCapitalization: TextCapitalization.words,
              prefixIcon: Icons.person_outline_rounded,
              validator: (value) => value == null || value.trim().length < 2
                  ? 'Enter your full name'
                  : null,
            ),
            const SizedBox(height: 14),
            _AuthTextField(
              controller: _emailController,
              label: 'Email address',
              hint: 'you@example.com',
              keyboardType: TextInputType.emailAddress,
              prefixIcon: Icons.alternate_email_rounded,
              validator: _validateEmail,
            ),
            const SizedBox(height: 14),
            _PhoneNumberField(
              controller: _phoneController,
              countryCode: _countryCode,
              onCountryChanged: (value) => setState(() => _countryCode = value),
            ),
            const SizedBox(height: 14),
            _AuthTextField(
              controller: _passwordController,
              label: 'Password',
              hint: 'At least 8 characters',
              obscureText: !_showPassword,
              prefixIcon: Icons.lock_outline_rounded,
              suffix: IconButton(
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                onPressed: () => setState(() => _showPassword = !_showPassword),
                icon: Icon(
                    _showPassword ? Icons.visibility_off : Icons.visibility),
              ),
              onChanged: (_) => setState(() {}),
              validator: (value) => value == null || value.length < 8
                  ? 'Use at least 8 characters'
                  : null,
            ),
            const SizedBox(height: 10),
            _PasswordStrengthIndicator(strength: strength),
            const SizedBox(height: 14),
            CheckboxListTile(
              value: _acceptedPolicies,
              onChanged: (value) =>
                  setState(() => _acceptedPolicies = value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              activeColor: _authOrange,
              title: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('I agree to the ', style: TextStyle(fontSize: 13)),
                  _PolicyTextButton(
                      label: 'Terms of Service', title: 'Terms of Service'),
                  const Text(' and ', style: TextStyle(fontSize: 13)),
                  _PolicyTextButton(
                      label: 'Privacy Policy', title: 'Privacy Policy'),
                  const Text('.', style: TextStyle(fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Consumer<AuthProvider>(
              builder: (context, auth, _) => _PrimaryAuthButton(
                label: 'Create account',
                icon: Icons.arrow_forward_rounded,
                isLoading: auth.isLoading,
                onPressed: _register,
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text('Already have an account? ',
                      style: TextStyle(color: _authMuted)),
                  TextButton(
                    onPressed: () => Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                          builder: (_) => AuthSignInScreen(
                                onAuthenticated: widget.onAuthenticated,
                              )),
                    ),
                    child: const Text('Sign in'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AuthOtpScreen extends StatefulWidget {
  const AuthOtpScreen({
    super.key,
    required this.phoneNumber,
    this.isRegistration = false,
    this.onAuthenticated,
  });

  final String phoneNumber;
  final bool isRegistration;
  final VoidCallback? onAuthenticated;

  @override
  State<AuthOtpScreen> createState() => _AuthOtpScreenState();
}

class _AuthOtpScreenState extends State<AuthOtpScreen> {
  final _codeController = TextEditingController();
  Timer? _timer;
  int _secondsRemaining = 60;
  bool _isVerifying = false;
  bool _completed = false;
  AuthProvider? _authProvider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<AuthProvider>();
    if (_authProvider != provider) {
      _authProvider?.removeListener(_onAuthChanged);
      _authProvider = provider..addListener(_onAuthChanged);
      if (provider.phoneVerified) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _finishVerification();
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    _authProvider?.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (_authProvider?.phoneVerified == true) _finishVerification();
  }

  Future<void> _verify() async {
    if (_codeController.text.length != 6 || _isVerifying) return;
    setState(() => _isVerifying = true);
    try {
      await context.read<AuthProvider>().verifyPhoneCode(_codeController.text);
      _finishVerification();
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(context, _authErrorMessage(error));
    } catch (error) {
      if (mounted) {
        _showMessage(context,
            'That code could not be verified. Request a new code and try again.');
      }
    } finally {
      if (mounted) setState(() => _isVerifying = false);
    }
  }

  Future<void> _resend() async {
    if (_secondsRemaining > 0) return;
    try {
      await context.read<AuthProvider>().resendPhoneCode();
      if (mounted) {
        _codeController.clear();
        _startTimer();
        _showMessage(context, 'A new verification code was sent.');
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) _showMessage(context, _authErrorMessage(error));
    }
  }

  void _startTimer() {
    _timer?.cancel();
    setStateIfMounted(() => _secondsRemaining = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return timer.cancel();
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  void setStateIfMounted(VoidCallback callback) {
    if (mounted) setState(callback);
  }

  void _finishVerification() {
    if (!mounted || _completed) return;
    _completed = true;
    final user = context.read<AuthProvider>().user;
    final needsProfile = !widget.isRegistration &&
        (user?.displayName == null || user!.displayName!.trim().isEmpty);
    if (needsProfile) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) =>
              AuthCompleteProfileScreen(onAuthenticated: widget.onAuthenticated),
        ),
      );
      return;
    }
    final onAuthenticated = widget.onAuthenticated;
    if (onAuthenticated != null) {
      onAuthenticated();
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const EnhancedHomeScreen()),
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final maskedPhone = widget.phoneNumber.length > 4
        ? '${widget.phoneNumber.substring(0, widget.phoneNumber.length - 4).replaceAll(RegExp(r'\d(?=\d{0,3}$)'), '*')}${widget.phoneNumber.substring(widget.phoneNumber.length - 4)}'
        : widget.phoneNumber;
    return _AuthPage(
      eyebrow: 'PHONE VERIFICATION',
      title: 'Enter the code',
      subtitle: 'We sent a 6-digit code to $maskedPhone.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PinCodeTextField(
            appContext: context,
            length: 6,
            controller: _codeController,
            autoFocus: true,
            keyboardType: TextInputType.number,
            enablePinAutofill: true,
            animationType: AnimationType.fade,
            cursorColor: _authOrange,
            textStyle: const TextStyle(
                color: _authInk, fontSize: 22, fontWeight: FontWeight.w700),
            pinTheme: PinTheme(
              shape: PinCodeFieldShape.box,
              borderRadius: BorderRadius.circular(8),
              fieldHeight: 52,
              fieldWidth: 44,
              activeColor: _authOrange,
              selectedColor: _authOrange,
              inactiveColor: _authLine,
              activeFillColor: Colors.white,
              selectedFillColor: Colors.white,
              inactiveFillColor: Colors.white,
            ),
            enableActiveFill: true,
            onChanged: (_) {},
            onCompleted: (_) => _verify(),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Didn’t receive a code? ',
                  style: TextStyle(color: _authMuted)),
              TextButton(
                onPressed: _secondsRemaining == 0 ? _resend : null,
                child: Text(_secondsRemaining == 0
                    ? 'Resend'
                    : 'Resend in ${_secondsRemaining}s'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Consumer<AuthProvider>(
            builder: (context, auth, _) => _PrimaryAuthButton(
              label: widget.isRegistration
                  ? 'Verify and finish'
                  : 'Verify and sign in',
              icon: Icons.verified_user_outlined,
              isLoading: _isVerifying || auth.isLoading,
              onPressed: _verify,
            ),
          ),
        ],
      ),
    );
  }
}

/// First mobile-OTP sign-in: collect name/email for orders and Admin.
class AuthCompleteProfileScreen extends StatefulWidget {
  const AuthCompleteProfileScreen({super.key, this.onAuthenticated});

  final VoidCallback? onAuthenticated;

  @override
  State<AuthCompleteProfileScreen> createState() =>
      _AuthCompleteProfileScreenState();
}

class _AuthCompleteProfileScreenState extends State<AuthCompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    try {
      await context.read<AuthProvider>().updateProfile(
            fullName: _nameController.text.trim(),
            email: _emailController.text.trim(),
          );
      if (!mounted) return;
      final onAuthenticated = widget.onAuthenticated;
      if (onAuthenticated != null) {
        onAuthenticated();
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const EnhancedHomeScreen()),
          (_) => false,
        );
      }
    } catch (_) {
      if (mounted) {
        _showMessage(context, 'Could not save your details. Please try again.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthPage(
      eyebrow: 'ALMOST THERE',
      title: 'Your details',
      subtitle: 'Add your name so we can prepare and hand over your order.',
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _AuthTextField(
              controller: _nameController,
              label: 'Full name',
              hint: 'Your name',
              textCapitalization: TextCapitalization.words,
              prefixIcon: Icons.person_outline_rounded,
              validator: (value) => value == null || value.trim().length < 2
                  ? 'Enter your full name'
                  : null,
            ),
            const SizedBox(height: 14),
            _AuthTextField(
              controller: _emailController,
              label: 'Email address (optional)',
              hint: 'you@example.com',
              keyboardType: TextInputType.emailAddress,
              prefixIcon: Icons.alternate_email_rounded,
              validator: (value) => value == null || value.trim().isEmpty
                  ? null
                  : _validateEmail(value),
            ),
            const SizedBox(height: 20),
            Consumer<AuthProvider>(
              builder: (context, auth, _) => _PrimaryAuthButton(
                label: 'Save and continue',
                icon: Icons.arrow_forward_rounded,
                isLoading: auth.isLoading,
                onPressed: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthPage extends StatelessWidget {
  const _AuthPage(
      {required this.eyebrow,
      required this.title,
      required this.subtitle,
      required this.child,
      this.titleSize = 30,
      this.subtitleSize = 14,
      this.onBack});

  final String eyebrow;
  final String title;
  final String subtitle;
  final Widget child;
  final double titleSize;
  final double subtitleSize;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _authCanvas,
      appBar: AppBar(
        backgroundColor: _authCanvas,
        elevation: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, color: _authInk),
          onPressed: onBack ?? () => Navigator.maybePop(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(eyebrow,
                        style: const TextStyle(
                            color: _authOrange,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.3)),
                    const SizedBox(height: 10),
                    Text(title,
                        style: TextStyle(
                            color: _authInk,
                            fontSize: titleSize,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(subtitle,
                        style: TextStyle(
                            color: _authMuted,
                            fontSize: subtitleSize,
                            height: 1.4)),
                    const SizedBox(height: 26),
                    child,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuthTextField extends StatelessWidget {
  const _AuthTextField({
    required this.controller,
    required this.label,
    this.hint,
    this.largeStyle = false,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.prefixIcon,
    this.suffix,
    this.validator,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool largeStyle;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final IconData? prefixIcon;
  final Widget? suffix;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      obscureText: obscureText,
      validator: validator,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: largeStyle ? null : label,
        hintText: largeStyle ? label : hint,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 20),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: EdgeInsets.symmetric(
          horizontal: largeStyle ? 18 : 12,
          vertical: largeStyle ? 25 : 16,
        ),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(largeStyle ? 12 : 8),
            borderSide: const BorderSide(color: _authLine)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(largeStyle ? 12 : 8),
            borderSide: const BorderSide(color: _authLine)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(largeStyle ? 12 : 8),
            borderSide: const BorderSide(color: _authOrange, width: 1.5)),
        errorMaxLines: 2,
      ),
    );
  }
}

class _PhoneNumberField extends StatelessWidget {
  const _PhoneNumberField({
    required this.controller,
    required this.countryCode,
    required this.onCountryChanged,
  });

  final TextEditingController controller;
  final String countryCode;
  final ValueChanged<String> onCountryChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 7),
          child: Text('Mobile phone number',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: _authInk)),
        ),
        Row(
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: _authLine),
                  borderRadius: BorderRadius.circular(8)),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: countryCode,
                  borderRadius: BorderRadius.circular(8),
                  items: const [
                    DropdownMenuItem(value: '+61', child: Text('AU +61')),
                    DropdownMenuItem(value: '+1', child: Text('US +1')),
                    DropdownMenuItem(value: '+44', child: Text('UK +44')),
                    DropdownMenuItem(value: '+64', child: Text('NZ +64')),
                    DropdownMenuItem(value: '+91', child: Text('IN +91')),
                  ],
                  onChanged: (value) {
                    if (value != null) onCountryChanged(value);
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextFormField(
                controller: controller,
                keyboardType: TextInputType.phone,
                validator: (value) => value == null ||
                        value.replaceAll(RegExp(r'\D'), '').length < 6
                    ? 'Enter a valid phone number'
                    : null,
                decoration: InputDecoration(
                  hintText: 'Mobile number',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: _authLine)),
                  enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: _authLine)),
                  focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide:
                          const BorderSide(color: _authOrange, width: 1.5)),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _PrimaryAuthButton extends StatelessWidget {
  const _PrimaryAuthButton(
      {required this.label,
      required this.icon,
      required this.onPressed,
      this.isLoading = false,
      this.height = 52});

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool isLoading;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: FilledButton.icon(
        onPressed: isLoading ? null : onPressed,
        style: FilledButton.styleFrom(
            backgroundColor: _authOrange,
            foregroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
        icon: isLoading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : Icon(icon, size: 19),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _SocialAuthButton extends StatelessWidget {
  const _SocialAuthButton(
      {required this.label, required this.icon, required this.onPressed});

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
            foregroundColor: _authInk,
            side: const BorderSide(color: _authLine),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
        icon: Icon(icon, size: 26),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}

class _PasswordStrengthIndicator extends StatelessWidget {
  const _PasswordStrengthIndicator({required this.strength});

  final int strength;

  @override
  Widget build(BuildContext context) {
    final labels = ['Add a password', 'Weak', 'Fair', 'Good', 'Strong'];
    final colors = [
      _authLine,
      const Color(0xFFC64235),
      const Color(0xFFE39A27),
      const Color(0xFF57A56B),
      const Color(0xFF25834A)
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: List.generate(
              4,
              (index) => Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index == 3 ? 0 : 5),
                      decoration: BoxDecoration(
                          color:
                              index < strength ? colors[strength] : _authLine,
                          borderRadius: BorderRadius.circular(4)),
                    ),
                  )),
        ),
        const SizedBox(height: 5),
        Text(labels[strength],
            style: TextStyle(
                color: strength == 0 ? _authMuted : colors[strength],
                fontSize: 12,
                fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _PolicyTextButton extends StatelessWidget {
  const _PolicyTextButton({required this.label, required this.title});

  final String label;
  final String title;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: const Text(
              'Please refer to the current Delhi Nights policy published by the restaurant operator.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'))
          ],
        ),
      ),
      child: Text(label,
          style: const TextStyle(
              color: _authOrange,
              decoration: TextDecoration.underline,
              fontSize: 13)),
    );
  }
}

Future<void> _runSocialAuth(
  BuildContext context, {
  required bool apple,
  VoidCallback? onAuthenticated,
}) async {
  try {
    final auth = context.read<AuthProvider>();
    final success =
        apple ? await auth.signInWithApple() : await auth.signInWithGoogle();
    if (success && context.mounted) {
      if (onAuthenticated != null) {
        onAuthenticated();
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const EnhancedHomeScreen()),
          (_) => false,
        );
      }
    }
  } on FirebaseAuthException catch (error) {
    if (context.mounted) _showMessage(context, _authErrorMessage(error));
  } on SignInWithAppleAuthorizationException catch (error) {
    if (context.mounted && error.code != AuthorizationErrorCode.canceled) {
      _showMessage(context, 'Apple Sign-In could not be completed.');
    }
  } catch (error) {
    if (context.mounted) {
      _showMessage(
          context, 'Sign-in could not be completed. Please try again.');
    }
  }
}

String? _validateEmail(String? value) {
  if (value == null || value.trim().isEmpty) return 'Enter your email address';
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim())) {
    return 'Enter a valid email address';
  }
  return null;
}

String _e164Phone(String countryCode, String input) {
  final digits =
      input.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^0+'), '');
  return '$countryCode$digits';
}

int _passwordStrength(String password) {
  if (password.isEmpty) return 0;
  var score = 0;
  if (password.length >= 8) score++;
  if (RegExp(r'[A-Z]').hasMatch(password) &&
      RegExp(r'[a-z]').hasMatch(password)) {
    score++;
  }
  if (RegExp(r'\d').hasMatch(password)) score++;
  if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
  return score;
}

String _authErrorMessage(FirebaseAuthException error) {
  switch (error.code) {
    case 'invalid-email':
      return 'That email address is not valid.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Email or password is incorrect.';
    case 'email-already-in-use':
      return 'An account already uses this email. Sign in instead.';
    case 'weak-password':
      return 'Choose a stronger password.';
    case 'invalid-phone-number':
      return 'Enter a valid phone number with its country code.';
    case 'too-many-requests':
      return 'Too many attempts. Please wait a moment and try again.';
    case 'invalid-verification-code':
      return 'That verification code is incorrect.';
    case 'operation-not-allowed':
      return 'This sign-in method is not enabled yet. Please contact Delhi Nights.';
    case 'credential-already-in-use':
    case 'provider-already-linked':
      return 'This mobile number is already linked to another account. Sign in with that account.';
    case 'captcha-check-failed':
      return 'Verification check failed. Please try again.';
    case 'quota-exceeded':
      return 'SMS limit reached for now. Please try again later.';
    case 'session-expired':
    case 'invalid-verification-id':
      return 'That code has expired. Request a new code.';
    case 'network-request-failed':
      return 'Check your internet connection and try again.';
    default:
      return error.message ?? 'Authentication failed. Please try again.';
  }
}

void _showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
