import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lingoforge_flutter/l10n/app_language.dart';
import 'package:lingoforge_flutter/models/user_progress.dart';
import 'package:lingoforge_flutter/screens/dictionary_screen.dart';
import 'package:lingoforge_flutter/services/badges.dart';
import 'package:lingoforge_flutter/services/dict_library.dart';
import 'package:lingoforge_flutter/services/dictionary_service.dart';
import 'package:lingoforge_flutter/services/progress_backup.dart';
import 'package:lingoforge_flutter/services/srs_store.dart';
import 'package:lingoforge_flutter/services/tts_service.dart';

class _FakeDictionaryService extends DictionaryService {
  _FakeDictionaryService(this.handler);

  final Future<DictionaryResult?> Function(String word) handler;
  int lookupCalls = 0;

  @override
  Future<DictionaryResult?> lookup(String word) {
    lookupCalls++;
    return handler(word);
  }

  @override
  Future<String?> translateToArabic(String text) async => 'ترجمة تجريبية';

  @override
  Future<List<String>> relatedWords(String word,
          {bool synonyms = false}) async =>
      ['luck'];
}

class _FakeTtsService extends TtsService {
  @override
  Future<TtsResult> pronounce(String word, {String? audioUrl}) async =>
      TtsResult.spoken;

  @override
  Future<TtsResult> speak(String text) async => TtsResult.spoken;
}

DictionaryResult _result(String word) => DictionaryResult(
      word: word,
      phonetic: '/test/',
      meanings: const [
        DictionaryMeaning(
          partOfSpeech: 'noun',
          definitions: [
            DictionaryDefinition(
                definition: 'A test definition.', example: 'An example.'),
          ],
        ),
      ],
    );

Finder _exactText(String text) =>
    find.byWidgetPredicate((widget) => widget is Text && widget.data == text);

