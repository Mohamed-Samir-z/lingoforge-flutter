import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'motion.dart';

/// رسم فيكتوري للعبة الرجل المشنوق مع حركة تأرجح حقيقية: الشخصية
/// بتتأرجح يمين وشمال من نقطة تعليق الحبل كأنها متعلقة فعلًا،
/// وليها وشّ (عينين وفم) تعبيراته بتتغير مع الغلطات — وفي الخسارة
/// العينين بتبقى علامات X.
/// تُرسم المشنقة دائمًا، وتظهر أجزاء الجسم تدريجيًا مع الغلطات:
/// ١=الرأس، ٢=الجسم، ٣=الذراع اليسرى، ٤=الذراع اليمنى، ٥=الساق اليسرى، ٦=الساق اليمنى.
class HangmanFigure extends StatefulWidget {
  final int wrongGuesses;
  final int maxGuesses;
  final bool finished;
  final bool won;

  const HangmanFigure({
    super.key,
    required this.wrongGuesses,
    this.maxGuesses = 6,
    this.finished = false,
    this.won = false,
  });

  @override
  State<HangmanFigure> createState() => _HangmanFigureState();
}

class _HangmanFigureState extends State<HangmanFigure>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sway = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // تقليل الحركة: مفيش تأرجح مستمر.
    if (reducedMotionOf(context)) {
      _sway.stop();
      _sway.value = 0.5; // زاوية صفر = وضع مستقيم
    } else if (!_sway.isAnimating) {
      _sway.repeat(reverse: true);
    }
  }

  late final Animation<double> _curve =
      CurvedAnimation(parent: _sway, curve: Curves.easeInOut);

  @override
  void dispose() {
    _sway.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final max = widget.maxGuesses <= 0 ? 6 : widget.maxGuesses;
    final parts = ((widget.wrongGuesses / max) * 6).round().clamp(0, 6);
    final dead = widget.finished && !widget.won;
    // سعة التأرجح: هادية في اللعب، وبتزيد مع الخطر، وأوسع بعد الخسارة
    final amplitude = dead ? 0.15 : (widget.won ? 0.02 : 0.045 + parts * 0.009);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final label = rtl
        ? 'رسم المشنقة: ${widget.wrongGuesses} من $max محاولات خاطئة'
        : 'Hangman figure: ${widget.wrongGuesses} of $max wrong guesses';
    // الاتجاه LTR دائمًا داخل هذا العنصر حتى لا تنقلب الرسمة في واجهة عربية.
    return Semantics(
      image: true,
      label: label,
      child: ExcludeSemantics(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SizedBox(
            width: 180,
            height: 200,
            child: AnimatedBuilder(
              animation: _curve,
              builder: (context, _) => CustomPaint(
                painter: _HangmanPainter(
                  parts: parts,
                  gallowsColor: scheme.primary,
                  figureColor: scheme.error,
                  swayAngle: (_curve.value * 2 - 1) *
                      amplitude *
                      (parts == 0 && !dead ? 0.4 : 1),
                  dead: dead,
                  won: widget.finished && widget.won,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HangmanPainter extends CustomPainter {
  final int parts;
  final Color gallowsColor;
  final Color figureColor;
  final double swayAngle;
  final bool dead;
  final bool won;

  _HangmanPainter({
    required this.parts,
    required this.gallowsColor,
    required this.figureColor,
    required this.swayAngle,
    required this.dead,
    required this.won,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gallowsPaint = Paint()
      ..color = gallowsColor
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final ropePaint = Paint()
      ..color = gallowsColor
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final figurePaint = Paint()
      ..color = figureColor
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // المشنقة: القاعدة والعمود والعارضة — ثابتة دائمًا.
    canvas.drawLine(
        const Offset(15, 190), const Offset(105, 190), gallowsPaint);
    canvas.drawLine(const Offset(35, 190), const Offset(35, 15), gallowsPaint);
    canvas.drawLine(const Offset(35, 15), const Offset(125, 15), gallowsPaint);
    canvas.drawLine(const Offset(35, 40), const Offset(60, 15), gallowsPaint);

    // من هنا كل حاجة بتتأرجح حوالين نقطة تعليق الحبل (125, 15)
    canvas.save();
    canvas.translate(125, 15);
    canvas.rotate(swayAngle);
    canvas.translate(-125, -15);

    canvas.drawLine(const Offset(125, 15), const Offset(125, 42), ropePaint);

    const headCenter = Offset(125, 58);
    const neckY = 74.0;
    const bodyBottomY = 118.0;

    if (parts >= 1) {
      canvas.drawCircle(headCenter, 16, figurePaint);
      _drawFace(canvas);
    }
    if (parts >= 2) {
      canvas.drawLine(const Offset(125, neckY), const Offset(125, bodyBottomY),
          figurePaint);
    }
    if (parts >= 3) {
      canvas.drawLine(
          const Offset(125, 86), const Offset(103, 104), figurePaint);
    }
    if (parts >= 4) {
      canvas.drawLine(
          const Offset(125, 86), const Offset(147, 104), figurePaint);
    }
    if (parts >= 5) {
      canvas.drawLine(
          const Offset(125, bodyBottomY), const Offset(106, 142), figurePaint);
    }
    if (parts >= 6) {
      canvas.drawLine(
          const Offset(125, bodyBottomY), const Offset(144, 142), figurePaint);
    }
    canvas.restore();
  }

  /// الوش: عينين وفم — التعبير بيتغير مع عدد الأجزاء وحالة اللعبة.
  void _drawFace(Canvas canvas) {
    final stroke = Paint()
      ..color = figureColor
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final fill = Paint()
      ..color = figureColor
      ..style = PaintingStyle.fill;

    const leftEye = Offset(119.5, 55);
    const rightEye = Offset(130.5, 55);

    if (dead) {
      // عينين X — اتشنق للآخر
      for (final c in [leftEye, rightEye]) {
        canvas.drawLine(
            c + const Offset(-3, -3), c + const Offset(3, 3), stroke);
        canvas.drawLine(
            c + const Offset(-3, 3), c + const Offset(3, -3), stroke);
      }
      // فم مفتوح ولسان طالع
      canvas.drawOval(
          Rect.fromCenter(center: const Offset(125, 66), width: 7, height: 9),
          fill);
      final tongue = Paint()
        ..color = const Color(0xFFEF9A9A)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(122.5, 69, 5, 6), const Radius.circular(2.5)),
          tongue);
      return;
    }

    if (won) {
      // عينين مبسوطة مقفولة (قوسين) وابتسامة
      for (final c in [leftEye, rightEye]) {
        canvas.drawArc(Rect.fromCenter(center: c, width: 7, height: 5),
            math.pi * 1.08, math.pi * 0.84, false, stroke);
      }
      canvas.drawArc(
          Rect.fromCenter(center: const Offset(125, 62), width: 11, height: 9),
          math.pi * 0.15,
          math.pi * 0.7,
          false,
          stroke);
      return;
    }

    // عينين عادية: نقطتين
    canvas.drawCircle(leftEye, 1.9, fill);
    canvas.drawCircle(rightEye, 1.9, fill);

    if (parts >= 4) {
      // حواجب قلقانة مايلة من أول ٤ أجزاء
      canvas.drawLine(const Offset(116, 49), const Offset(122.5, 51.5), stroke);
      canvas.drawLine(const Offset(134, 49), const Offset(127.5, 51.5), stroke);
    }

    // الفم بيتصعّب مع الغلطات
    if (parts <= 2) {
      canvas.drawLine(const Offset(121.5, 66), const Offset(128.5, 66), stroke);
    } else if (parts <= 4) {
      // فم "أوه" صغير
      canvas.drawCircle(const Offset(125, 66), 2.3, stroke);
    } else {
      // فم مقلوب (حزين/خايف)
      canvas.drawArc(
          Rect.fromCenter(center: const Offset(125, 70), width: 10, height: 7),
          math.pi * 1.15,
          math.pi * 0.7,
          false,
          stroke);
    }
  }

  @override
  bool shouldRepaint(_HangmanPainter oldDelegate) =>
      oldDelegate.parts != parts ||
      oldDelegate.gallowsColor != gallowsColor ||
      oldDelegate.figureColor != figureColor ||
      oldDelegate.swayAngle != swayAngle ||
      oldDelegate.dead != dead ||
      oldDelegate.won != won;
}
