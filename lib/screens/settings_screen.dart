import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app_theme.dart';
import '../l10n/app_language.dart';
import '../services/dict_library.dart';
import '../services/notification_service.dart';
import '../services/progress_backup.dart';
import '../services/sound_service.dart';
import '../widgets/app_background.dart';

/// شاشة الإعدادات: لغة الواجهة، المظهر، المؤثرات الصوتية،
/// التذكير اليومي، الهدف الأسبوعي، والنسخة الاحتياطية
/// (تصدير/استيراد التقدم) — كل الإعدادات في مكان واحد.
class SettingsScreen extends StatefulWidget {
  final VoidCallback onImported;

  const SettingsScreen({super.key, required this.onImported});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final NotificationService _notif = NotificationService();
  bool _sound = SoundService.instance.enabled;
  bool _reminder = false;
  bool _reminderLoaded = false;
  ReminderStatus? _reminderStatus;
  int _weeklyGoal = WeeklyGoal.defaultGoal;
  bool _hasRecovery = false;

  /// نصوص محلية مؤقتة ثنائية اللغة لميزات النسخ الاحتياطي الجديدة،
  /// لحد ما تتنقل لـ app_language.dart (ملكية عامل آخر).
  String _t(String en, String ar) =>
      LanguageScope.of(context).isArabic ? ar : en;

  @override
  void initState() {
    super.initState();
    SoundService.instance.loadPref().then((_) {
      if (mounted) setState(() => _sound = SoundService.instance.enabled);
    }).catchError((Object _) {});
    _notif.status().then((result) {
      if (mounted) {
        setState(() {
          _reminderStatus = result.status;
          _reminder = result.status != ReminderStatus.disabled &&
              result.status != ReminderStatus.permissionDenied;
          _reminderLoaded = true;
        });
      }
    }).catchError((Object _) {
      if (mounted) setState(() => _reminderLoaded = true);
    });
    WeeklyGoal.load().then((v) {
      if (mounted) setState(() => _weeklyGoal = v);
    }).catchError((Object _) {});
    _refreshRecovery();
  }

  void _refreshRecovery() {
    ProgressBackup.hasRecovery().then((v) {
      if (mounted) setState(() => _hasRecovery = v);
    }).catchError((Object _) {});
  }

  Future<void> _toggleReminder(bool value) async {
    final s = LanguageScope.of(context).strings;
    setState(() => _reminder = value);
    final result = await _notif.setEnabledWithStatus(
        value, s.reminderNotifTitle, s.reminderNotifBody);
    if (!mounted) return;
    setState(() {
      _reminderStatus = result.status;
      // رفض الإذن يعني المفتاح مقفول فعلًا. فشل الجدولة المؤقت
      // يبقي تفضيل المستخدم ظاهرًا مع شرح الحالة بدل إلغائه بصمت.
      _reminder = result.status == ReminderStatus.enabled ||
          result.status == ReminderStatus.scheduleFailed ||
          result.status == ReminderStatus.unavailable;
    });
  }

  String _reminderSubtitle(AppStrings s) {
    switch (_reminderStatus) {
      case ReminderStatus.permissionDenied:
        return _t(
            'Notifications are blocked. Allow them in system settings, then turn this on again.',
            'الإشعارات مقفولة. اسمح بيها من إعدادات الجهاز وبعدين شغّل التذكير تاني.');
      case ReminderStatus.scheduleFailed:
      case ReminderStatus.unavailable:
        return _t(
            'Your preference is saved, but scheduling failed. We will retry when you reopen the app.',
            'اختيارك محفوظ، لكن جدولة التذكير فشلت. هنحاول تاني لما تفتح التطبيق.');
      case ReminderStatus.enabled:
        return s.reminderOn;
      case ReminderStatus.disabled:
      case null:
        return _reminder ? s.reminderOn : s.reminderOff;
    }
  }

