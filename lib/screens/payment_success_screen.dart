import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';

class PaymentSuccessScreen extends StatelessWidget {
  const PaymentSuccessScreen({super.key});

  static const Color _orange = Color(0xFFFF4F12);
  static const Color _green = Color(0xFF31B956);
  static const Color _ink = Color(0xFF242424);
  static const Color _muted = Color(0xFF9E9E9E);

  void _returnHome(BuildContext context) {
    Navigator.of(context).pushNamedAndRemoveUntil(
      '/homeScreen',
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _returnHome(context);
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: 'Back to home',
                  onPressed: () => _returnHome(context),
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: _ink,
                    size: 23,
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 124,
                            height: 124,
                            decoration: const BoxDecoration(
                              color: _green,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 82,
                            ),
                          ),
                          const SizedBox(height: 48),
                          const Text(
                            'Payment Successful!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _green,
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 24),
                          const Text(
                            'Your order has been placed successfully.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _muted,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 72),
                          SizedBox(
                            width: 286,
                            height: 78,
                            child: ElevatedButton.icon(
                              onPressed: () => _returnHome(context),
                              icon: const Icon(
                                Icons.add_shopping_cart_rounded,
                                size: 23,
                              ),
                              label: const Text('Start New Order'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _orange,
                                foregroundColor: Colors.white,
                                elevation: 3,
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            width: 200,
                            height: 76,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final authProvider =
                                    context.read<AuthProvider>();
                                await authProvider.signOut();
                                if (!context.mounted) return;
                                Navigator.of(context).pushNamedAndRemoveUntil(
                                  '/landingScreen',
                                  (route) => false,
                                );
                              },
                              icon: const Icon(Icons.logout_rounded, size: 22),
                              label: const Text('Logout'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _orange,
                                side: const BorderSide(
                                  color: Color(0xFF85808B),
                                  width: 1,
                                ),
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(fontSize: 16),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
