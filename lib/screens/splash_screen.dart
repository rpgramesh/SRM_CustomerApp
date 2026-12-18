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
      duration: const Duration(milliseconds: 1800),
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
    Future<void>.delayed(const Duration(milliseconds: 5500), () {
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
      backgroundColor: const Color(0xFF191D24),
      body: Center(
        child: AnimatedBuilder(
          animation: _entrance,
          builder: (_, __) {
            final t = _entrance.value;
            final dOpacity = (t / 0.35).clamp(0.0, 1.0);
            final nOpacity = ((t - 0.25) / 0.35).clamp(0.0, 1.0);
            final chilliT = ((t - 0.45) / 0.45).clamp(0.0, 1.0);
            final chilliY = -70 * (1 - Curves.bounceOut.transform(chilliT));
            return SizedBox(
              width: 520,
              height: 380,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    bottom: 28,
                    child: Opacity(
                      opacity: chilliT * 0.55,
                      child: Container(
                        width: 110, height: 18,
                        decoration: const BoxDecoration(
                          color: Colors.black,
                          borderRadius: BorderRadius.all(Radius.elliptical(110, 18)),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Opacity(
                        opacity: dOpacity,
                        child: Transform.translate(
                          offset: Offset(-24 * (1 - dOpacity), 0),
                          child: const Text('D',
                              style: TextStyle(
                                  fontSize: 230,
                                  height: 1,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFC8A86B))),
                        ),
                      ),
                      const SizedBox(width: 92),
                      Opacity(
                        opacity: nOpacity,
                        child: Transform.translate(
                          offset: Offset(24 * (1 - nOpacity), 0),
                          child: const Text('N',
                              style: TextStyle(
                                  fontSize: 230,
                                  height: 1,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFFC8A86B))),
                        ),
                      ),
                    ],
                  ),
                  Opacity(
                    opacity: chilliT,
                    child: Transform.translate(
                      offset: Offset(0, chilliY),
                      child: CustomPaint(
                        size: const Size(190, 300),
                        painter: _VideoChilliPainter(),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VideoChilliPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    Path body(double inset) => Path()
      ..moveTo(w * (0.58 - inset), h * 0.16)
      ..cubicTo(w * (0.92 - inset), h * 0.34, w * (0.82 - inset), h * 0.72,
          w * (0.16 + inset), h * 0.98)
      ..cubicTo(w * (0.38 + inset), h * 0.70, w * (0.46 + inset), h * 0.36,
          w * (0.58 - inset), h * 0.16)
      ..close();
    canvas.drawPath(body(0), Paint()..color = const Color(0xFF14532D));
    canvas.drawPath(body(0.10), Paint()..color = const Color(0xFFF3E3B3));
    canvas.drawPath(body(0.19), Paint()..color = const Color(0xFFF06423));
    final stem = Paint()
      ..color = const Color(0xFF14532D)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.60, h * 0.17)
        ..quadraticBezierTo(w * 0.62, h * 0.03, w * 0.42, h * 0.015),
      stem,
    );
    final highlight = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.58, h * 0.15)
        ..quadraticBezierTo(w * 0.58, h * 0.05, w * 0.44, h * 0.025),
      highlight,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
      duration: const Duration(milliseconds: 1800),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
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
