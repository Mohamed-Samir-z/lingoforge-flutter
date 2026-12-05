import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app_theme.dart';

/// هل المستخدم مفعّل تقليل الحركة من إعدادات النظام؟
bool reducedMotionOf(BuildContext context) =>
    MediaQuery.of(context).disableAnimations;

/// حركات دخول خفيفة وطفو ناعم — كلها مرسومة بالكود من غير أصول تقيلة.

/// ظهور تدريجي مع صعود خفيف، يبدأ بعد [delay] من بناء الودجت.
class EntranceFade extends StatefulWidget {
  const EntranceFade({
    super.key,
    required this.child,
    this.delay = Duration.zero,
  });

  final Widget child;
  final Duration delay;

  @override
  State<EntranceFade> createState() => _EntranceFadeState();
}

class _EntranceFadeState extends State<EntranceFade>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final Animation<double> _curve =
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reducedMotionOf(context)) {
      // تقليل حركة: المحتوى يظهر فورًا بكامل وضوحه.
      _controller.value = 1;
    } else if (!_started) {
      _started = true;
      if (widget.delay == Duration.zero) {
        _controller.forward();
      } else {
        Future.delayed(widget.delay, () {
          if (mounted && !reducedMotionOf(context)) _controller.forward();
        });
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
      animation: _curve,
      builder: (context, child) => Opacity(
        opacity: _curve.value,
        child: Transform.translate(
          offset: Offset(0, 18 * (1 - _curve.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// طفو ناعم رايح جاي حوالين الودجت اللي جواه (بيستخدم مع لينجو).
class FloatingMascot extends StatefulWidget {
  const FloatingMascot({super.key, required this.child});

  final Widget child;

  @override
  State<FloatingMascot> createState() => _FloatingMascotState();
}

class _FloatingMascotState extends State<FloatingMascot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // مفيش طفو مستمر مع تقليل الحركة (ولا استهلاك بطارية على الفاضي).
    if (reducedMotionOf(context)) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  late final Animation<double> _curve =
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, -3 + 6 * _curve.value),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// شارة رد فعل متحركة: علامة صح بتنطّ بنعومة، أو علامة غلط بتهتز هزة خفيفة.
class FeedbackBadge extends StatefulWidget {
  const FeedbackBadge({super.key, required this.correct, this.size = 26});

  final bool correct;
  final double size;

  @override
  State<FeedbackBadge> createState() => _FeedbackBadgeState();
}

class _FeedbackBadgeState extends State<FeedbackBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reducedMotionOf(context)) {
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
    final theme = Theme.of(context);
    final bg =
        widget.correct ? theme.feedback.success : theme.colorScheme.error;
    final fg =
        widget.correct ? theme.feedback.onSuccess : theme.colorScheme.onError;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final label = widget.correct
        ? (rtl ? 'إجابة صحيحة' : 'Correct answer')
        : (rtl ? 'إجابة خاطئة' : 'Wrong answer');
    return Semantics(
      label: label,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final t = _controller.value;
            final double scale = widget.correct
                ? Curves.elasticOut.transform(t.clamp(0.0, 1.0))
                : 1.0;
            final double dx =
                widget.correct ? 0 : math.sin(t * math.pi * 4) * 5 * (1 - t);
            return Transform.translate(
              offset: Offset(dx, 0),
              child: Transform.scale(scale: scale, child: child),
            );
          },
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
            child: Icon(
              widget.correct ? Icons.check : Icons.close,
              color: fg,
              size: widget.size * 0.68,
            ),
          ),
        ),
      ),
    );
  }
}
