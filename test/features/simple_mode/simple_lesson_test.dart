import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/brand/app_id.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/core/localization/cupertino_localizations_bo.dart';
import 'package:flutter_pecha/core/localization/material_localizations_bo.dart';
import 'package:flutter_pecha/core/storage/storage_keys.dart';
import 'package:flutter_pecha/core/utils/local_storage_service.dart';
import 'package:flutter_pecha/features/plans/data/models/plan_subtask_audio.dart';
import 'package:flutter_pecha/features/simple_mode/data/simple_lesson_repository.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_lesson.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/lesson_player.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/providers/simple_mode_providers.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/screens/simple_home_screen.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/screens/simple_prayer_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _MemoryStorage implements LocalStorageService {
  final values = <String, Object>{};

  @override
  Future<T?> get<T>(String key) async => values[key] as T?;

  @override
  Future<bool> set<T>(String key, T value) async {
    values[key] = value as Object;
    return true;
  }

  @override
  Future<bool> remove(String key) async => values.remove(key) != null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeVoice implements LessonVoice {
  final positions = StreamController<Duration>.broadcast(sync: true);
  final states = StreamController<bool>.broadcast(sync: true);
  final ends = StreamController<void>.broadcast(sync: true);
  final breaks = StreamController<void>.broadcast(sync: true);
  Completer<void>? loading;
  final loads = <(Uri, Duration)>[];
  final seeks = <Duration>[];
  bool isBroken = false;

  @override
  Stream<Duration> get position => positions.stream;
  @override
  Stream<bool> get playing => states.stream;
  @override
  Stream<void> get ended => ends.stream;
  @override
  Stream<void> get broken => breaks.stream;

  @override
  Future<Duration?> load(Uri recording, Duration at) async {
    if (isBroken) throw const SocketException('no internet');
    loads.add((recording, at));
    await loading?.future;
    return null;
  }

  @override
  Future<void> play() async => states.add(true);
  @override
  Future<void> pause() async => states.add(false);
  @override
  Future<void> seek(Duration to) async => seeks.add(to);
  @override
  Future<void> dispose() async {}
}

/// Answers each path, and keeps what was asked.
class _Server implements HttpClientAdapter {
  _Server(this.answer);

