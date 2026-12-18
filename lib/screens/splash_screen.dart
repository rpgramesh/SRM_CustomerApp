import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../widgets/auth_wrapper.dart';

/// Animated Delhi Nights logo splash shown on app launch.
/// Entrance + gentle float converted from CSS spicyEntrance/gentleFloat.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entrance;
  late final AnimationController _float;
  late final Animation<double> _textFade;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _float = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    _textFade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _entrance, curve: Curves.easeOut),
    );
    _entrance.forward().whenComplete(() {
      if (mounted) _float.repeat(reverse: true);
    });
    Future<void>.delayed(const Duration(milliseconds: 3000), () {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 450),
          pageBuilder: (_, __, ___) => const AuthWrapper(),
          transitionsBuilder: (_, animation, __, child) =>
              FadeTransition(opacity: animation, child: child),
        ),
      );
    });
  }

  @override
  void dispose() {
    _entrance.dispose();
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF173D2A),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1E4D35), Color(0xFF102B1D)],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedBuilder(
                animation: Listenable.merge([_entrance, _float]),
                builder: (_, child) {
                  final t = Curves.easeOutCubic.transform(_entrance.value);
                  // spicyEntrance keyframes: 0% y-60 scale.8 rotate-10,
                  // 70% y10 scale1.05 rotate3, 100% y0 scale1 rotate0.
                  double y;
                  double scale;
                  double degrees;
                  if (t < 0.7) {
                    final k = t / 0.7;
                    y = -60 + 70 * k;
                    scale = 0.8 + 0.25 * k;
                    degrees = -10 + 13 * k;
                  } else {
                    final k = (t - 0.7) / 0.3;
                    y = 10 - 10 * k;
                    scale = 1.05 - 0.05 * k;
                    degrees = 3 - 3 * k;
                  }
                  // gentleFloat: y 0 to -8, orange glow shadow.
                  final floatK = _entrance.isCompleted
                      ? Curves.easeInOut.transform(_float.value)
                      : 0.0;
                  return Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, y - 8 * floatK),
                      child: Transform.rotate(
                        angle: degrees * math.pi / 180,
                        child: Transform.scale(
                          scale: scale,
                          child: Container(
                            width: 200,
                            height: 200,
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF7F3EF),
                              shape: BoxShape.circle,
                              border: Border.all(
                                  color: const Color(0xFFC9A227), width: 3),
                              boxShadow: [
                                BoxShadow(
                                  color: Color.lerp(
                                    Colors.black.withValues(alpha: 0.10),
                                    const Color(0xFFE66E1E)
                                        .withValues(alpha: 0.25),
                                    floatK,
                                  )!,
                                  blurRadius: 6 + 12 * floatK,
                                  offset: Offset(0, 4 + 8 * floatK),
                                ),
                              ],
                            ),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  );
                },
                child: Image.asset(
                  'assets/images/delhinightslogo.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.restaurant,
                    size: 76,
                    color: Color(0xFF173D2A),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              FadeTransition(
                opacity: _textFade,
                child: const Column(
                  children: [
                    Text(
                      'DELHI NIGHTS',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Taste the Tradition',
                      style: TextStyle(
                        color: Color(0xFFC9A227),
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 42),
              FadeTransition(
                opacity: _textFade,
                child: SizedBox(
                  width: 150,
                  child: LinearProgressIndicator(
                    minHeight: 4,
                    color: const Color(0xFFC9A227),
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(99),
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
