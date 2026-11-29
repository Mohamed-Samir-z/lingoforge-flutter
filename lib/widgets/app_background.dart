import 'package:flutter/material.dart';

/// خلفية ثابتة بتدرّج لوني خفيف للشاشات — من غير أي أنيميشن
/// أو إعادة رسم مستمرة (بديل خفيف عن خلفية التنين القديمة).
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE3F2FD), Color(0xFFFFFFFF)],
        ),
      ),
      child: child,
    );
  }
}