  final Object? Function(RequestOptions request) answer;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = answer(options);
    if (body == null) throw const SocketException('no internet');
    return ResponseBody.fromString(
      body is String ? body : jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [
          body is String ? 'audio/mp4' : Headers.jsonContentType,
        ],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _source = LessonSource(space: 'ours', language: 'bo');

Map<String, dynamic> _audio(String id, int order, {int? ms = 60000}) => {
  'id': id,
  'title': id,
  'audio_url': 'https://files.example/$id.m4a?signature=x',
  'duration_ms': ms,
  'display_order': order,
};

Map<String, dynamic> _day(List<Map<String, dynamic>> audios) => {
  'tasks': [
    {
      'subtasks': [
        {'content_type': 'IMAGE', 'content': 'x', 'audios': []},
        {
          'content_type': 'TEXT',
          'content': 'ཀ་ཁ།\nག་ང་།\n\n<small>ལན་གསུམ།</small> ཅ་ཆ།',
          'audios': audios,
        },
      ],
    },
  ],
};

final _lesson =
    SimpleLesson.fromPlanDay({
      'id': 'leu',
      'title': 'ལེའུ་བདུན་མ།',
    }, _day([_audio('b', 1), _audio('a', 0), _audio('c', 2)]))!;

void main() {
  late _MemoryStorage storage;
  setUp(() => storage = _MemoryStorage());

  group('a lesson from a plan', () {
    test('has its recordings in the teacher\'s order', () {
      expect([for (final p in _lesson.parts) p.id], ['a', 'b', 'c']);
    });

    test('lines run on, and an empty line starts a paragraph', () {
      final paragraphs = _lesson.prayer.paragraphs;
      expect(paragraphs, hasLength(2));
      expect(paragraphs.first.single.text, 'ཀ་ཁ། ག་ང་།');
      expect(paragraphs.last.first.isSmall, isTrue);
    });

    test('needs a recording', () {
      expect(SimpleLesson.fromPlanDay({'id': '1'}, _day([])), isNull);
      expect(SimpleLesson.fromPlanDay({'id': '1'}, const {}), isNull);
    });
  });

  group('getting the lesson', () {
    late Directory folder;
    setUp(() => folder = Directory.systemTemp.createTempSync('lesson'));
    tearDown(() => folder.deleteSync(recursive: true));

    SimpleLessonRepository repository(_Server api, [_Server? files]) =>
        SimpleLessonRepository(
          api: Dio(
            BaseOptions(
              baseUrl: 'https://api.example',
              headers: appIdHeaders('migjet'),
            ),
          )..httpClientAdapter = api,
          files: Dio()..httpClientAdapter = files ?? _Server((_) => 'sound'),
          storage: storage,
          folder: () async => folder,
        );

    Object? plans(RequestOptions request) =>
        request.path == '/plans'
            ? {
              'plans': [
                {
                  'id': 'old',
                  'title': 'old',
                  'start_date': '2026-12-01',
                  'group_id': 'ours',
                },
                {'id': 'undated', 'title': 'undated', 'group_id': 'ours'},
                {
                  'id': 'new',
                  'title': 'new',
                  'start_date': '2026-12-29',
                  'group_id': 'ours',
                },
                {
                  'id': 'other',
                  'title': 'not a lesson',
                  'start_date': '2026-12-30',
                  'group_id': 'another',
                },
              ],
            }
            : _day([_audio('a', 0)]);

    test('asks as Migjet, and takes the newest plan of the space', () async {
      final api = _Server(plans);
      final lesson = await repository(api).fetch(_source);
      expect(lesson!.id, 'new');
      expect(api.requests.first.headers['X-Application'], 'migjet');
      expect(api.requests.first.queryParameters['language'], 'bo');
    });

    test('can ask as another app while the space is only there', () async {
      final api = _Server(plans);
      await repository(api).fetch(
        const LessonSource(
          space: 'ours',
          language: 'bo',
          application: 'webuddhist',
        ),
      );
      expect(
        {for (final r in api.requests) r.headers['X-Application']},
        {'webuddhist'},
      );
    });

    test('looks on every page of plans', () async {
      Object? answer(RequestOptions request) {
        if (request.path != '/plans') return _day([_audio('a', 0)]);
        final skip = request.queryParameters['skip'] as int;
        return {
          'plans': [
            for (var i = skip; i < 51 && i < skip + 50; i++)
              {'id': '$i', 'title': '$i', 'group_id': i == 50 ? 'ours' : 'x'},
          ],
        };
      }

      expect((await repository(_Server(answer)).fetch(_source))!.id, '50');
    });

    test('a plan with no days does not hide the lesson before it', () async {
      final lessons = repository(
        _Server(
          (request) =>
              request.path == '/plans/new/days/1'
                  ? throw DioException.badResponse(
                    statusCode: 404,
                    requestOptions: request,
                    response: Response(
                      requestOptions: request,
                      statusCode: 404,
                    ),
                  )
                  : plans(request),
        ),
      );
      expect((await lessons.fetch(_source))!.id, 'old');
    });

    test('opening the lesson twice downloads each recording once', () async {
      final files = _Server((_) => 'sound');
      final lessons = repository(_Server(plans), files);
      await Future.wait([lessons.download(_lesson), lessons.download(_lesson)]);
      expect(files.requests, hasLength(3));
      expect((await lessons.locate(_lesson.parts.last)).scheme, 'file');
    });

    test('is saved for no internet, and leaves when taken back', () async {
      await repository(_Server(plans)).fetch(_source);
      final offline = repository(_Server((_) => null));
      await expectLater(offline.fetch(_source), throwsA(isA<DioException>()));
      expect((await offline.saved())!.id, 'new');

      final empty = repository(_Server((_) => {'plans': []}));
      expect(await empty.fetch(_source), isNull);
      expect(await empty.saved(), isNull);
    });

    test('recordings are kept, without sending the app\'s headers', () async {
      final files = _Server((_) => 'sound');
      final lessons = repository(_Server(plans), files);
      final part = _lesson.parts.first;
      expect((await lessons.locate(part)).scheme, 'https');
      await lessons.download(_lesson);
      final saved = await lessons.locate(part);
      expect(saved.scheme, 'file');
      expect(saved.path, endsWith('/a.m4a'));
      expect(files.requests, hasLength(3));
      expect(files.requests.first.headers, isNot(contains('X-Application')));

      // A new lesson clears what the old one kept.
      await lessons.fetch(_source);
      expect((await lessons.locate(_lesson.parts.last)).scheme, 'https');
      expect((await lessons.locate(part)).scheme, 'file');
    });

    test('a recording ID can\'t leave the folder', () async {
      const part = PlanSubtaskAudio(
        id: '../../secret',
        title: '',
        audioUrl: 'https://files.example/x.mp3',
      );
      final lessons = repository(_Server(plans));
      await lessons.download(
        const SimpleLesson(id: '1', title: '', text: '', parts: [part]),
      );
      final file = await lessons.locate(part);
      expect(file.scheme, 'file');
      expect(file.toFilePath(), startsWith('${folder.path}/simple_lesson/'));
      expect(file.path, isNot(contains('..')));
    });
  });

  group('the player', () {
    late _FakeVoice voice;
    setUp(() => voice = _FakeVoice());

    LessonPlayer player() => LessonPlayer(
      lesson: _lesson,
      voice: voice,
      storage: storage,
      locate: (part) async => Uri.parse(part.audioUrl),
    );

    test('one part runs into the next, and stops after the last', () async {
      final p = player();
      await p.toggle();
      voice.ends.add(null);
      await pumpEventQueue();
      expect((p.part, p.isPlaying, p.isHeard(0)), (1, true, true));
      voice.ends.add(null);
      await pumpEventQueue();
      voice.ends.add(null);
      await pumpEventQueue();
      expect((p.part, p.isPlaying, p.isHeard(2)), (2, false, true));
      expect(voice.loads, hasLength(3));
      p.dispose();
    });

    test('each part goes on where it was left, also next time', () async {
      final first = player();
      await first.toggle();
      voice.positions.add(const Duration(seconds: 20));
      await first.open(1);
      voice.positions.add(const Duration(seconds: 7));
      await first.toggle();
      first.dispose();
      await pumpEventQueue();

      voice = _FakeVoice();
      final second = player();
      await second.toggle();
      expect(second.part, 1);
      expect(voice.loads.single.$2, const Duration(seconds: 7));
      await second.open(0);
      expect(voice.loads.last.$2, const Duration(seconds: 20));
      second.dispose();
    });

    test('skipping to a part does not mark the one before as heard', () async {
      final p = player();
      await p.open(2);
      expect(p.isHeard(0), isFalse);
      expect(p.isPlaying, isFalse);
      p.dispose();
    });

    test('goes back 30 seconds, never before the start', () async {
      final p = player();
      await p.toggle();
      voice.positions.add(const Duration(seconds: 50));
      await p.back();
      await p.back();
      expect(voice.seeks, [const Duration(seconds: 20), Duration.zero]);
      p.dispose();
    });

    test('a phone call shows play again', () async {
      final p = player();
      await p.toggle();
      voice.states.add(false);
      expect(p.isPlaying, isFalse);
      p.dispose();
    });

    test('with no internet it says so, and can be pressed again', () async {
      voice.isBroken = true;
      final p = player();
      await p.toggle();
      expect((p.isPlaying, p.failed), (false, true));
      voice.isBroken = false;
      await p.toggle();
      expect((p.isPlaying, p.failed), (true, false));
      p.dispose();
    });

    test('says so when it breaks off, and play goes on from there', () async {
      final p = player();
      await p.toggle();
      voice.positions.add(const Duration(seconds: 12));
      voice.breaks.add(null);
      await pumpEventQueue();
      expect((p.isPlaying, p.failed), (false, true));
      await p.toggle();
      expect((p.isPlaying, p.failed), (true, false));
      expect(voice.loads.last.$2, const Duration(seconds: 12));
      p.dispose();
    });

    test('a finished part keeps its tick, whatever its length', () async {
      final first = player();
      await first.toggle();
      voice.ends.add(null);
      await pumpEventQueue();
      first.dispose();
      await pumpEventQueue();
      final saved =
          jsonDecode(storage.values[StorageKeys.simpleLessonPlace]! as String)
              as Map<String, dynamic>;
      (saved['heard'] as Map<String, dynamic>)['a'] = 59900;
      storage.values[StorageKeys.simpleLessonPlace] = jsonEncode(saved);

      voice = _FakeVoice();
      final second = player();
      await second.open(0);
      expect(second.isHeard(0), isFalse);
      await second.toggle();
      expect(voice.loads.single.$2, Duration.zero);
      second.dispose();
    });

    test('back is kept when pressed while a part loads', () async {
      final first = player();
      await first.toggle();
      voice.positions.add(const Duration(seconds: 50));
      await first.toggle();
      first.dispose();
      await pumpEventQueue();

      voice = _FakeVoice()..loading = Completer<void>();
      final second = player();
      unawaited(second.toggle());
      await pumpEventQueue();
      await second.back();
      voice.loading!.complete();
      await pumpEventQueue();
      expect(voice.seeks, [const Duration(seconds: 20)]);
      second.dispose();
    });

    test('another lesson starts from its beginning', () async {
      storage.values[StorageKeys.simpleLessonPlace] = jsonEncode({
        'lesson': 'other',
        'part': 'b',
        'heard': {'a': 5000},
      });
      final p = player();
      await p.toggle();
      expect(p.part, 0);
      expect(voice.loads.single.$2, Duration.zero);
      p.dispose();
    });
  });

  group('on the page', () {
    final home = SimpleHome.fromJson(
      jsonDecode(
            File('brand/migjet/assets/simple_home.json').readAsStringSync(),
          )
          as Map<String, dynamic>,
    );

    Future<_FakeVoice> pump(
      WidgetTester tester, {
      SimpleLesson? lesson,
      String language = 'bo',
      Size size = const Size(390, 844),
      double textScale = 1,
      Stream<SimpleLesson?>? lessons,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final voice = _FakeVoice();
      final folder = Directory.systemTemp;
      final router = GoRouter(
        initialLocation: '/simple',
        routes: [
          GoRoute(
            path: '/simple',
            builder: (_, __) => const SimpleHomeScreen(),
            routes: [
              GoRoute(
                path: ':id',
                builder:
                    (_, state) => SimplePrayerScreen(
                      brickId: state.pathParameters['id']!,
                    ),
              ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            localStorageServiceProvider.overrideWithValue(storage),
            simpleHomeProvider.overrideWith((ref) => home),
            simplePrayersProvider.overrideWith((ref) => const {}),
            simpleTodayProvider.overrideWithValue(DateTime(2026, 12, 31)),
            simpleLessonProvider.overrideWith(
              (ref) => lessons ?? Stream.value(lesson),
            ),
            simpleLessonRepositoryProvider.overrideWithValue(
              _NoFiles(storage, folder),
            ),
            lessonVoiceProvider.overrideWithValue(() => voice),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            locale: Locale(language),
            supportedLocales: const [Locale('bo'), Locale('en')],
            localizationsDelegates: const [
              MaterialLocalizationsBo.delegate,
              CupertinoLocalizationsBo.delegate,
              ...AppLocalizations.localizationsDelegates,
            ],
            builder:
                (context, child) => MediaQuery.withClampedTextScaling(
                  minScaleFactor: textScale,
                  maxScaleFactor: textScale,
                  child: child!,
                ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return voice;
    }

    testWidgets('without a lesson, Learn is coming soon', (tester) async {
      await pump(tester, language: 'en');
      await tester.tap(find.text('Learn'));
      await tester.pumpAndSettle();
      expect(find.byType(SimplePrayerScreen), findsNothing);
    });

    testWidgets('Learn opens the lesson, and play is the teacher\'s voice', (
      tester,
    ) async {
      final voice = await pump(tester, lesson: _lesson);
      await tester.tap(find.text('ལེའུ་བདུན་མ།'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ཀ་ཁ། ག་ང་།'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      expect(voice.loads, hasLength(1));
      expect(find.byIcon(Icons.pause), findsOneWidget);
      voice.ends.add(null);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
    });

    testWidgets('a newer lesson waits until the page is opened again', (
      tester,
    ) async {
      final lessons = StreamController<SimpleLesson?>();
      addTearDown(lessons.close);
      lessons.add(_lesson);
      final voice = await pump(tester, lessons: lessons.stream);
      await tester.tap(find.text('ལེའུ་བདུན་མ།'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      for (final next in [
        SimpleLesson(
          id: 'newer',
          title: 'གསར་པ།',
          text: 'ཨ།',
          parts: _lesson.parts,
        ),
        null,
      ]) {
        lessons.add(next);
        await tester.pumpAndSettle();
        expect(find.textContaining('ཀ་ཁ། ག་ང་།'), findsOneWidget);
        expect(find.byIcon(Icons.pause), findsOneWidget);
      }
      expect(voice.loads, hasLength(1));
    });

    for (final (size, scale) in [
      (const Size(320, 568), 1.0),
      (const Size(390, 844), 2.0),
      (const Size(844, 390), 1.0),
    ]) {
      testWidgets('nothing overflows: $size, text x$scale', (tester) async {
        await pump(tester, lesson: _lesson, size: size, textScale: scale);
        await tester.ensureVisible(find.text('ལེའུ་བདུན་མ།'));
        await tester.tap(find.text('ལེའུ་བདུན་མ།'));
        await tester.pumpAndSettle();
        expect(find.byType(SimplePrayerScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}

class _NoFiles extends SimpleLessonRepository {
  _NoFiles(LocalStorageService storage, Directory folder)
    : super(
        api: Dio(),
        files: Dio(),
        storage: storage,
        folder: () async => folder,
      );

  @override
  Future<Uri> locate(PlanSubtaskAudio part) async => Uri.parse(part.audioUrl);

  @override
  Future<void> download(SimpleLesson lesson) async {}
}
