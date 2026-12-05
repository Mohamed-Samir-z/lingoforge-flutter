import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'mascot.dart';
import 'motion.dart';

/// لينجو مع رد فعل حركي قصير: كل ما [trigger] يتغيّر، الودجت
/// بتلعب حركة واحدة صغيرة (~٣٠٠ms) حسب المزاج:
/// - فرحان/بيحتفل: قفزة خفيفة لفوق مع تكبير بسيط (bounce).
/// - زعلان: هزّة خفيفة يمين وشمال (shake).
/// الحركة محلية تمامًا جوه الودجت دي (controller واحد قصير)،
/// فمفيش أي أنيميشن مستمر ولا إعادة رسم لشاشة كاملة.
class MascotReaction extends StatefulWidget {
  final MascotMood mood;
  final int trigger; // زوّده عشان تعيد تشغيل رد الفعل
  final double size;

  const MascotReaction({
    super.key,
    required this.mood,
    required this.trigger,
    this.size = 72,
  });

  @override
  State<MascotReaction> createState() => _MascotReactionState();
}

class _MascotReactionState extends State<MascotReaction>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  );

  // المزاج اللي الحركة الحالية شغالة على أساسه
  MascotMood _activeMood = MascotMood.normal;

  @override
  void didUpdateWidget(MascotReaction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger) {
      _activeMood = widget.mood;
      if (reducedMotionOf(context)) {
        _controller.value = 0; // المزاج بيبان من الرسم نفسه من غير حركة
      } else {
        _controller.forward(from: 0);
      }
    }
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
        final t = _controller.value; // 0 → 1
        final wave = math.sin(t * math.pi); // 0 → 1 → 0
        double dx = 0;
        double dy = 0;
        double scale = 1;
        if (_activeMood == MascotMood.happy ||
            _activeMood == MascotMood.celebrating) {
          dy = -8 * wave;
          scale = 1 + 0.12 * wave;
        } else if (_activeMood == MascotMood.sad) {
          dx = 5 * math.sin(t * math.pi * 4) * (1 - t);
        }
        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.scale(scale: scale, child: child),
        );
      },
      child: LingoMascot(mood: widget.mood, size: widget.size),
    );
  }
}
