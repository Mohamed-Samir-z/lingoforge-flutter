import 'package:flutter/material.dart';

/// رسم فيكتوري نظيف للعبة الرجل المشنوق — بديل لفن ASCII القديم
/// الذي كانت خطوطه تتلخبط في واجهة RTL العربية.
/// تُرسم المشنقة دائمًا، وتظهر أجزاء الجسم تدريجيًا مع الغلطات:
/// ١=الرأس، ٢=الجسم، ٣=الذراع اليسرى، ٤=الذراع اليمنى، ٥=الساق اليسرى، ٦=الساق اليمنى.
class HangmanFigure extends StatelessWidget {
  final int wrongGuesses;
  final int maxGuesses;

  const HangmanFigure({
    super.key,
    required this.wrongGuesses,
    this.maxGuesses = 6,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final max = maxGuesses <= 0 ? 6 : maxGuesses;
    final parts = ((wrongGuesses / max) * 6).round().clamp(0, 6);
    // الاتجاه LTR دائمًا داخل هذا العنصر حتى لا تنقلب الرسمة في واجهة عربية.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 180,
        height: 200,
        child: CustomPaint(
          painter: _HangmanPainter(
            parts: parts,
            gallowsColor: scheme.primary,
            figureColor: scheme.error,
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

  _HangmanPainter({
    required this.parts,
    required this.gallowsColor,
    required this.figureColor,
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

    // المشنقة: القاعدة والعمود والعارضة والحبل — ظاهرة دائمًا.
    canvas.drawLine(const Offset(15, 190), const Offset(105, 190), gallowsPaint);
    canvas.drawLine(const Offset(35, 190), const Offset(35, 15), gallowsPaint);
    canvas.drawLine(const Offset(35, 15), const Offset(125, 15), gallowsPaint);
    canvas.drawLine(const Offset(35, 40), const Offset(60, 15), gallowsPaint);
    canvas.drawLine(const Offset(125, 15), const Offset(125, 42), ropePaint);

    const headCenter = Offset(125, 58);
    const neckY = 74.0;
    const bodyBottomY = 118.0;

    if (parts >= 1) {
      // الرأس
      canvas.drawCircle(headCenter, 16, figurePaint);
    }
    if (parts >= 2) {
      // الجسم
      canvas.drawLine(
          const Offset(125, neckY), const Offset(125, bodyBottomY), figurePaint);
    }
    if (parts >= 3) {
      // الذراع اليسرى
      canvas.drawLine(const Offset(125, 86), const Offset(103, 104), figurePaint);
    }
    if (parts >= 4) {
      // الذراع اليمنى
      canvas.drawLine(const Offset(125, 86), const Offset(147, 104), figurePaint);
    }
    if (parts >= 5) {
      // الساق اليسرى
      canvas.drawLine(
          const Offset(125, bodyBottomY), const Offset(106, 142), figurePaint);
    }
    if (parts >= 6) {
      // الساق اليمنى
      canvas.drawLine(
          const Offset(125, bodyBottomY), const Offset(144, 142), figurePaint);
    }
  }

  @override
  bool shouldRepaint(_HangmanPainter oldDelegate) =>
      oldDelegate.parts != parts ||
      oldDelegate.gallowsColor != gallowsColor ||
      oldDelegate.figureColor != figureColor;
}
