import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../widgets/auth_wrapper.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  late final VideoPlayerController _controller;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.asset('assets/videos/dn_splash_green_v2.mp4')
      ..setLooping(false)
      ..setVolume(0)
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() {});
        _controller.play();
      });
    _controller.addListener(() {
      final v = _controller.value;
      if (!_navigated &&
          v.isInitialized &&
          v.duration > Duration.zero &&
          v.position >= v.duration - const Duration(milliseconds: 120)) {
        _goNext();
      }
    });
    Future<void>.delayed(const Duration(seconds: 8), _goNext);
  }

  void _goNext() {
    if (!mounted || _navigated) return;
    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 400),
        pageBuilder: (_, __, ___) => const AuthWrapper(),
        transitionsBuilder: (_, a, __, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    // Full animation always visible: width capped, aspect ratio preserved,
    // no square crop and no clipping box. Background matches video exactly.
    final videoWidth = math.min(screenWidth * 0.82, 560.0);
    final aspectRatio = _controller.value.isInitialized &&
            _controller.value.aspectRatio > 0
        ? _controller.value.aspectRatio
        : 1002 / 818;
    return Scaffold(
      backgroundColor: const Color(0xFF173D2A),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: videoWidth,
                  child: AspectRatio(
                    aspectRatio: aspectRatio,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_controller.value.isInitialized)
                          VideoPlayer(_controller),
                        // Blend video edges into scaffold green (#173D2A)
                        // so no inner box edge is visible.
                        const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: [0, 0.07, 0.93, 1],
                                colors: [
                                  Color(0xFF173D2A),
                                  Color(0x00173D2A),
                                  Color(0x00173D2A),
                                  Color(0xFF173D2A),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.centerLeft,
                                end: Alignment.centerRight,
                                stops: [0, 0.07, 0.93, 1],
                                colors: [
                                  Color(0xFF173D2A),
                                  Color(0x00173D2A),
                                  Color(0x00173D2A),
                                  Color(0xFF173D2A),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'DELHI NIGHTS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Taste the Tradition',
                  style: TextStyle(
                    color: Color(0xFFC9A227),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 42),
                SizedBox(
                  width: 150,
                  child: LinearProgressIndicator(
                    minHeight: 4,
                    color: const Color(0xFFC9A227),
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