Future<void> _pumpDictionary(
    WidgetTester tester, DictionaryService service) async {
  await tester.pumpWidget(
    LanguageScope(
      controller: LanguageController(),
      child: MaterialApp(
        home: DictionaryScreen(
          dictService: service,
          ttsService: _FakeTtsService(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _search(WidgetTester tester, String word) async {
  await tester.enterText(find.byType(TextField), word);
  await tester.tap(find.text('Search'));
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

String _backup(Map<String, dynamic> data,
    {int version = 2, String app = 'LingoForge', String? appId}) {
  return jsonEncode({
    'app': app,
    if (appId != null) 'appId': appId,
    'version': version,
    'data': data,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Dictionary screen states', () {
    testWidgets('initial state shows intro without crashing', (tester) async {
      await _pumpDictionary(tester, _FakeDictionaryService((_) async => null));
      expect(
          find.textContaining('Search for any English word'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('favorites and history show in the initial state',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'lf_dict_favs': ['apple'],
        'lf_dict_history': ['water'],
      });
      await _pumpDictionary(tester, _FakeDictionaryService((_) async => null));
      expect(find.text('Favorites'), findsOneWidget);
      expect(find.text('Recent searches'), findsOneWidget);
      expect(_exactText('apple'), findsOneWidget);
      expect(find.text('water'), findsOneWidget);
    });

    testWidgets('loading state, then online result', (tester) async {
      final completer = Completer<DictionaryResult?>();
      final service = _FakeDictionaryService((_) => completer.future);
      await _pumpDictionary(tester, service);

      await tester.enterText(find.byType(TextField), 'serendipity');
      await tester.tap(find.text('Search'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Searching…'), findsOneWidget);

      // بحث مكرر لنفس الكلمة أثناء التحميل لا يعمل fetch تاني.
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(service.lookupCalls, 1);

      completer.complete(_result('serendipity'));
      await tester.pump();
      await tester.pump();
      expect(_exactText('serendipity'), findsOneWidget);
      expect(find.text('• A test definition.'), findsOneWidget);
      expect(find.text('ترجمة تجريبية'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('empty state for a word that is not found', (tester) async {
      await _pumpDictionary(tester, _FakeDictionaryService((_) async => null));
      await _search(tester, 'zzzzqq');
      expect(find.textContaining('We could not find "zzzzqq"'), findsOneWidget);
    });

    testWidgets('error state with retry when lookup fails', (tester) async {
      await _pumpDictionary(tester,
          _FakeDictionaryService((_) async => throw Exception('offline')));
      await _search(tester, 'zzzzqq');
      expect(find.textContaining('Something went wrong'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });

    testWidgets('local offline result from the built-in bank', (tester) async {
      await _pumpDictionary(tester,
          _FakeDictionaryService((_) async => throw Exception('offline')));
      await _search(tester, 'apple');
      expect(_exactText('apple'), findsOneWidget);
      expect(find.text('تفاحة'), findsOneWidget);
      expect(find.textContaining('From your built-in word bank'), findsOneWidget);
    });

    testWidgets('repeated searches work and record history once',
        (tester) async {
      final service = _FakeDictionaryService((word) async => _result(word));
      await _pumpDictionary(tester, service);
      await _search(tester, 'banana');
      expect(_exactText('banana'), findsOneWidget);
      await _search(tester, 'banana');
      expect(_exactText('banana'), findsOneWidget);
      expect(service.lookupCalls, 2);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('lf_dict_history'), ['banana']);

      // بحث فارغ بيرجع لحالة المكتبة (السجل ظاهر).
      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.text('Search'));
      await tester.pump();
      expect(find.text('Recent searches'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Dictionary service parsing and caches', () {
    test('malformed JSON elements are skipped, valid entry survives', () async {
      final service = DictionaryService(
        client: MockClient((_) async => http.Response.bytes(
              utf8.encode(jsonEncode([
                {
                  'word': 'apple',
                  'phonetic': 42,
                  'phonetics': [
                    'junk',
                    {'text': '/ˈæp.əl/', 'audio': 'not a url'},
                    {'audio': 'https://example.com/apple.mp3'},
                  ],
                  'meanings': [
                    'junk',
                    {
                      'partOfSpeech': 'noun',
                      'definitions': [
                        {'definition': 7},
                        {'definition': 'A fruit.', 'example': 9},
                      ],
                    },
                    {'partOfSpeech': 'verb', 'definitions': 'junk'},
                  ],
                },
              ])),
              200,
            )),
      );
      final result = await service.lookup('apple');
      expect(result, isNotNull);
      expect(result!.phonetic, '/ˈæp.əl/');
      expect(result.audioUrl, 'https://example.com/apple.mp3');
      expect(result.meanings, hasLength(1));
      expect(result.meanings.single.definitions.single.definition, 'A fruit.');
      expect(result.meanings.single.definitions.single.example, isNull);
    });

    test('structurally unusable responses throw instead of faking empty',
        () async {
      final notJson = DictionaryService(
          client: MockClient((_) async => http.Response('nope', 200)));
      await expectLater(notJson.lookup('apple'), throwsFormatException);

      final noMeanings = DictionaryService(
        client: MockClient((_) async => http.Response(
            jsonEncode([
              {'word': 'apple', 'meanings': []}
            ]),
            200)),
      );
      await expectLater(noMeanings.lookup('apple'), throwsFormatException);
    });

    test('404 is negative-cached; repeat lookup does not fetch', () async {
      var requests = 0;
      final service = DictionaryService(
        client: MockClient((_) async {
          requests++;
          return http.Response('{}', 404);
        }),
      );
      expect(await service.lookup('zzzzqq'), isNull);
      expect(await service.lookup('zzzzqq'), isNull);
      expect(requests, 1);
    });

    test('dictionary cache is bounded (LRU eviction)', () async {
      final requests = <String, int>{};
      final service = DictionaryService(
        client: MockClient((request) async {
          final word = request.url.pathSegments.last;
          requests[word] = (requests[word] ?? 0) + 1;
          return http.Response(
            jsonEncode([
              {
                'word': word,
                'meanings': [
                  {
                    'partOfSpeech': 'noun',
                    'definitions': [
                      {'definition': 'Definition of $word.'}
                    ],
                  }
                ],
              }
            ]),
            200,
          );
        }),
      );
      for (var i = 0; i < 55; i++) {
        await service.lookup('word$i');
      }
      // أحدث كلمة لسه في الـ cache: مفيش fetch جديد.
      await service.lookup('word54');
      expect(requests['word54'], 1);
      // أقدم كلمة اتطردت: fetch جديد.
      await service.lookup('word0');
      expect(requests['word0'], 2);
    });

    test('translation and related words survive malformed payloads', () async {
      final service = DictionaryService(
        client: MockClient((request) async {
          if (request.url.host.contains('mymemory')) {
            return http.Response(jsonEncode({'responseData': 'junk'}), 200);
          }
          return http.Response(
            jsonEncode([
              {'word': 'fruit'},
              'junk',
              {'word': 3},
              {'word': 'fruit'},
              {'word': 'apple'},
            ]),
            200,
          );
        }),
      );
      expect(await service.translateToArabic('apple'), isNull);
      expect(await service.relatedWords('apple'), ['fruit']);
    });
  });

  group('Progress backup validation', () {
    test('valid v2 backup validates with preview', () {
      final result = ProgressBackup.validate(_backup({
        'lf_level': 'B1',
        'lf_xp': 250,
        'lf_learned_words': ['apple', 'cat'],
        'lf_dict_favs': ['Apple'],
      }, appId: ProgressBackup.appId));
      expect(result.isValid, isTrue);
      expect(result.preview!.level, 'B1');
      expect(result.preview!.xp, 250);
      expect(result.preview!.learnedCount, 2);
      expect(result.preview!.replacedSections,
          containsAll(['progress', 'dictionaryLibrary']));
      expect(result.data!['lf_dict_favs'], ['apple']);
    });

    test('empty, malformed, and missing-data backups are rejected', () {
      expect(ProgressBackup.validate('').errorCode, 'empty');
      expect(ProgressBackup.validate('   ').errorCode, 'empty');
      expect(ProgressBackup.validate('not json').errorCode, 'malformed');
      expect(ProgressBackup.validate('[1,2]').errorCode, 'malformed');
      expect(
          ProgressBackup.validate('{"app":"LingoForge","version":2}').errorCode,
          'empty');
      expect(ProgressBackup.validate(_backup({})).errorCode, 'empty');
    });

    test('wrong app, unsupported version, unknown fields are rejected', () {
      expect(
          ProgressBackup.validate(_backup({'lf_xp': 1}, app: 'Other'))
              .errorCode,
          'wrong_app');
      expect(
          ProgressBackup.validate(_backup({'lf_xp': 1}, appId: 'com.other.app'))
              .errorCode,
          'wrong_app');
      expect(
          ProgressBackup.validate(_backup({'lf_xp': 1}, version: 3)).errorCode,
          'unsupported_version');
      expect(
          ProgressBackup.validate('{"app":"LingoForge","data":{"lf_xp":1}}')
              .errorCode,
          'unsupported_version');
      expect(
          ProgressBackup.validate(_backup({'lf_xp': 1, 'evil': true}))
              .errorCode,
          'unknown_field');
      expect(
          ProgressBackup.validate(jsonEncode({
            'app': 'LingoForge',
            'version': 2,
            'data': {'lf_xp': 1},
            'surprise': 1,
          })).errorCode,
          'unknown_field');
      // مفتاح v2 داخل نسخة v1 مجهول بالنسبة لنطاقها.
      expect(
          ProgressBackup.validate(_backup({
            'lf_dict_favs': ['apple']
          }, version: 1))
              .errorCode,
          'unknown_field');
    });

    test('wrong types, invalid level/XP/dates are rejected per field', () {
      final cases = <Map<String, dynamic>, String>{
        {'lf_xp': '42'}: 'invalid_field:lf_xp',
        {'lf_xp': 42.0}: 'invalid_field:lf_xp',
        {'lf_xp': -1}: 'invalid_field:lf_xp',
        {'lf_xp': 1000000001}: 'invalid_field:lf_xp',
        {'lf_level': 3}: 'invalid_field:lf_level',
        {'lf_level': 'Z9'}: 'invalid_field:lf_level',
        {'lf_streak': -2}: 'invalid_field:lf_streak',
        {'lf_last_day': '2020-02-30'}: 'invalid_field:lf_last_day',
        {'lf_last_day': '2099-01-01'}: 'invalid_field:lf_last_day',
        {'lf_challenge_day': 'yesterday'}: 'invalid_field:lf_challenge_day',
        {
          'lf_learned_words': ['apple', 42]
        }: 'invalid_field:lf_learned_words',
        {'lf_learned_words': 'apple'}: 'invalid_field:lf_learned_words',
        {'lf_weekly_goal': 123}: 'invalid_field:lf_weekly_goal',
        {'lf_sound_on': 'yes'}: 'invalid_field:lf_sound_on',
        {'lf_ui_language': 'fr'}: 'invalid_field:lf_ui_language',
        {'lf_theme_mode': 'blue'}: 'invalid_field:lf_theme_mode',
        {'lf_progress_schema': 99}: 'invalid_field:lf_progress_schema',
      };
      for (final entry in cases.entries) {
        expect(
            ProgressBackup.validate(_backup(entry.key)).errorCode, entry.value,
            reason: '${entry.key}');
      }
    });

    test('nested JSON is fully validated', () {
      final cases = <Map<String, dynamic>, String>{
        {'lf_xp_log': 'not json'}: 'invalid_field:lf_xp_log',
        {
          'lf_xp_log': jsonEncode({'2020-01-02': 'lots'})
        }: 'invalid_field:lf_xp_log',
        {
          'lf_xp_log': jsonEncode({'2099-01-02': 10})
        }: 'invalid_field:lf_xp_log',
        {
          'lf_best_scores': jsonEncode({'guess': -5})
        }: 'invalid_field:lf_best_scores',
        {
          'lf_srs_v1': jsonEncode({
            'apple': {'b': 9, 'd': '2020-01-02'}
          })
        }: 'invalid_field:lf_srs_v1',
        {
          'lf_srs_v1': jsonEncode({
            'apple': {'b': 1, 'd': '2020-13-02'}
          })
        }: 'invalid_field:lf_srs_v1',
        {
          'lf_srs_v1': jsonEncode({
            'apple': {'b': 1, 'd': '2020-01-02', 'evil': true}
          })
        }: 'invalid_field:lf_srs_v1',
      };
      for (final entry in cases.entries) {
        expect(
            ProgressBackup.validate(_backup(entry.key)).errorCode, entry.value,
            reason: '${entry.key}');
      }
      // نسخة متداخلة سليمة تعدي.
      expect(
        ProgressBackup.validate(_backup({
          'lf_xp_log': jsonEncode({'2020-01-02': 30}),
          'lf_best_scores': jsonEncode({'guess': 80}),
          'lf_srs_v1': jsonEncode({
            'apple': {'b': 2, 'd': '2020-01-05'}
          }),
        })).isValid,
        isTrue,
      );
    });

    test('parse stays compatible with the old API', () {
      expect(ProgressBackup.parse('not json'), isNull);
      expect(ProgressBackup.parse('{"app":"Other","data":{}}'), isNull);
      expect(
          ProgressBackup.parse(
              '{"app":"LingoForge","version":1,"data":{"lf_xp":42}}'),
          isNotNull);
      expect(ProgressBackup.parse('{"app":"LingoForge","data":{"unknown":1}}'),
          isNull);
    });
  });

  group('Progress backup import/export/recovery', () {
    test('export then import round-trips v2 sections', () async {
      SharedPreferences.setMockInitialValues({
        'lf_level': 'B2',
        'lf_xp': 900,
        'lf_learned_words': ['apple', 'cat'],
        'lf_dict_favs': ['apple'],
        'lf_dict_history': ['water'],
        'lf_badges_seen': ['xp100'],
        'lf_ui_language': 'ar',
        'lf_theme_mode': 'dark',
        'lf_sound_on': false,
        'lf_onboarded': true,
      });
      final exported = await ProgressBackup.exportJson();
      expect(ProgressBackup.validate(exported).isValid, isTrue);

      SharedPreferences.setMockInitialValues({});
      expect(await ProgressBackup.importJson(exported), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('lf_level'), 'B2');
      expect(prefs.getInt('lf_xp'), 900);
      expect(prefs.getStringList('lf_dict_favs'), ['apple']);
      expect(prefs.getStringList('lf_badges_seen'), ['xp100']);
      expect(prefs.getString('lf_ui_language'), 'ar');
      expect(prefs.getBool('lf_sound_on'), isFalse);
    });

    test('export excludes corrupt stored values instead of failing', () async {
      SharedPreferences.setMockInitialValues({
        'lf_level': 'B1',
        'lf_xp': 'oops',
      });
      final exported = await ProgressBackup.exportJson();
      final validation = ProgressBackup.validate(exported);
      expect(validation.isValid, isTrue);
      expect(validation.data!.containsKey('lf_xp'), isFalse);
      expect(validation.data!['lf_level'], 'B1');
    });

    test('older valid v1 backup imports without touching v2 sections',
        () async {
      SharedPreferences.setMockInitialValues({
        'lf_xp': 10,
        'lf_points': 55,
        'lf_dict_favs': ['apple'],
        'lf_badges_seen': ['xp100'],
        'lf_ui_language': 'ar',
      });
      final v1 = _backup({
        'lf_level': 'A2',
        'lf_xp': 300,
        'lf_learned_words': ['cat'],
        'lf_weekly_goal': 200,
      }, version: 1);
      expect(await ProgressBackup.importJson(v1), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('lf_xp'), 300);
      // غائب من نطاق v1 لكنه داخل نطاقها: اتمسح (معاينة بتوضح ده).
      expect(prefs.get('lf_points'), isNull);
      // خارج نطاق v1: ما اتمسش.
      expect(prefs.getStringList('lf_dict_favs'), ['apple']);
      expect(prefs.getStringList('lf_badges_seen'), ['xp100']);
      expect(prefs.getString('lf_ui_language'), 'ar');

      // الاسترجاع بعد استيراد v1 لا يمس أقسام v2 ويرجع التقدم.
      expect(await ProgressBackup.restoreRecovery(), isTrue);
      final restored = await SharedPreferences.getInstance();
      expect(restored.getInt('lf_xp'), 10);
      expect(restored.getInt('lf_points'), 55);
      expect(restored.getStringList('lf_dict_favs'), ['apple']);
      expect(restored.getString('lf_ui_language'), 'ar');
    });

    test('failed import leaves progress untouched and writes no recovery',
        () async {
      SharedPreferences.setMockInitialValues({
        'lf_level': 'C1',
        'lf_xp': 5000,
        'lf_learned_words': ['apple'],
      });
      expect(
          await ProgressBackup.importJson(_backup({'lf_xp': 'evil'})), isFalse);
      expect(await ProgressBackup.importJson('garbage'), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('lf_level'), 'C1');
      expect(prefs.getInt('lf_xp'), 5000);
      expect(prefs.getStringList('lf_learned_words'), ['apple']);
      expect(await ProgressBackup.hasRecovery(), isFalse);
    });

    test('recovery copy restores pre-import state and is reversible', () async {
      SharedPreferences.setMockInitialValues({
        'lf_level': 'A1',
        'lf_xp': 100,
      });
      expect(
          await ProgressBackup.importJson(
              _backup({'lf_level': 'B1', 'lf_xp': 999})),
          isTrue);
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('lf_xp'), 999);
      expect(await ProgressBackup.hasRecovery(), isTrue);

      expect(await ProgressBackup.restoreRecovery(), isTrue);
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('lf_level'), 'A1');
      expect(prefs.getInt('lf_xp'), 100);

      // الاسترجاع نفسه قابل للعكس.
      expect(await ProgressBackup.restoreRecovery(), isTrue);
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('lf_xp'), 999);
    });
  });

  group('Storage corruption and migration', () {
    test('UserProgress load survives per-key corruption', () async {
      SharedPreferences.setMockInitialValues({
        'lf_level': 3,
        'lf_xp': 'lots',
        'lf_points': -5,
        'lf_streak': 999999,
        'lf_last_day': '2020-02-30',
        'lf_learned_words': ['apple', 42, '', 'cat'],
        'lf_xp_log':
            jsonEncode({'2020-01-02': 30, 'bad-date': 10, '2020-01-03': 'x'}),
        'lf_best_scores': 'not json',
        'lf_challenge_day': 20200102,
      });
      final p = await UserProgress.load();
      expect(p.level, isNull);
      expect(p.xp, 0);
      expect(p.points, 0);
      expect(p.streak, 36500);
      expect(p.lastPlayedDay, isNull);
      expect(p.learnedWords, {'apple', 'cat'});
      expect(p.xpLog, {'2020-01-02': 30});
      expect(p.bestScores, isEmpty);
      expect(p.lastChallengeDay, isNull);
    });

    test('migration: old data without schema loads and saves with schema',
        () async {
      SharedPreferences.setMockInitialValues({
        'lf_level': 'B1',
        'lf_xp': 123,
        'lf_learned_words': ['apple'],
      });
      final p = await UserProgress.load();
      expect(p.level, 'B1');
      expect(p.xp, 123);
      expect(await p.save(), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('lf_progress_schema'), UserProgress.schemaVersion);
      expect(prefs.getInt('lf_xp'), 123);
      expect(prefs.getStringList('lf_learned_words'), ['apple']);
    });

    test('stale nullable days and level are removed on save', () async {
      SharedPreferences.setMockInitialValues({
        'lf_level': 'A2',
        'lf_last_day': '2020-01-02',
        'lf_challenge_day': '2020-01-02',
      });
      final p = await UserProgress.load();
      p.level = null;
      p.lastPlayedDay = null;
      p.lastChallengeDay = null;
      expect(await p.save(), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.get('lf_level'), isNull);
      expect(prefs.get('lf_last_day'), isNull);
      expect(prefs.get('lf_challenge_day'), isNull);
    });

    test('SRS partial corruption repairs one card, keeps the rest', () async {
      final now = DateTime(2026, 6, 15);
      SharedPreferences.setMockInitialValues({
        'lf_srs_v1': jsonEncode({
          'apple': {'b': 3, 'd': '2026-06-20'},
          'cat': {'b': 99, 'd': 'not-a-date'},
          'dog': 'junk',
          'bird': {'b': 'two', 'd': '2026-06-10'},
        }),
      });
      final srs = await SrsStore.load(now: now);
      expect(srs.cardCount, 4);
      expect(srs.boxOf('apple'), 3);
      expect(srs.dueOf('apple'), '2026-06-20');
      expect(srs.boxOf('cat'), 6); // اتقفل على الحد الأقصى
      expect(srs.dueOf('cat'), '2026-06-15'); // مستحق النهاردة
      expect(srs.boxOf('dog'), 0);
      expect(srs.dueOf('dog'), '2026-06-15');
      expect(srs.boxOf('bird'), 0);
      expect(srs.dueOf('bird'), '2026-06-10');
    });

    test('SRS wholly malformed storage loads empty without deleting it',
        () async {
      SharedPreferences.setMockInitialValues({'lf_srs_v1': '{broken'});
      final srs = await SrsStore.load();
      expect(srs.cardCount, 0);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('lf_srs_v1'), '{broken');

      SharedPreferences.setMockInitialValues({'lf_srs_v1': 42});
      expect((await SrsStore.load()).cardCount, 0);
    });

    test('dictionary library and weekly goal read defensively', () async {
      SharedPreferences.setMockInitialValues({
        'lf_dict_favs': 'apple',
        'lf_dict_history': ['Water', 42, 'water', ''],
        'lf_weekly_goal': 'lots',
      });
      final lib = await DictLibrary.load();
      expect(lib.favorites, isEmpty);
      expect(lib.history, ['water']);
      expect(await WeeklyGoal.load(), WeeklyGoal.defaultGoal);

      await WeeklyGoal.save(123); // قيمة غير مسموحة: تتجاهل
      expect(await WeeklyGoal.load(), WeeklyGoal.defaultGoal);
      await WeeklyGoal.save(200);
      expect(await WeeklyGoal.load(), 200);
    });

    test('badges: first run is silent, pending does not mark seen', () async {
      final p = UserProgress(xp: 150);
      expect(await BadgeTracker.pendingUnlocked(p), isEmpty);
      var prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('lf_badges_seen'), contains('xp100'));

      final p2 = UserProgress(xp: 600);
      final pending = await BadgeTracker.pendingUnlocked(p2);
      expect(pending.map((b) => b.id), contains('xp500'));
      prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('lf_badges_seen'), isNot(contains('xp500')));

      await BadgeTracker.markSeen(pending.map((b) => b.id));
      expect(await BadgeTracker.pendingUnlocked(p2), isEmpty);
    });

    test('badges: corrupt seen value is preserved, no retro celebration',
        () async {
      SharedPreferences.setMockInitialValues({'lf_badges_seen': 'xp100'});
      final p = UserProgress(xp: 600);
      expect(await BadgeTracker.pendingUnlocked(p), isEmpty);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.get('lf_badges_seen'), 'xp100');
    });
  });
}
