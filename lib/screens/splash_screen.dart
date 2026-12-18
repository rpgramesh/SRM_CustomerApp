import 'package:flutter/material.dart';

import '../widgets/auth_wrapper.dart';

/// Animated Delhi Nights logo splash shown on app launch.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _logoScale;
  late final Animation<double> _fade;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;
  late final AnimationController _leafController;
  late final Animation<double> _leafSwing;
  late final Animation<double> _leafPulse;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );
    _logoScale = Tween<double>(begin: 0.55, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _fade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
          parent: _controller,
          curve: const Interval(0, 0.45, curve: Curves.easeOut)),
    );
    _textFade = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
          parent: _controller,
          curve: const Interval(0.35, 0.8, curve: Curves.easeOut)),
    );
    _textSlide = Tween<Offset>(begin: const Offset(0, 0.35), end: Offset.zero)
        .animate(CurvedAnimation(
            parent: _controller,
            curve: const Interval(0.35, 0.85, curve: Curves.easeOutCubic)));
    _leafController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _leafSwing = Tween<double>(begin: -0.14, end: 0.14).animate(
      CurvedAnimation(parent: _leafController, curve: Curves.easeInOut),
    );
    _leafPulse = Tween<double>(begin: 0.92, end: 1.10).animate(
      CurvedAnimation(parent: _leafController, curve: Curves.easeInOut),
    );
    _controller.forward();
    Future<void>.delayed(const Duration(milliseconds: 2600), () {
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
    _controller.dispose();
    _leafController.dispose();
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
              FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: _logoScale,
                  child: Container(
                    width: 168,
                    height: 168,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF7F3EF),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFC9A227), width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 28,
                          offset: const Offset(0, 14),
                        ),
                      ],
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Image.asset(
                          'assets/images/delhinightslogo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                            Icons.restaurant,
                            size: 76,
                            color: Color(0xFF173D2A),
                          ),
                        ),
                        AnimatedBuilder(
                          animation: _leafController,
                          builder: (_, __) => Transform.rotate(
                            angle: _leafSwing.value,
                            child: Transform.scale(
                              scale: _leafPulse.value,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFF59E0B)
                                          .withValues(alpha: 0.45),
                                      blurRadius: 22,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: CustomPaint(
                                  size: const Size(54, 96),
                                  painter: _ChilliLeafPainter(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 28),
              FadeTransition(
                opacity: _textFade,
                child: SlideTransition(
                  position: _textSlide,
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

class _ChilliLeafPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Green leaf side
    final leaf = Path()
      ..moveTo(w * 0.58, h * 0.04)
      ..cubicTo(w * 0.92, h * 0.28, w * 0.86, h * 0.72, w * 0.30, h * 0.98)
      ..cubicTo(w * 0.52, h * 0.70, w * 0.58, h * 0.34, w * 0.58, h * 0.04)
      ..close();
    canvas.drawPath(
        leaf, Paint()..color = const Color(0xFF1E6B3A));
    // Orange chilli body
    final chilli = Path()
      ..moveTo(w * 0.52, h * 0.06)
      ..cubicTo(w * 0.78, h * 0.30, w * 0.66, h * 0.74, w * 0.16, h * 0.98)
      ..cubicTo(w * 0.40, h * 0.68, w * 0.46, h * 0.32, w * 0.52, h * 0.06)
      ..close();
    canvas.drawPath(
        chilli,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFF8A3D), Color(0xFFE64A19)],
          ).createShader(Rect.fromLTWH(0, 0, w, h)));
    // Stem
    final stem = Paint()
      ..color = const Color(0xFF2E7D32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.55, h * 0.08)
          ..quadraticBezierTo(w * 0.62, h * 0.0, w * 0.78, h * 0.02),
        stem);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
