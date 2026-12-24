import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A single committed record for progress and the settings included in backups.
/// The old individual keys remain untouched and are read only before migration.
class ProgressRepository {
  ProgressRepository._();

  static const storageKey = 'lf_progress_record_v1';
  static const recoveryKey = 'lf_backup_recovery';
  static const keys = <String>[
    'lf_level',
    'lf_xp',
    'lf_points',
    'lf_streak',
    'lf_last_day',
    'lf_learned_words',
    'lf_xp_log',
    'lf_best_scores',
    'lf_challenge_day',
    'lf_srs_v1',
    'lf_weekly_goal',
    'lf_progress_schema',
    'lf_dict_favs',
    'lf_dict_history',
    'lf_badges_seen',
    'lf_ui_language',
    'lf_theme_mode',
    'lf_sound_on',
    'lf_onboarded',
    'lf_lesson_reviews',
  ];

  static Future<void>? _pending;

  static Future<T> _enqueue<T>(Future<T> Function() action) {
    final previous = _pending;
    final work = previous == null
        ? Future<T>.sync(action)
        : previous.then((_) => action());
    late final Future<void> tail;
    tail = work.then<void>((_) {}, onError: (Object _) {}).whenComplete(() {
      if (identical(_pending, tail)) _pending = null;
    });
    _pending = tail;
    return work;
  }

  static Map<String, dynamic>? _readObject(Object? raw) {
    if (raw is! String) return null;
    try {
      final value = jsonDecode(raw);
      return value is Map<String, dynamic> ? value : null;
    } catch (_) {
      return null;
    }
  }

  static ({Map<String, dynamic> data, Map<String, dynamic>? recovery}) _read(
      SharedPreferences prefs) {
    final raw = prefs.get(storageKey);
    if (raw != null) {
      final decoded = _readObject(raw);
      final data = decoded?['data'];
      final recovery = decoded?['recovery'];
      if (decoded?['schema'] != 1 ||
          data is! Map<String, dynamic> ||
          (recovery != null && recovery is! Map<String, dynamic>)) {
        // Never overwrite a present, unknown or corrupt record with stale data.
        throw const FormatException('Invalid progress record');
      }
      return (data: data, recovery: recovery as Map<String, dynamic>?);
    }
    final legacyRecovery = _readObject(prefs.get(recoveryKey))?['data'];
    return (
      data: {
        for (final key in keys)
          if (prefs.get(key) != null) key: prefs.get(key),
      },
      recovery: legacyRecovery is Map<String, dynamic> ? legacyRecovery : null,
    );
  }

  static Future<Map<String, dynamic>> readAll() async {
    if (_pending case final pending?) await pending;
    return _read(await SharedPreferences.getInstance()).data;
  }

  static Future<Object?> read(String key) async => (await readAll())[key];

  static Future<bool> _transaction(
    ({Map<String, dynamic> data, Map<String, dynamic>? recovery})? Function(
            Map<String, dynamic>, Map<String, dynamic>?)
        change,
  ) {
    return _enqueue(() async {
      SharedPreferences? prefs;
      try {
        prefs = await SharedPreferences.getInstance();
        final old = _read(prefs);
        final next = change(old.data, old.recovery);
        if (next == null) return false;
        final ok = await prefs.setString(
            storageKey,
            jsonEncode({
              'schema': 1,
              'data': next.data,
              'recovery': next.recovery,
              if (_readObject(prefs.get(storageKey))?['previousRaw']
                  case final oldRaw?)
                'previousRaw': oldRaw,
            }));
        if (!ok) await prefs.reload();
        return ok;
      } catch (_) {
        // The legacy Preferences setter changes its cache before the platform
        // returns. Reload after failure so readers don't see a phantom commit.
        try {
          await prefs?.reload();
        } catch (_) {}
        return false;
      }
    });
  }

  static Future<bool> write(Map<String, dynamic> changes) {
    // Take a snapshot before entering the queue, so mutations are serialized.
    final captured = jsonDecode(jsonEncode(changes)) as Map<String, dynamic>;
    return _transaction((data, recovery) => (
          data: _replace(data, captured.keys, captured),
          recovery: recovery,
        ));
  }

  static Future<bool> importBackup(
          Iterable<String> managed, Map<String, dynamic> incoming) =>
      _transaction((data, _) => (
            data: _replace(data, managed, incoming),
            recovery: data,
          ));

  static Future<bool> hasRecovery() async {
    await _pending;
    return _read(await SharedPreferences.getInstance()).recovery != null;
  }

  static Future<bool> freshStart() {
    return _enqueue(() async {
      final prefs = await SharedPreferences.getInstance();
      // Keep the existing bytes in the new record, rather than silently deleting
      // them. This is only invoked after the user confirmed a fresh start.
      try {
        final raw = prefs.get(storageKey);
        if (raw == null) return true;
        _read(prefs);
        return false; // A recoverable intact record must not be reset here.
      } on FormatException {
        final raw = prefs.get(storageKey);
        final ok = await prefs.setString(
            storageKey,
            jsonEncode({
              'schema': 1,
              'data': <String, dynamic>{},
              'previousRaw': raw,
            }));
        if (!ok) await prefs.reload();
        return ok;
      } catch (_) {
        return false;
      }
    });
  }

  static Future<bool> restoreRecovery() => _transaction((data, recovery) =>
      recovery == null ? null : (data: recovery, recovery: data));

  static Map<String, dynamic> _replace(Map<String, dynamic> data,
          Iterable<String> managed, Map<String, dynamic> incoming) =>
      {
        for (final entry in data.entries)
          if (!managed.contains(entry.key)) entry.key: entry.value,
        for (final key in managed)
          if (incoming[key] != null) key: incoming[key],
      };
}