  Future<void> _export() async {
    try {
      final json = await ProgressBackup.exportJson();
      await Share.share(json);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Could not create the backup.',
              'معرفناش نعمل النسخة الاحتياطية.')),
        ),
      );
    }
  }

  String _sectionLabel(String section) {
    switch (section) {
      case 'progress':
        return _t('learning progress (level, XP, learned words, scores)',
            'تقدم التعلم (المستوى، XP، الكلمات المتعلمة، النتائج)');
      case 'srs':
        return _t('review cards', 'كروت المراجعة');
      case 'weeklyGoal':
        return _t('weekly goal', 'الهدف الأسبوعي');
      case 'dictionaryLibrary':
        return _t('dictionary favorites and search history',
            'مفضلة القاموس وسجل البحث');
      case 'badges':
        return _t('seen badges', 'الشارات المشاهدة');
      case 'settings':
        return _t('language, theme, and sound settings',
            'إعدادات اللغة والمظهر والصوت');
      default:
        return section;
    }
  }

  /// معاينة وتأكيد قبل أي استبدال: إيه اللي هيتستبدل وإيه اللي
  /// هيتمسح لأنه غائب من النسخة، مع تنبيه نسخة الاسترجاع.
  Future<bool> _confirmImport(BackupPreview preview) async {
    final s = LanguageScope.of(context).strings;
    final lines = <String>[
      _t('This backup (format v${preview.version}) will replace:',
          'النسخة دي (إصدار v${preview.version}) هتستبدل:'),
      for (final section in preview.replacedSections)
        '• ${_sectionLabel(section)}',
      if (preview.level != null || preview.xp != null)
        _t(
            'Level: ${preview.level ?? '—'} • XP: ${preview.xp ?? 0} • '
                'Learned words: ${preview.learnedCount} • '
                'Review cards: ${preview.srsCount}',
            'المستوى: ${preview.level ?? '—'} • XP: ${preview.xp ?? 0} • '
                'كلمات متعلمة: ${preview.learnedCount} • '
                'كروت مراجعة: ${preview.srsCount}'),
      if (preview.clearedSections.isNotEmpty) ...[
        _t('Parts missing from this backup will be cleared:',
            'الأجزاء الغائبة من النسخة دي هتتمسح:'),
        for (final section in preview.clearedSections)
          '• ${_sectionLabel(section)}',
      ],
      _t(
          'Your current data is saved as a recovery copy first, so you '
              'can undo this import from Settings.',
          'بياناتك الحالية هتتحفظ الأول كنسخة استرجاع، فتقدر تتراجع '
              'عن الاستيراد ده من الإعدادات.'),
    ];
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('Replace your data?', 'تستبدل بياناتك؟')),
        content: SingleChildScrollView(
          child: Text(lines.join('\n')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(s.importAction),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _import() async {
    final s = LanguageScope.of(context).strings;
    final controller = TextEditingController();
    String? text;
    try {
      text = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.pasteBackupTitle),
          content: TextField(
            controller: controller,
            maxLines: 6,
            decoration: InputDecoration(
              hintText: s.pasteBackupHint,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(s.cancelAction),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text),
              child: Text(s.importAction),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
    if (text == null || text.trim().isEmpty || !mounted) return;
    // تحقق كامل قبل أي كتابة؛ النسخة الفاسدة لا تمس التقدم.
    final validation = ProgressBackup.validate(text.trim());
    if (!validation.isValid || validation.preview == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.importFailed)),
      );
      return;
    }
    final confirmed = await _confirmImport(validation.preview!);
    if (!confirmed || !mounted) return;
    final ok = await ProgressBackup.importJson(text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? s.importSuccess : s.importFailed)),
    );
    if (ok) {
      _refreshRecovery();
      widget.onImported();
    }
  }

  Future<void> _restoreRecovery() async {
    final s = LanguageScope.of(context).strings;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_t('Undo the last import?', 'تتراجع عن آخر استيراد؟')),
        content: Text(_t(
            'This restores the data you had before the last import. '
                'Your current data becomes the new recovery copy.',
            'ده هيرجّع البيانات اللي كانت عندك قبل آخر استيراد. '
                'وبياناتك الحالية هتبقى هي نسخة الاسترجاع الجديدة.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(s.cancelAction),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(_t('Restore', 'استرجاع')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await ProgressBackup.restoreRecovery();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? s.importSuccess : s.importFailed)),
    );
    if (ok) {
      _refreshRecovery();
      widget.onImported();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = LanguageScope.of(context);
    final s = lang.strings;
    final themeController = ThemeScope.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.settingsTitle)),
      body: AppBackground(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _card(
              context,
              icon: Icons.language,
              title: s.languageLabel,
              child: SegmentedButton<AppLanguage>(
                segments: const [
                  ButtonSegment(value: AppLanguage.en, label: Text('English')),
                  ButtonSegment(value: AppLanguage.ar, label: Text('العربي')),
                ],
                selected: {lang.language},
                onSelectionChanged: (v) => lang.setLanguage(v.first),
              ),
            ),
            _card(
              context,
              icon: Icons.palette,
              title: s.themeLabel,
              child: SegmentedButton<ThemeMode>(
                segments: [
                  ButtonSegment(
                      value: ThemeMode.system,
                      icon: const Icon(Icons.brightness_auto),
                      label: Text(s.themeSystem)),
                  ButtonSegment(
                      value: ThemeMode.light,
                      icon: const Icon(Icons.wb_sunny),
                      label: Text(s.themeLight)),
                  ButtonSegment(
                      value: ThemeMode.dark,
                      icon: const Icon(Icons.dark_mode),
                      label: Text(s.themeDark)),
                ],
                selected: {themeController.mode},
                onSelectionChanged: (v) => themeController.setMode(v.first),
              ),
            ),
            Card(
              child: SwitchListTile(
                secondary: Icon(Icons.music_note,
                    color: Theme.of(context).colorScheme.primary),
                title: Text(s.soundEffects,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(_sound ? s.soundEffectsOn : s.soundEffectsOff),
                value: _sound,
                onChanged: (v) {
                  setState(() => _sound = v);
                  SoundService.instance.setEnabled(v);
                },
              ),
            ),
            Card(
              child: SwitchListTile(
                secondary: Icon(Icons.notifications_active,
                    color: Theme.of(context).colorScheme.primary),
                title: Text(s.reminderTitle,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(_reminderSubtitle(s)),
                value: _reminder,
                onChanged: _reminderLoaded ? _toggleReminder : null,
              ),
            ),
            _card(
              context,
              icon: Icons.flag,
              title: s.weeklyGoalLabel,
              child: Wrap(
                spacing: 8,
                children: [
                  for (final opt in WeeklyGoal.options)
                    ChoiceChip(
                      label: Text('$opt XP'),
                      selected: _weeklyGoal == opt,
                      onSelected: (_) {
                        setState(() => _weeklyGoal = opt);
                        WeeklyGoal.save(opt);
                      },
                    ),
                ],
              ),
            ),
            _card(
              context,
              icon: Icons.backup,
              title: s.backupTitle,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: _export,
                    icon: const Icon(Icons.upload),
                    label: Text(s.exportProgress),
                  ),
                  Text(s.exportHint,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _import,
                    icon: const Icon(Icons.download),
                    label: Text(s.importProgress),
                  ),
                  Text(s.importHint,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Text(s.backupPrivacyNote,
                      style: Theme.of(context).textTheme.bodySmall),
                  if (_hasRecovery) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _restoreRecovery,
                      icon: const Icon(Icons.restore),
                      label: Text(_t('Undo last import (recovery copy)',
                          'التراجع عن آخر استيراد (نسخة الاسترجاع)')),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              s.aboutVersion,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(
    BuildContext context, {
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
