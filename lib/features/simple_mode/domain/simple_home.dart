import 'dart:ui';

import 'package:flutter_pecha/features/calendar/domain/tibetan_calendar_service.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_lesson.dart';

/// What the Simple Home shows, read from the brand's `simple_home.json`.
class SimpleHome {
  const SimpleHome({
    required this.pageLight,
    required this.pageDark,
    required this.inkLight,
    required this.inkDark,
    required this.accent,
    required this.bricks,
    this.notice,
  });

  factory SimpleHome.fromJson(Map<String, dynamic> json) {
    final page = json['page'] as Map<String, dynamic>;
    final ink = json['ink'] as Map<String, dynamic>;
    final notice = json['notice'] as Map<String, dynamic>?;
    return SimpleHome(
      pageLight: _color(page['light']),
      pageDark: _color(page['dark']),
      inkLight: _color(ink['light']),
      inkDark: _color(ink['dark']),
      accent: _color(json['accent']),
      bricks: [
        for (final brick in json['bricks'] as List)
          SimpleBrick.fromJson(brick as Map<String, dynamic>),
      ],
      notice: notice == null ? null : SimpleNotice.fromJson(notice),
    );
  }

  final Color pageLight;
  final Color pageDark;
  final Color inkLight;
  final Color inkDark;
  final Color accent;
  final List<SimpleBrick> bricks;

  /// The one notification, or null when there is nothing to hear.
  final SimpleNotice? notice;

  Color page(Brightness brightness) =>
      brightness == Brightness.dark ? pageDark : pageLight;

  Color ink(Brightness brightness) =>
      brightness == Brightness.dark ? inkDark : inkLight;

  SimpleBrick? brick(String id) {
    for (final brick in bricks) {
      if (brick.id == id) return brick;
    }
    return null;
  }

  /// The bricks for [today], in order. A session brick shows only on its own
  /// dates, and takes the place of the ones marked `hideOnSessionDays`.
  List<SimpleBrick> bricksOn(DateTime today) {
    final shown = bricks.where((b) => b.isShownOn(today)).toList();
    if (shown.any((b) => b.dates != null)) {
      shown.removeWhere((b) => b.hideOnSessionDays);
    }
    return shown;
  }

  static Color _color(Object? hex) =>
      Color(0xFF000000 | int.parse((hex! as String).substring(1), radix: 16));
}

/// One large button on the Simple Home.
class SimpleBrick {
  const SimpleBrick({
    required this.id,
    required this.name,
    required this.picture,
    required this.background,
    required this.ink,
    this.prayers = const [],
    this.dates,
    this.lunarDay,
    this.hideOnSessionDays = false,
    this.lessons,
  });

  factory SimpleBrick.fromJson(Map<String, dynamic> json) => SimpleBrick(
    id: json['id'] as String,
    name: LocalText.fromJson(json['name']),
    picture: json['picture'] as String,
    background: SimpleHome._color(json['background']),
    ink: SimpleHome._color(json['ink']),
    prayers: [...(json['prayers'] as List).cast<String>()],
    dates: switch (json['dates']) {
      final List<dynamic> dates => {
        for (final date in dates) _day(DateTime.parse(date as String)),
      },
      _ => null,
    },
    lunarDay: json['lunarDay'] as int?,
    hideOnSessionDays: json['hideOnSessionDays'] as bool? ?? false,
    lessons: switch (json['lessons']) {
      final Map<String, dynamic> lessons => LessonSource.fromJson(lessons),
      _ => null,
    },
  );

  final String id;
  final LocalText name;

  /// File name in the brand's assets folder.
  final String picture;
  final Color background;
  final Color ink;

  /// The prayers it opens, by their id in `simple_prayers.json`.
  final List<String> prayers;

  /// The days it shows on, for an in-person session. Null: every day.
  final Set<DateTime>? dates;

  /// The day of the Tibetan month its prayers are said on.
  final int? lunarDay;
  final bool hideOnSessionDays;

  /// Set when it opens the newest lesson, not prayers.
  final LessonSource? lessons;

  /// Shown but can't be pressed: it has nothing to open yet. A brick with
  /// [lessons] is ready once a lesson was found.
  bool get isComingSoon => prayers.isEmpty;

  bool isShownOn(DateTime today) => dates?.contains(_day(today)) ?? true;

  static DateTime _day(DateTime date) =>
      DateTime(date.year, date.month, date.day);
}

/// Text in the interface languages the brand offers.
class LocalText {
  const LocalText(this._values);

  factory LocalText.fromJson(Object? json) =>
      LocalText((json! as Map).cast<String, String>());

  final Map<String, String> _values;

  /// The language [of] shows for [code]: itself, else the first one given.
  String languageFor(String code) =>
      _values.containsKey(code) ? code : _values.keys.first;

  String of(String code) => _values[languageFor(code)]!;
}

/// News that is heard, not read: a line of text and a recorded voice.
class SimpleNotice {
  const SimpleNotice({required this.text, required this.audioUrl});

  factory SimpleNotice.fromJson(Map<String, dynamic> json) => SimpleNotice(
    text: LocalText.fromJson(json['text']),
    audioUrl: json['audioUrl'] as String,
  );

  final LocalText text;
  final String audioUrl;
}

/// A prayer set like a book: the words run on inside each paragraph.
class SimplePrayer {
  const SimplePrayer({
    required this.title,
    required this.paragraphs,
    this.source,
  });

  factory SimplePrayer.fromJson(Map<String, dynamic> json) => SimplePrayer(
    title: json['title'] as String,
    source: json['source'] as String?,
    paragraphs: [
      for (final paragraph in json['paragraphs'] as List)
        PrayerRun.parse(paragraph as String),
    ],
  );

  final String title;
  final List<List<PrayerRun>> paragraphs;

  /// Where the text comes from, when its licence asks us to say so.
  final String? source;
}

/// Words in one size. [isSmall] is yigchung, the small instructions.
class PrayerRun {
  const PrayerRun(this.text, {this.isSmall = false});

  final String text;
  final bool isSmall;

  static final _small = RegExp('<small>(.*?)</small>');

  /// Splits [source] at its `<small>` marks, as plan texts write yigchung.
  static List<PrayerRun> parse(String source) {
    final runs = <PrayerRun>[];
    var at = 0;
    for (final match in _small.allMatches(source)) {
      if (match.start > at) {
        runs.add(PrayerRun(source.substring(at, match.start)));
      }
      runs.add(PrayerRun(match.group(1)!, isSmall: true));
      at = match.end;
    }
    if (at < source.length) runs.add(PrayerRun(source.substring(at)));
    return runs;
  }
}

/// The next date on or after [from] that is [lunarDay] of a Tibetan month.
///
/// The calendar skips some days; the prayers of a skipped day are shown on
/// the day before it.
DateTime? nextLunarDay(
  TibetanCalendarService calendar,
  int lunarDay,
  DateTime from,
) {
  for (var i = 0; i < 62; i++) {
    final date = DateTime(from.year, from.month, from.day + i);
    if (calendar.fromWestern(date).day == lunarDay) return date;
    final next = calendar.fromWestern(
      DateTime(from.year, from.month, from.day + i + 1),
    );
    if (next.isPreviousDaySkipped && next.day % 30 == (lunarDay + 1) % 30) {
      return date;
    }
  }
  return null;
}
