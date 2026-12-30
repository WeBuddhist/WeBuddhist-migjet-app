import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_pecha/core/brand/brand.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/core/localization/cupertino_localizations_bo.dart';
import 'package:flutter_pecha/core/localization/material_localizations_bo.dart';
import 'package:flutter_pecha/core/storage/storage_keys.dart';
import 'package:flutter_pecha/core/utils/local_storage_service.dart';
import 'package:flutter_pecha/features/calendar/data/kharag_tibetan_calendar_service.dart';
import 'package:flutter_pecha/features/simple_mode/domain/home_mode.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/providers/simple_mode_providers.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/screens/choose_home_screen.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/screens/simple_home_screen.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/screens/simple_prayer_screen.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_brick_tile.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_notice_brick.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _MemoryStorage implements LocalStorageService {
  _MemoryStorage([Map<String, Object>? values]) : values = {...?values};

  final Map<String, Object> values;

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

class _FakeVoice implements NoticeVoice {
  final played = <String>[];
  var stops = 0;
  Completer<void> _ended = Completer<void>();

  void end() => _ended.complete();

  @override
  Future<void> play(String url) {
    played.add(url);
    _ended = Completer<void>();
    return _ended.future;
  }

  @override
  Future<void> stop() async {
    stops++;
    if (!_ended.isCompleted) _ended.complete();
  }

  @override
  Future<void> dispose() async {}
}

Map<String, dynamic> _json(String file) =>
    jsonDecode(File('brand/migjet/assets/$file').readAsStringSync())
        as Map<String, dynamic>;

final _home = SimpleHome.fromJson(_json('simple_home.json'));
final _prayers = {
  for (final e in _json('simple_prayers.json').entries)
    e.key: SimplePrayer.fromJson(e.value as Map<String, dynamic>),
};

final _sessionDay = DateTime(2026, 12, 30);
final _usualDay = DateTime(2026, 12, 31);

