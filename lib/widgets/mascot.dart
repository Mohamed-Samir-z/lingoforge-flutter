import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'motion.dart';

/// مزاج التميمة — بيتبدّل فورًا حسب الحدث، من غير انتقالات تقيلة.
enum MascotMood {
  normal, // عادي
  happy, // إجابة صح / كلمة اتعلمت
  celebrating, // نتيجة اختبار / مستوى جديد / فوز كبير
  sleepy, // خامل على الشاشة الرئيسية
  sad, // إجابة غلط — عيون مدلدلة وفم مقلوب تشجيعًا للمستخدم
}

/// "لينجو" — بومة صغيرة ودودة، تميمة LingoForge الأصلية.
///
/// بديل خفيف عن خلفية التنين المتحركة في نسخة الويب (كانت تقيلة
/// وبتبطّأ التطبيق). البومة مرسومة بأشكال فيكتور بسيطة بـ
/// CustomPainter، وحركتها الوحيدة الرخيصة: اهتزاز خفيف لفوق وتحت
/// (bob) ورمشة عين كل شوية، وكلها جوه AnimationController واحد
/// خاص بالودجت دي وملفوفة في RepaintBoundary — فمفيش أي إعادة
/// رسم لشاشة كاملة ولا أنيميشن مستمر بره التميمة نفسها.
class LingoMascot extends StatefulWidget {
  final MascotMood mood;
  final double size;

  const LingoMascot({
    super.key,
    this.mood = MascotMood.normal,
    this.size = 80,
  });

  @override
  State<LingoMascot> createState() => _LingoMascotState();
}

