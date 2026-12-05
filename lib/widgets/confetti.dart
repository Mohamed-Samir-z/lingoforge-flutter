import 'dart:math';

import 'package:flutter/material.dart';

/// احتفال خفيف بقصاصات ورق ملوّنة بتقع من فوق — مرسوم برمجيًا
/// (حوالي 45 قصاصة، أنيميشن واحدة 1.6 ثانية) من غير أي مكتبات
/// أو أصول تقيلة. بيتلعب مرة واحدة لما يظهر.
class ConfettiCelebration extends StatefulWidget {
  final Widget child;

  const ConfettiCelebration({super.key, required this.child});

  @override
  State<ConfettiCelebration> createState() => _ConfettiCelebrationState();
}

class _Particle {
  final double x; // 0..1
  final double delay; // 0..0.3
  final double speed; // 0.7..1.3
  final double size; // 5..10
  final double drift; // -0.05..0.05
  final double spin; // سرعة اللف
  final Color color;
  final bool circle;

  const _Particle({
    required this.x,
    required this.delay,
    required this.speed,
    required this.size,
    required this.drift,
    required this.spin,
    required this.color,
    required this.circle,
  });
}

class _ConfettiCelebrationState extends State<ConfettiCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Particle> _particles;

  static const _colors = [
    Color(0xFF6C4CF1), // بنفسجي العلامة
    Color(0xFF14B8A6), // تركوازي العلامة
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF3B82F6),
  ];

  @override
  void initState() {
    super.initState();
    final rnd = Random(42);
    _particles = List.generate(45, (i) {
      return _Particle(
        x: rnd.nextDouble(),
        delay: rnd.nextDouble() * 0.3,
        speed: 0.7 + rnd.nextDouble() * 0.6,
        size: 5 + rnd.nextDouble() * 5,
        drift: (rnd.nextDouble() - 0.5) * 0.1,
        spin: 1 + rnd.nextDouble() * 3,
        color: _colors[i % _colors.length],
        circle: rnd.nextBool(),
      );
    });
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // احترام تقليل الحركة: مفيش قصاصات متحركة أصلًا.
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 1;
    } else if (!_started) {
      _started = true;
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  if (_controller.isCompleted) return const SizedBox.shrink();
                  return CustomPaint(
                    painter: _ConfettiPainter(_particles, _controller.value),
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final List<_Particle> particles;
  final double t;

  _ConfettiPainter(this.particles, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in particles) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final fall = Curves.easeIn.transform(local) * p.speed;
      final y = fall * (size.height + 40) - 20;
      final x = (p.x + p.drift * local) * size.width;
      final fade = local > 0.8 ? (1 - local) / 0.2 : 1.0;
      paint.color = p.color.withOpacity(0.9 * fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * local * pi);
      if (p.circle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
              center: Offset.zero, width: p.size, height: p.size * 0.6),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter oldDelegate) => oldDelegate.t != t;
}