void main() {
  late _MemoryStorage storage;
  late HomeModeNotifier mode;

  setUp(() {
    storage = _MemoryStorage();
    mode = HomeModeNotifier(storage, isEnabled: true);
  });

  Future<void> pump(
    WidgetTester tester,
    String location, {
    DateTime? today,
    String language = 'bo',
    Brightness brightness = Brightness.light,
    double textScale = 1,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/choose-home',
          builder: (_, __) => const ChooseHomeScreen(),
        ),
        GoRoute(
          path: '/simple',
          builder: (_, __) => const SimpleHomeScreen(),
          routes: [
            GoRoute(
              path: ':id',
              builder:
                  (_, state) =>
                      SimplePrayerScreen(brickId: state.pathParameters['id']!),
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
          homeModeProvider.overrideWith((ref) => mode),
          simpleHomeProvider.overrideWith((ref) => _home),
          simplePrayersProvider.overrideWith((ref) => _prayers),
          simpleTodayProvider.overrideWithValue(today ?? _usualDay),
          simpleLessonProvider.overrideWith((ref) => const Stream.empty()),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: ThemeData(brightness: brightness),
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
  }

  List<String> brickIds(WidgetTester tester) => [
    for (final tile in tester.widgetList<SimpleBrickTile>(
      find.byType(SimpleBrickTile),
    ))
      tile.brick.id,
  ];

  group('where each choice goes', () {
    String? go(HomeMode mode, String path, {bool signedIn = false}) {
      final result = simpleModeRedirect(
        path: path,
        mode: mode,
        isSignedIn: signedIn,
      );
      return result.handled ? result.redirect ?? 'stay' : 'usual guard';
    }

    test('waits on the splash until the choice is read', () {
      expect(go(HomeMode.loading, '/home'), '/splash');
      expect(go(HomeMode.loading, '/splash'), 'stay');
    });

    test('a new phone asks first, a signed-in one goes on as before', () {
      expect(go(HomeMode.unset, '/splash'), '/choose-home');
      expect(go(HomeMode.unset, '/home', signedIn: true), 'usual guard');
    });

    test('Simple needs no login and opens nothing else', () {
      expect(go(HomeMode.simple, '/simple'), 'stay');
      expect(go(HomeMode.simple, '/simple/daily'), 'stay');
      expect(go(HomeMode.simple, '/login'), '/simple');
      expect(go(HomeMode.simple, '/home/events/:eventId'), '/simple');
    });

    test('Normal leaves the Simple pages to the usual guard', () {
      expect(go(HomeMode.normal, '/choose-home'), '/login');
      expect(go(HomeMode.normal, '/choose-home', signedIn: true), '/home');
      expect(go(HomeMode.normal, '/login'), 'usual guard');
    });

    test('a link opened before the choice is kept for after login', () {
      String? keep(HomeMode mode, String path) =>
          linkToKeep(path: path, uri: Uri.parse(path), mode: mode);
      expect(keep(HomeMode.unset, '/reader/1?a=b'), '/reader/1?a=b');
      expect(keep(HomeMode.unset, '/home'), isNull);
      expect(keep(HomeMode.unset, '/splash'), isNull);
      expect(keep(HomeMode.simple, '/reader/1'), isNull);
    });

    test('a helper can choose again, signed in or not', () {
      expect(go(HomeMode.choosing, '/simple'), '/choose-home');
      expect(go(HomeMode.choosing, '/home', signedIn: true), '/choose-home');
    });
  });

  group('the saved choice', () {
    test('Simple is remembered', () async {
      await mode.chooseSimple();
      final next = HomeModeNotifier(storage, isEnabled: true);
      await pumpEventQueue();
      expect(next.state, HomeMode.simple);
    });

    test('Normal is asked again until they sign in', () async {
      await mode.chooseSimple();
      await mode.chooseNormal();
      expect(storage.values, isNot(contains(StorageKeys.homeMode)));
    });

    test('a brand without Simple mode is always Normal', () async {
      storage.values[StorageKeys.homeMode] = 'simple';
      final off = HomeModeNotifier(storage, isEnabled: false);
      await pumpEventQueue();
      expect(off.state, HomeMode.normal);
    });
  });

  testWidgets('the first page chooses Simple or Normal', (tester) async {
    await pump(tester, '/choose-home');
    await tester.tap(find.text('སྟབས་བདེ།'));
    expect(mode.state, HomeMode.simple);
    await tester.tap(find.text('སྤྱིར་བཏང་།'));
    expect(mode.state, HomeMode.normal);
    await tester.pumpAndSettle();
  });

  group('Home', () {
    testWidgets('on a session day, its brick comes first', (tester) async {
      await pump(tester, '/simple', today: _sessionDay);
      expect(brickIds(tester), ['session', 'daily', 'namgang', 'learn']);
    });

    testWidgets('on other days there is no session brick', (tester) async {
      await pump(tester, '/simple');
      expect(brickIds(tester), ['daily', 'namgang', 'learn', 'kalop']);
      expect(find.byType(SimpleNoticeBrick), findsNothing);
    });

    testWidgets('shows the Tibetan date and the next Namgang', (tester) async {
      await pump(tester, '/simple', today: _sessionDay);
      expect(find.text('ཚེས་ ༢༡'), findsNothing);
      expect(find.text('ཚེས་ ༢༢'), findsOneWidget);
      expect(find.text('གཟའ་ལྷག་པ།'), findsOneWidget);
      expect(find.text('7/1'), findsOneWidget);
    });

    testWidgets('a brick opens its prayers in one press', (tester) async {
      await pump(tester, '/simple', today: _sessionDay);
      await tester.tap(find.text('བར་དོ་ཐོས་གྲོལ།'));
      await tester.pumpAndSettle();
      expect(find.byType(SimplePrayerScreen), findsOneWidget);
    });

    testWidgets('a brick that is coming soon opens nothing', (tester) async {
      await pump(tester, '/simple');
      await tester.tap(find.text('བཀའ་སློབ།'));
      await tester.pumpAndSettle();
      expect(find.byType(SimplePrayerScreen), findsNothing);
    });

    testWidgets('only holding the moon goes back to the choice', (
      tester,
    ) async {
      await pump(tester, '/simple');
      await mode.chooseSimple();
      final moon = tester.getCenter(find.bySemanticsLabel('འདེམས་རོགས།'));
      await tester.tapAt(moon);
      await tester.pump(const Duration(seconds: 4));
      expect(mode.state, HomeMode.simple);

      final finger = await tester.startGesture(moon);
      await tester.pump(const Duration(seconds: 4));
      expect(mode.state, HomeMode.choosing);
      await finger.up();
    });
  });

  group('the prayer page', () {
    ScrollPosition position(WidgetTester tester) =>
        tester.state<ScrollableState>(find.byType(Scrollable).first).position;

    testWidgets('play moves the page and pause stops it', (tester) async {
      await pump(tester, '/simple/session', today: _sessionDay);
      expect(position(tester).pixels, 0);

      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final moved = position(tester).pixels;
      expect(moved, greaterThan(20));

      await tester.tap(find.byIcon(Icons.pause));
      await tester.pump(const Duration(seconds: 2));
      expect(position(tester).pixels, closeTo(moved, 2));
    });

    testWidgets('coming back after a phone call does not jump ahead', (
      tester,
    ) async {
      await pump(tester, '/simple/session', today: _sessionDay);
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(minutes: 5));
      expect(position(tester).pixels, lessThan(5));
    });

    testWidgets('play keeps the same pace per line in large phone text', (
      tester,
    ) async {
      Future<double> moved(double textScale) async {
        await pump(
          tester,
          '/simple/session',
          today: _sessionDay,
          textScale: textScale,
        );
        await tester.tap(find.byIcon(Icons.play_arrow));
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        final pixels = position(tester).pixels;
        await tester.pumpWidget(const SizedBox());
        return pixels;
      }

      final usual = await moved(1);
      expect(await moved(2), closeTo(usual * 2, 1));
    });

    /// The first letter shown at the top of the page, with the paragraph.
    (String, int) wordsAtTop(WidgetTester tester) {
      final page = tester.getRect(find.byType(CustomScrollView));
      for (final element in find.byType(RichText).evaluate()) {
        final box = element.renderObject! as RenderParagraph;
        final rect = box.localToGlobal(Offset.zero) & box.size;
        if (rect.top <= page.top && rect.bottom > page.top) {
          final at = box.getPositionForOffset(Offset(0, page.top - rect.top));
          return (box.text.toPlainText(), at.offset);
        }
      }
      fail('no words at the top');
    }

    testWidgets('changing the letter size keeps the place', (tester) async {
      await pump(tester, '/simple/session', today: _sessionDay);
      for (var i = 0; i < 12; i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
        await tester.pump();
      }
      final (text, at) = wordsAtTop(tester);

      for (final label in const [
        'ཡི་གེ་ཆེ་རུ་གཏོང་།',
        'ཡི་གེ་ཆེ་རུ་གཏོང་།',
        'ཡི་གེ་ཆུང་དུ་གཏོང་།',
      ]) {
        await tester.tap(find.bySemanticsLabel(label));
        await tester.pumpAndSettle();
        final (newText, newAt) = wordsAtTop(tester);
        expect(newText, text);
        expect(newAt, closeTo(at, 90));
      }

      // The start can still be reached, and it is the title.
      final top = position(tester);
      for (var i = 0; i < 40 && top.pixels > top.minScrollExtent; i++) {
        top.jumpTo(top.minScrollExtent);
        await tester.pump();
      }
      expect(find.textContaining('༄༅། །བར་དོའི'), findsOneWidget);
    });

    testWidgets('the letters grow, and the size is kept', (tester) async {
      await pump(tester, '/simple/daily');
      await tester.tap(find.bySemanticsLabel('ཡི་གེ་ཆེ་རུ་གཏོང་།'));
      await tester.pump();
      expect(storage.values[StorageKeys.simpleTextStep], 2);
    });

    testWidgets('yigchung is smaller, in the same line', (tester) async {
      await pump(tester, '/simple/session', today: _sessionDay);
      final words = tester
          .widgetList<RichText>(find.byType(RichText))
          .map((w) => w.text)
          .firstWhere((t) => t.toPlainText().startsWith('ཟབ་ཆོས་ཞི་ཁྲོ'));
      final sizes = <double?>{};
      words.visitChildren((span) {
        sizes.add(span.style?.fontSize);
        return true;
      });
      expect(sizes, contains(closeTo(27 * 0.66, 0.01)));
    });
  });

  group('the notification', () {
    const notice = SimpleNotice(
      text: LocalText({'bo': 'བར་དོ་ཐོས་གྲོལ།'}),
      audioUrl: 'https://example.org/voice.m4a',
    );

    Future<_FakeVoice> pumpNotice(WidgetTester tester) async {
      final voice = _FakeVoice();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Scaffold(
            body: SimpleNoticeBrick(
              notice: notice,
              accent: Colors.amber,
              ink: Colors.black,
              createVoice: () => voice,
            ),
          ),
        ),
      );
      return voice;
    }

    testWidgets('plays its voice, and shows play again at the end', (
      tester,
    ) async {
      final voice = await pumpNotice(tester);
      await tester.tap(find.byType(SimpleNoticeBrick));
      await tester.pump();
      expect(voice.played, [notice.audioUrl]);
      expect(find.byIcon(Icons.pause), findsOneWidget);
      voice.end();
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    });

    testWidgets('quick presses leave the button right', (tester) async {
      await pumpNotice(tester);
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(SimpleNoticeBrick));
      }
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.pause), findsOneWidget);
    });

    testWidgets('a second press stops it', (tester) async {
      final voice = await pumpNotice(tester);
      await tester.tap(find.byType(SimpleNoticeBrick));
      await tester.pump();
      await tester.tap(find.byType(SimpleNoticeBrick));
      await tester.pumpAndSettle();
      expect(voice.stops, 1);
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    });
  });

  for (final brightness in Brightness.values) {
    for (final language in ['bo', 'en']) {
      testWidgets('nothing overflows: $language, ${brightness.name}', (
        tester,
      ) async {
        for (final size in const [Size(320, 568), Size(390, 844)]) {
          for (final page in [
            '/choose-home',
            '/simple',
            '/simple/namgang',
            '/simple/session',
          ]) {
            await pump(
              tester,
              page,
              today: _sessionDay,
              language: language,
              brightness: brightness,
              textScale: 2,
              size: size,
            );
            expect(tester.takeException(), isNull, reason: '$page at $size');
          }
        }
      });
    }
  }

  group("Migjet's own bricks and prayers", () {
    test('every prayer and picture a brick names is there', () {
      for (final brick in _home.bricks) {
        expect(_prayers.keys, containsAll(brick.prayers));
        expect(
          File('brand/migjet/assets/${brick.picture}').existsSync(),
          isTrue,
        );
      }
    });

    test('small-text marks are all closed', () {
      for (final prayer in _prayers.values) {
        for (final run in prayer.paragraphs.expand((p) => p)) {
          expect(run.text, isNot(contains('small>')));
        }
      }
    });
  });

  group('the next prayer day', () {
    const calendar = KharagTibetanCalendarService();

    test('is today when today is the day', () {
      expect(
        nextLunarDay(calendar, 30, DateTime(2027, 1, 7, 18)),
        DateTime(2027, 1, 7),
      );
    });

    test('is found all year, even when the day is skipped', () {
      for (var i = 0; i < 365; i++) {
        final from = DateTime(2027, 1, 1 + i);
        final next = nextLunarDay(calendar, 30, from);
        expect(next, isNotNull, reason: '$from');
        expect(next!.difference(from).inDays, lessThan(32), reason: '$from');
      }
    });
  });

  test(
    'WeBuddhist has Simple mode off',
    () {
      expect(Brand.featureSimple, Brand.id == 'migjet');
    },
    skip: Brand.id != 'migjet' && Brand.id != 'webuddhist',
  );
}
