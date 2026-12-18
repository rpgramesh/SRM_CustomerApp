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
  late final Animation<double> _dFade;
  late final Animation<double> _leafDraw;
  late final Animation<double> _nFade;
  late final Animation<double> _finalLogoFade;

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
    _dFade = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.05, 0.35, curve: Curves.easeOut)));
    _leafDraw = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.32, 0.62, curve: Curves.easeOutBack)));
    _nFade = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.58, 0.85, curve: Curves.easeOut)));
    _finalLogoFade = Tween<double>(begin: 0, end: 1).animate(CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.82, 1.0, curve: Curves.easeInOut)));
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
                  child: AnimatedBuilder(
                    animation: _leafController,
                    builder: (_, child) => Transform.rotate(
                      angle: _leafSwing.value * 0.35,
                      child: Transform.scale(
                        scale: 0.98 + (_leafPulse.value - 0.92) * 0.22,
                        child: child,
                      ),
                    ),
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
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (_, __) => Stack(
                        alignment: Alignment.center,
                        children: [
                          Opacity(
                            opacity: 1 - _finalLogoFade.value,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Opacity(
                                  opacity: _dFade.value,
                                  child: Transform.translate(
                                    offset: Offset(-18 * (1 - _dFade.value), 0),
                                    child: const Text('D',
                                        style: TextStyle(
                                            fontSize: 72,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xFFC8A86B))),
                                  ),
                                ),
                                Transform.scale(
                                  scale: _leafDraw.value.clamp(0.0, 1.0),
                                  child: Opacity(
                                    opacity: _leafDraw.value.clamp(0.0, 1.0),
                                    child: CustomPaint(
                                      size: const Size(34, 86),
                                      painter: _ChilliLeafPainter(),
                                    ),
                                  ),
                                ),
                                Opacity(
                                  opacity: _nFade.value,
                                  child: Transform.translate(
                                    offset: Offset(18 * (1 - _nFade.value), 0),
                                    child: const Text('N',
                                        style: TextStyle(
                                            fontSize: 72,
                                            fontWeight: FontWeight.w900,
                                            color: Color(0xFFC8A86B))),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Opacity(
                            opacity: _finalLogoFade.value,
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
                        ],
                      ),
                    ),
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
    final leaf = Path()
      ..moveTo(w * 0.58, h * 0.04)
      ..cubicTo(w * 0.95, h * 0.28, w * 0.88, h * 0.72, w * 0.28, h * 0.98)
      ..cubicTo(w * 0.52, h * 0.70, w * 0.58, h * 0.34, w * 0.58, h * 0.04)
      ..close();
    canvas.drawPath(leaf, Paint()..color = const Color(0xFF1E6B3A));
    final chilli = Path()
      ..moveTo(w * 0.52, h * 0.06)
      ..cubicTo(w * 0.80, h * 0.30, w * 0.66, h * 0.74, w * 0.14, h * 0.98)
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
    final stem = Paint()
      ..color = const Color(0xFF2E7D32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.55, h * 0.08)
          ..quadraticBezierTo(w * 0.62, 0, w * 0.80, h * 0.02),
        stem);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
