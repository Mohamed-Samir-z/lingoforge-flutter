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
  int _weeklyGoal = WeeklyGoal.defaultGoal;

  @override
  void initState() {
    super.initState();
    SoundService.instance.loadPref().then((_) {
      if (mounted) setState(() => _sound = SoundService.instance.enabled);
    });
    _notif.isEnabled().then((v) {
      if (mounted) {
        setState(() {
          _reminder = v;
          _reminderLoaded = true;
        });
      }
    });
    WeeklyGoal.load().then((v) {
      if (mounted) setState(() => _weeklyGoal = v);
    });
  }

  Future<void> _toggleReminder(bool value) async {
    final s = LanguageScope.of(context).strings;
    setState(() => _reminder = value);
    final ok =
        await _notif.setEnabled(value, s.reminderNotifTitle, s.reminderNotifBody);
    if (!ok && mounted) setState(() => _reminder = false);
  }

  Future<void> _export() async {
    final json = await ProgressBackup.exportJson();
    await Share.share(json);
  }

  Future<void> _import() async {
    final s = LanguageScope.of(context).strings;
    final controller = TextEditingController();
    final text = await showDialog<String>(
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
    if (text == null || text.trim().isEmpty || !mounted) return;
    final ok = await ProgressBackup.importJson(text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? s.importSuccess : s.importFailed)),
    );
    if (ok) widget.onImported();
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
                subtitle: Text(_reminder ? s.reminderOn : s.reminderOff),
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
