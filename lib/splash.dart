import 'dart:async';
import 'package:flutter/material.dart';
import 'login_screen.dart';
import 'widgets/game_background.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _logoScale;
  late Animation<double> _logoOpacity;
  late Animation<double> _titleOpacity;
  late Animation<Offset> _titleSlide;
  late Animation<double> _taglineOpacity;
  late Animation<double> _loaderOpacity;

  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );

    // Staggered Animation Sequence:
    // 0.0 - 0.45 (~0.0s - 1.08s): Logo scales and fades in
    _logoScale = Tween<double>(begin: 0.65, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOutBack),
      ),
    );
    _logoOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.35, curve: Curves.easeIn),
      ),
    );

    // 0.35 - 0.65 (~0.84s - 1.56s): Title fades and slides up
    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.35, 0.65, curve: Curves.easeOut),
      ),
    );
    _titleSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.35, 0.65, curve: Curves.easeOutCubic),
      ),
    );

    // 0.60 - 0.85 (~1.44s - 2.04s): Tagline fades in
    _taglineOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.60, 0.85, curve: Curves.easeIn),
      ),
    );

    // 0.80 - 1.00 (~1.92s - 2.40s): Loading indicator appears
    _loaderOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.80, 1.0, curve: Curves.easeIn),
      ),
    );

    _animController.forward();

    // Automatically navigate to Login Screen after ~3 seconds
    _navigationTimer = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (context, anim, secAnim) => const LoginScreen(),
            transitionsBuilder: (context, anim, secAnim, child) {
              return FadeTransition(opacity: anim, child: child);
            },
            transitionDuration: const Duration(milliseconds: 600),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PremiumGameBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: AnimatedBuilder(
                animation: _animController,
                builder: (context, child) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // ==========================================
                        // 1. PREMIUM LOGO CONTAINER WITH GLOW
                        // ==========================================
                        FadeTransition(
                          opacity: _logoOpacity,
                          child: ScaleTransition(
                            scale: _logoScale,
                            child: Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF281E52),
                                    Color(0xFF140F30),
                                  ],
                                ),
                                border: Border.all(
                                  color: const Color(0xFFFFD166).withValues(alpha: 0.45),
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF6C5CE7).withValues(alpha: 0.45),
                                    blurRadius: 36,
                                    spreadRadius: 4,
                                    offset: const Offset(0, 8),
                                  ),
                                  BoxShadow(
                                    color: const Color(0xFFFFD166).withValues(alpha: 0.20),
                                    blurRadius: 20,
                                    spreadRadius: 1,
                                    offset: const Offset(0, -2),
                                  ),
                                ],
                              ),
                              padding: const EdgeInsets.all(18),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(90),
                                child: Image.asset(
                                  "assets/images/logo.png",
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 36),

                        // ==========================================
                        // 2. STAGGERED GAME TITLE
                        // ==========================================
                        SlideTransition(
                          position: _titleSlide,
                          child: FadeTransition(
                            opacity: _titleOpacity,
                            child: Column(
                              children: [
                                // Golden accent badge
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFD166).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFFFFD166).withValues(alpha: 0.35),
                                      width: 1,
                                    ),
                                  ),
                                  child: const Text(
                                    "ROYAL EDITION",
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 2.0,
                                      color: Color(0xFFFFD166),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  "SNAKE & LADDER",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 34,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 2.2,
                                    color: Colors.white,
                                    shadows: [
                                      Shadow(
                                        color: Color(0xFF6C5CE7),
                                        blurRadius: 16,
                                        offset: Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // ==========================================
                        // 3. ELEGANT TAGLINE
                        // ==========================================
                        FadeTransition(
                          opacity: _taglineOpacity,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 24,
                                height: 1.2,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Colors.transparent,
                                      const Color(0xFFFFD166).withValues(alpha: 0.8),
                                    ],
                                  ),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 10),
                                child: Text(
                                  "Roll • Climb • Conquer",
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: 1.4,
                                    color: Color(0xFFB8B4D9),
                                  ),
                                ),
                              ),
                              Container(
                                width: 24,
                                height: 1.2,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      const Color(0xFFFFD166).withValues(alpha: 0.8),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 54),

                        // ==========================================
                        // 4. ANIMATED GAME LOADER
                        // ==========================================
                        FadeTransition(
                          opacity: _loaderOpacity,
                          child: Column(
                            children: [
                              _PulsingGameDots(),
                              const SizedBox(height: 14),
                              Text(
                                "STARTING GAME...",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 2.5,
                                  color: Colors.white.withValues(alpha: 0.65),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A subtle, professional 3-dot pulsing loading indicator
class _PulsingGameDots extends StatefulWidget {
  @override
  State<_PulsingGameDots> createState() => _PulsingGameDotsState();
}

class _PulsingGameDotsState extends State<_PulsingGameDots>
    with SingleTickerProviderStateMixin {
  late AnimationController _dotController;

  @override
  void initState() {
    super.initState();
    _dotController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat();
  }

  @override
  void dispose() {
    _dotController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _dotController,
      builder: (context, child) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (index) {
            final delay = index * 0.25;
            final progress = (_dotController.value + delay) % 1.0;
            final scale = 0.5 + 0.5 * (1.0 - (progress - 0.5).abs() * 2);
            final opacity = 0.35 + 0.65 * (1.0 - (progress - 0.5).abs() * 2);

            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 5),
              width: 9 * scale,
              height: 9 * scale,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: index == 1
                    ? const Color(0xFFFFD166).withValues(alpha: opacity)
                    : const Color(0xFF6C5CE7).withValues(alpha: opacity),
                boxShadow: [
                  BoxShadow(
                    color: index == 1
                        ? const Color(0xFFFFD166).withValues(alpha: 0.4 * opacity)
                        : const Color(0xFF6C5CE7).withValues(alpha: 0.4 * opacity),
                    blurRadius: 6,
                  ),
                ],
              ),
            );
          }),
        );
      },
    );
  }
}