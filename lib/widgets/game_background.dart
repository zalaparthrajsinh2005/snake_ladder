import 'package:flutter/material.dart';

/// A premium, game-themed background featuring deep navy/purple gradient,
/// soft ambient glowing orbs, and subtle decorative board lattice lines.
class PremiumGameBackground extends StatelessWidget {
  final Widget child;

  const PremiumGameBackground({
    super.key,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0D0A1A), // Midnight obsidian
            Color(0xFF15102E), // Deep royal indigo
            Color(0xFF090715), // Dark navy
          ],
          stops: [0.0, 0.55, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Ambient Glow Orb 1 (Top Left - Royal Purple)
          Positioned(
            top: -100,
            left: -100,
            child: Container(
              width: 380,
              height: 380,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF6C5CE7).withValues(alpha: 0.22),
                    const Color(0xFF6C5CE7).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),

          // Ambient Glow Orb 2 (Bottom Right - Electric Azure)
          Positioned(
            bottom: -120,
            right: -120,
            child: Container(
              width: 440,
              height: 440,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF3A86FF).withValues(alpha: 0.16),
                    const Color(0xFF3A86FF).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),

          // Ambient Glow Orb 3 (Top Right - Warm Gold Glimmer)
          Positioned(
            top: 40,
            right: -80,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFFD166).withValues(alpha: 0.08),
                    const Color(0xFFFFD166).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),

          // Subtle Decorative Board Lattice Pattern
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _BoardLatticePatternPainter(),
              ),
            ),
          ),

          // Foreground Content
          child,
        ],
      ),
    );
  }
}

/// Draws very faint, elegant board grid lines and diamond markers
class _BoardLatticePatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.025)
      ..strokeWidth = 1.0;

    final dotPaint = Paint()
      ..color = const Color(0xFFFFD166).withValues(alpha: 0.06)
      ..style = PaintingStyle.fill;

    const double step = 60.0;

    // Draw faint grid
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }

    // Draw subtle decorative intersection diamonds
    for (double x = step; x < size.width; x += step * 2) {
      for (double y = step; y < size.height; y += step * 2) {
        canvas.drawCircle(Offset(x, y), 1.8, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
