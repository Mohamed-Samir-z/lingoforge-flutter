// مقارنة نطق المستخدم بالكلمة الهدف — دوال نقية من غير أي
// اعتماد على بلاجن التعرف على الصوت، عشان تتاختبر لوحدها.

/// تطبيع نص للمقارنة: حروف صغيرة، من غير علامات ترقيم،
/// ومسافات مفردة.
String normalizeSpeechText(String input) {
  final lowered = input.toLowerCase().trim();
  final noPunct = lowered.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
  return noPunct.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// مسافة ليفنشتاين بين نصين (عدد التعديلات الأقل للتحويل).
int levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  var curr = List<int>.filled(b.length + 1, 0);
  for (var i = 1; i <= a.length; i++) {
    curr[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var best = prev[j] + 1; // حذف
      final insert = curr[j - 1] + 1; // إضافة
      if (insert < best) best = insert;
      final subst = prev[j - 1] + cost; // استبدال/مطابقة
      if (subst < best) best = subst;
      curr[j] = best;
    }
    final tmp = prev;
    prev = curr;
    curr = tmp;
  }
  return prev[b.length];
}

/// هل اللي اتسمع يطابق الكلمة الهدف؟
/// - مطابقة تامة بعد التطبيع.
/// - أو الكلمة الهدف ظهرت ككلمة كاملة وسط جملة اتسمعت.
/// - أو مسافة ليفنشتاين ≤ 1 لكلمات طولها 5 حروف فأكتر
///   (تسامح مع أخطاء المعرّف الصوتي البسيطة).
bool pronunciationMatches(String heard, String target) {
  final h = normalizeSpeechText(heard);
  final t = normalizeSpeechText(target);
  if (h.isEmpty || t.isEmpty) return false;
  if (h == t) return true;
  if (!t.contains(' ') && h.split(' ').contains(t)) return true;
  return t.length >= 5 && levenshtein(h, t) <= 1;
}

/// هوية جلسة نطق واحدة: كل محاولة تسجيل ليها token وكلمة هدف.
/// أي نتيجة/خطأ جاي من محاولة قديمة (المستخدم انتقل لكلمة تانية
/// أو خرج من الشاشة) لازم يترفض بدل ما يتقارن بالكلمة الحالية.
class PronunciationSession {
  int _token = 0;
  String? _targetWord;

  /// بدء محاولة جديدة لكلمة معينة؛ بيرجع token المحاولة.
  int begin(String targetWord) {
    _targetWord = targetWord;
    return ++_token;
  }

  /// هل النتيجة دي تخص المحاولة والكلمة الحاليتين فعلًا؟
  bool isCurrent(int token, String targetWord) =>
      token == _token && targetWord == _targetWord;

  /// إبطال أي محاولة جارية (انتقال لكلمة تانية / dispose).
  void invalidate() {
    _token++;
    _targetWord = null;
  }
}
