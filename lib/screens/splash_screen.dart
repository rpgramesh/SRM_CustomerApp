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
              const AnimatedDnLogo(width: 200),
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

class AnimatedDnLogo extends StatefulWidget {
  final double width;

  const AnimatedDnLogo({
    super.key,
    this.width = 200,
  });

  @override
  State<AnimatedDnLogo> createState() => _AnimatedDnLogoState();
}

class _AnimatedDnLogoState extends State<AnimatedDnLogo>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _floatController;
  late final Animation<double> _opacityAnimation;
  late final Animation<double> _dropAnimation;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _rotateAnimation;
  late final Animation<double> _floatAnimation;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeOut),
      ),
    );
    _dropAnimation = Tween<double>(begin: -60.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Curves.bounceOut,
      ),
    );
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Curves.easeOutBack,
      ),
    );
    _rotateAnimation =
        Tween<double>(begin: -10 * (math.pi / 180), end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Curves.easeOutBack,
      ),
    );
    _floatAnimation = Tween<double>(begin: 0.0, end: -8.0).animate(
      CurvedAnimation(
        parent: _floatController,
        curve: Curves.easeInOut,
      ),
    );
    _entranceController.forward().then((_) {
      if (mounted) {
        _floatController.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_entranceController, _floatController]),
      builder: (context, child) {
        final totalYOffset = _dropAnimation.value + _floatAnimation.value;
        final floatProgress = _floatController.value;
        return Opacity(
          opacity: _opacityAnimation.value,
          child: Transform.translate(
            offset: Offset(0, totalYOffset),
            child: Transform.rotate(
              angle: _rotateAnimation.value,
              child: Transform.scale(
                scale: _scaleAnimation.value,
                child: Container(
                  width: widget.width,
                  height: widget.width,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F3EF),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFC9A227), width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFE66E1E).withValues(
                          alpha: 0.1 + (0.15 * floatProgress),
                        ),
                        blurRadius: 8 + (8 * floatProgress),
                        spreadRadius: -10,
                        offset: Offset(0, 6 + (6 * floatProgress)),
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
        width: widget.width,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.restaurant,
          size: 76,
          color: Color(0xFF173D2A),
        ),
      ),
    );
  }
}
