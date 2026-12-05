import 'package:flutter/material.dart';

/// خلفية ثابتة بتدرّج لوني خفيف للشاشات — من غير أي أنيميشن
/// أو إعادة رسم مستمرة (بديل خفيف عن خلفية التنين القديمة).
/// التدرّج بيتبع وضع المظهر: فاتح في الوضع الفاتح، وغامق
/// مريح للعين في الوضع الغامق. زخرفية فقط: لا تضيف أي Semantics،
/// والمحتوى اللي جواها بيحتفظ بدلالاته كاملة.
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF1B1440), Color(0xFF121212)]
              : const [Color(0xFFDFF7F1), Color(0xFFF1EBFF)],
        ),
      ),
      child: child,
    );
  }
}