class _LingoMascotState extends State<LingoMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تقليل الحركة: لينجو ثابت تمامًا (لا اهتزاز ولا رمشة).
    if (reducedMotionOf(context)) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final moodLabel = switch (widget.mood) {
      MascotMood.happy => rtl ? 'فرحان' : 'happy',
      MascotMood.celebrating => rtl ? 'بيحتفل' : 'celebrating',
      MascotMood.sleepy => rtl ? 'نعسان' : 'sleepy',
      MascotMood.sad => rtl ? 'زعلان' : 'sad',
      MascotMood.normal => rtl ? 'هادي' : 'calm',
    };
    return Semantics(
      image: true,
      label: rtl ? 'لينجو البومة، $moodLabel' : 'Lingo the owl, $moodLabel',
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              // اهتزاز خفيف: ±3 بكسل
              final bob = math.sin(t * 2 * math.pi) * 3;
              // رمشة قصيرة حوالين منتصف الدورة
              var eyeOpen = 1.0;
              if (t >= 0.45 && t <= 0.55) {
                final p = (t - 0.45) / 0.10;
                eyeOpen = 1.0 - 0.9 * math.sin(p * math.pi);
              }
              return Transform.translate(
                offset: Offset(0, bob),
                child: CustomPaint(
                  size: Size.square(widget.size),
                  painter: _OwlPainter(mood: widget.mood, eyeOpen: eyeOpen),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// رسم البومة بأشكال بسيطة. كل القياسات نسبية (من ١٠٠ وحدة).
class _OwlPainter extends CustomPainter {
  final MascotMood mood;
  final double eyeOpen; // 1 = عين مفتوحة، ~0.1 = بترمش

  _OwlPainter({required this.mood, required this.eyeOpen});

  static const _bodyColor = Color(0xFF26A69A);
  static const _wingColor = Color(0xFF00897B);
  static const _bellyColor = Color(0xFFE0F2F1);
  static const _beakColor = Color(0xFFFFA726);
  static const _dark = Color(0xFF263238);
  static const _cheekColor = Color(0xFFF48FB1);
  static const _hatColor = Color(0xFFFF7043);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 100;
    Offset p(double x, double y) => Offset(x * u, y * u);

    final celebrating = mood == MascotMood.celebrating;
    final happy = mood == MascotMood.happy || celebrating;
    final sleepy = mood == MascotMood.sleepy;
    final sad = mood == MascotMood.sad;

    // الرجلين
    final footPaint = Paint()..color = _beakColor;
    canvas.drawOval(
        Rect.fromCenter(center: p(40, 93), width: 12 * u, height: 6 * u),
        footPaint);
    canvas.drawOval(
        Rect.fromCenter(center: p(60, 93), width: 12 * u, height: 6 * u),
        footPaint);

    // الجناحات (مرفوعة لو بيحتفل)
    final wingPaint = Paint()..color = _wingColor;
    _drawWing(canvas, p(celebrating ? 10 : 15, celebrating ? 36 : 58), u,
        celebrating ? -0.7 : 0.35, wingPaint);
    _drawWing(canvas, p(celebrating ? 90 : 85, celebrating ? 36 : 58), u,
        celebrating ? 0.7 : -0.35, wingPaint);

    // الجسم
    canvas.drawOval(
      Rect.fromCenter(center: p(50, 56), width: 64 * u, height: 72 * u),
      Paint()..color = _bodyColor,
    );

    // ودان/خصل صغيرة فوق الراس
    final tuftPaint = Paint()..color = _bodyColor;
    for (final sign in [-1.0, 1.0]) {
      final path = Path()
        ..moveTo((50 + sign * 24) * u, 26 * u)
        ..lineTo((50 + sign * 30) * u, 10 * u)
        ..lineTo((50 + sign * 12) * u, 20 * u)
        ..close();
      canvas.drawPath(path, tuftPaint);
    }

    // البطن
    canvas.drawOval(
      Rect.fromCenter(center: p(50, 68), width: 40 * u, height: 42 * u),
      Paint()..color = _bellyColor,
    );

    // قبعة الحفلة عند الاحتفال
    if (celebrating) {
      final hat = Path()
        ..moveTo(50 * u, 2 * u)
        ..lineTo(37 * u, 24 * u)
        ..lineTo(63 * u, 24 * u)
        ..close();
      canvas.drawPath(hat, Paint()..color = _hatColor);
      canvas.drawCircle(p(50, 4), 4.5 * u, Paint()..color = _beakColor);
    }

    // الخدود الوردي عند الفرح
    if (happy) {
      final cheekPaint = Paint()..color = _cheekColor.withOpacity(0.55);
      canvas.drawCircle(p(27, 54), 5.5 * u, cheekPaint);
      canvas.drawCircle(p(73, 54), 5.5 * u, cheekPaint);
    }

    // العيون
    _drawEye(canvas, p(37, 42), u, happy: happy, sleepy: sleepy, sad: sad);
    _drawEye(canvas, p(63, 42), u, happy: happy, sleepy: sleepy, sad: sad);

    // المنقار + ابتسامة عند الفرح
    final beak = Path()
      ..moveTo(44 * u, 51 * u)
      ..lineTo(56 * u, 51 * u)
      ..lineTo(50 * u, 58 * u)
      ..close();
    canvas.drawPath(beak, Paint()..color = _beakColor);
    if (happy) {
      final smilePaint = Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * u
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(center: p(50, 56), width: 18 * u, height: 12 * u),
        0.15 * math.pi,
        0.7 * math.pi,
        false,
        smilePaint,
      );
    }

    // فم مقلوب (زعلان) تحت المنقار عند الإجابة الغلط
    if (sad) {
      final frownPaint = Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * u
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(center: p(50, 68), width: 16 * u, height: 11 * u),
        math.pi * 1.15,
        math.pi * 0.7,
        false,
        frownPaint,
      );
    }

    // "Zzz" عند النوم
    if (sleepy) {
      _drawText(canvas, 'Z', p(76, 8), 15 * u);
      _drawText(canvas, 'z', p(86, 0), 10 * u);
    }
  }

  void _drawWing(
      Canvas canvas, Offset center, double u, double rotation, Paint paint) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: 16 * u, height: 34 * u),
      paint,
    );
    canvas.restore();
  }

  void _drawEye(Canvas canvas, Offset center, double u,
      {required bool happy, required bool sleepy, bool sad = false}) {
    if (sad) {
      // عيون مدلدلة زعلانة: قوس لتحت (∪) أوطى شوية من العادي
      final paint = Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8 * u
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(
            center: center + Offset(0, 2.5 * u), width: 14 * u, height: 10 * u),
        math.pi * 0.12,
        math.pi * 0.76,
        false,
        paint,
      );
      return;
    }
    if (happy) {
      // عيون مقفولة مبسوطة: قوس لفوق (∩)
      final paint = Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * u
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(center: center, width: 15 * u, height: 13 * u),
        math.pi * 1.08,
        math.pi * 0.84,
        false,
        paint,
      );
      return;
    }
    if (sleepy) {
      // عيون مقفولة نايمة: قوس لتحت (∪ خفيف)
      final paint = Paint()
        ..color = _dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * u
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCenter(center: center, width: 14 * u, height: 10 * u),
        math.pi * 0.15,
        math.pi * 0.7,
        false,
        paint,
      );
      return;
    }
    // عين عادية: بياض + بؤبؤ، وارتفاعها بيقل مع الرمشة
    final open = eyeOpen.clamp(0.08, 1.0);
    canvas.drawOval(
      Rect.fromCenter(center: center, width: 21 * u, height: 23 * u * open),
      Paint()..color = Colors.white,
    );
    if (open > 0.35) {
      canvas.drawCircle(center, 5.2 * u, Paint()..color = _dark);
      canvas.drawCircle(center + Offset(1.8 * u, -1.8 * u), 1.7 * u,
          Paint()..color = Colors.white);
    }
  }

  void _drawText(Canvas canvas, String text, Offset offset, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: const Color(0xFF5C6BC0),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(_OwlPainter oldDelegate) {
    return oldDelegate.mood != mood || oldDelegate.eyeOpen != eyeOpen;
  }
}
