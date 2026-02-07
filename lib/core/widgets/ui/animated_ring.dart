import 'dart:math';
import 'package:flutter/material.dart';

class AnimatedRing extends StatefulWidget {
  final bool isSafe;
  final double size;
  final Widget child;

  const AnimatedRing({
    super.key,
    required this.isSafe,
    required this.size,
    required this.child,
  });

  @override
  State<AnimatedRing> createState() => _AnimatedRingState();
}

class _AnimatedRingState extends State<AnimatedRing> with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: Size(widget.size, widget.size),
          painter: _RingPainter(
            progress: _controller.value,
            color: widget.isSafe ? const Color(0xFF2ECC71) : const Color(0xFFE74C3C),
            secondaryColor: widget.isSafe ? const Color(0xFF3498DB) : const Color(0xFFA93226),
          ),
          child: Container(
             width: widget.size,
             height: widget.size,
             alignment: Alignment.center,
             child: widget.child,
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color secondaryColor;

  _RingPainter({
    required this.progress,
    required this.color,
    required this.secondaryColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 10;
    
    // Background Ring
    final bgPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..color = Colors.grey.withOpacity(0.1)
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    // Active Gradient Ring
    final rect = Rect.fromCircle(center: center, radius: radius);
    final gradient = SweepGradient(
      startAngle: 0.0,
      endAngle: pi * 2,
      colors: [color, secondaryColor, color],
      stops: const [0.0, 0.5, 1.0],
      transform: GradientRotation(progress * pi * 2),
    );

    final activePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..shader = gradient.createShader(rect)
      ..strokeCap = StrokeCap.round;

    // Draw an arc instead of full circle to make it look like a scanner if desired,
    // but the design asks for a circular chart. We'll draw a full ring for "System Status".
    // For effect, we can have a second ring pulsing or rotating.
    
    canvas.drawArc(rect, -pi / 2, 2 * pi, false, activePaint);
    
    // Glow effect (Subtle)
    final glowPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..color = color.withOpacity(0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      
    canvas.drawArc(rect, -pi / 2, 2 * pi, false, glowPaint);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
     return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
