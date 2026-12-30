import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_pecha/core/constants/app_config.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/core/theme/font_config.dart';
import 'package:flutter_pecha/core/utils/local_storage_service.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_lesson.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/lesson_player.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/providers/simple_mode_providers.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_controls.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// All the prayers of one brick on one long page, set like a prayer book:
/// each title in the middle, the words running on, yigchung small in the
/// same line. Play moves the page slowly; there is no recording yet.
///
/// A brick with lessons shows the newest lesson's text the same way. There
/// play is the teacher's voice, and the page stays where the elder puts it:
/// nobody has marked which words are said when.
class SimplePrayerScreen extends ConsumerStatefulWidget {
  const SimplePrayerScreen({super.key, required this.brickId});

  final String brickId;

  @override
  ConsumerState<SimplePrayerScreen> createState() => _SimplePrayerScreenState();
}

class _SimplePrayerScreenState extends ConsumerState<SimplePrayerScreen>
    with SingleTickerProviderStateMixin {
  /// Time for one line of text to pass, at any letter size.
  static const double _secondsPerLine = 4.5;
  static const double _lineHeight = AppFontConfig.tibetanContentLineHeight;

  final ScrollController _scroll = ScrollController();

  /// The block at scroll offset 0. Blocks before it are laid out upwards, so
  /// it can be found again after the letters change size.
  int _anchor = 0;
  static const _anchorSliver = ValueKey('anchor');
  GlobalKey _before = GlobalKey();
  GlobalKey _after = GlobalKey();

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _isPlaying = false;
  bool _isTouched = false;

  LessonPlayer? _lesson;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void dispose() {
    if (_isPlaying || (_lesson?.isPlaying ?? false)) _keepScreenOn(false);
    _lesson?.dispose();
    _ticker.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// The player for [lesson]. A newer answer about the same recordings keeps
  /// the one that is playing.
  LessonPlayer _playerFor(SimpleLesson lesson) {
    final current = _lesson;
    if (current != null && _sameParts(current.lesson, lesson)) return current;
    current?.dispose();
    final repository = ref.read(simpleLessonRepositoryProvider);
    var wasPlaying = false;
    var hadFailed = false;
    final player = LessonPlayer(
      lesson: lesson,
      voice: ref.read(lessonVoiceProvider)(),
      storage: ref.read(localStorageServiceProvider),
      // Web addresses run out after a while: ask for the newest one.
      locate: (part) {
        final parts =
            ref.read(simpleLessonProvider).valueOrNull?.parts ?? const [];
        return repository.locate(
          parts.where((p) => p.id == part.id).firstOrNull ?? part,
        );
      },
    );
    player.addListener(() {
      if (player.failed && !hadFailed) ref.invalidate(simpleLessonProvider);
      hadFailed = player.failed;
      if (player.isPlaying == wasPlaying) return;
      wasPlaying = player.isPlaying;
      _keepScreenOn(wasPlaying);
    });
    repository.download(lesson).ignore();
    return _lesson = player;
  }

  static bool _sameParts(SimpleLesson a, SimpleLesson b) =>
      a.id == b.id &&
      listEquals(
        [for (final part in a.parts) part.id],
        [for (final part in b.parts) part.id],
      );

  double get _textSize =>
      SimpleTextStepNotifier.sizes[ref.read(simpleTextStepProvider)];

  void _tick(Duration elapsed) {
    // The first frame after a phone call would count the whole call.
    final seconds = math.min((elapsed - _last).inMicroseconds / 1e6, 0.1);
    _last = elapsed;
    if (_isTouched || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.pixels >= position.maxScrollExtent) {
      _setPlaying(false);
      return;
    }
    final size = MediaQuery.textScalerOf(context).scale(_textSize);
    final speed = size * _lineHeight / _secondsPerLine;
    _scroll.jumpTo(
      math.min(position.pixels + speed * seconds, position.maxScrollExtent),
    );
  }

  void _setPlaying(bool isPlaying) {
    if (isPlaying == _isPlaying) return;
    setState(() => _isPlaying = isPlaying);
    _keepScreenOn(isPlaying);
    if (!isPlaying) {
      _ticker.stop();
      return;
    }
    final position = _scroll.hasClients ? _scroll.position : null;
    if (position != null && position.pixels >= position.maxScrollExtent) {
      _moveAnchor(0, 0);
    }
    _last = Duration.zero;
    _ticker.start();
  }

  /// Puts [block] at offset 0 and the page at [offset] below its top.
  void _moveAnchor(int block, double offset) {
    setState(() {
      _anchor = block;
      _before = GlobalKey();
      _after = GlobalKey();
    });
    _scroll.position.correctPixels(offset);
  }

  RenderSliverList? _list(GlobalKey key) =>
      key.currentContext?.findRenderObject() as RenderSliverList?;

  /// The block at the top of the page, and how far into it the page is, from
  /// 0 to 1.
  ({int block, double part, double height})? _place() {
    final pixels = _scroll.position.pixels;
    for (final (list, isBefore) in [
      (_list(_before), true),
      (_list(_after), false),
    ]) {
      for (
        var child = list?.firstChild;
        child != null;
        child = list.childAfter(child)
      ) {
        final height = child.size.height;
        final index = list!.indexOf(child);
        final offset = list.childScrollOffset(child)!;
        final top = isBefore ? -offset - height : offset;
        if (height > 0 && top <= pixels && pixels < top + height) {
          return (
            block: isBefore ? _anchor - 1 - index : _anchor + index,
            part: (pixels - top) / height,
            height: height,
          );
        }
      }
    }
    return null;
  }

  /// Changes the letter size and keeps the same words at the top.
  void _resize(int by) {
    final before = _textSize;
    final place = _scroll.hasClients ? _place() : null;
    ref.read(simpleTextStepProvider.notifier).change(by);
    if (place == null) return;
    // Larger letters make taller lines and more of them. This is close; the
    // next frame knows the real height.
    final growth = math.pow(_textSize / before, 2);
    _moveAnchor(place.block, place.part * place.height * growth);
    final list = _after;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || list != _after) return;
      final sliver = _list(list);
      final block = sliver?.firstChild;
      if (block == null || sliver!.indexOf(block) != 0) return;
      _scroll.jumpTo(
        math.min(
          place.part * block.size.height,
          _scroll.position.maxScrollExtent,
        ),
      );
    });
  }

  static void _keepScreenOn(bool on) {
    // A phone that can't do it keeps its normal screen timeout.
    WakelockPlus.toggle(enable: on).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(simpleHomeProvider).valueOrNull;
    final prayers = ref.watch(simplePrayersProvider).valueOrNull;
    final brick = home?.brick(widget.brickId);
    if (home == null || prayers == null || brick == null) {
      return const Scaffold();
    }
    final lesson =
        brick.lessons == null
            ? null
            : ref.watch(simpleLessonProvider).valueOrNull;
    final player = lesson == null ? null : _playerFor(lesson);
    final l10n = AppLocalizations.of(context)!;
    final brightness = Theme.of(context).brightness;
    final ink = home.ink(brightness);
    // The brick's colour stays on its page. On a dark page it is too dark
    // for words, so they take the page's ink.
    final heading = brightness == Brightness.dark ? ink : brick.background;
    final step = ref.watch(simpleTextStepProvider);
    final size = SimpleTextStepNotifier.sizes[step];
    final blocks = [
      if (lesson != null) ..._blocks(lesson.prayer),
      for (final id in brick.prayers)
        if (prayers[id] case final prayer?) ..._blocks(prayer),
    ];

    Widget block(int i) => blocks[i].build(size, ink: ink, heading: heading);

    return Scaffold(
      backgroundColor: home.page(brightness),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  SimpleRoundButton(
                    label: l10n.back,
                    size: 60,
                    color: brick.background,
                    onPressed: () => context.pop(),
                    child: Icon(Icons.arrow_back, size: 36, color: brick.ink),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SimpleText(brick.name, size: 25, color: heading),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Listener(
                onPointerDown: (_) => _isTouched = true,
                onPointerUp: (_) => _isTouched = false,
                onPointerCancel: (_) => _isTouched = false,
                child: CustomScrollView(
                  controller: _scroll,
                  center: _anchorSliver,
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: SliverList.builder(
                        key: _before,
                        itemCount: _anchor,
                        itemBuilder: (_, i) => block(_anchor - 1 - i),
                      ),
                    ),
                    SliverPadding(
                      key: _anchorSliver,
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 64),
                      sliver: SliverList.builder(
                        key: _after,
                        itemCount: blocks.length - _anchor,
                        itemBuilder: (_, i) => block(_anchor + i),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (player == null)
              SimpleControls(
                brick: brick,
                isPlaying: _isPlaying,
                step: step,
                ink: ink,
                onPlay: () => _setPlaying(!_isPlaying),
                onResize: _resize,
              )
            else
              ListenableBuilder(
                listenable: player,
                builder:
                    (_, __) => SimpleControls(
                      brick: brick,
                      isPlaying: player.isPlaying,
                      step: step,
                      ink: ink,
                      onPlay: player.toggle,
                      onResize: _resize,
                      lesson: player,
                    ),
              ),
          ],
        ),
      ),
    );
  }

  static List<_Block> _blocks(SimplePrayer prayer) => [
    _Block.title(prayer.title),
    for (final paragraph in prayer.paragraphs) _Block.words(paragraph),
    if (prayer.source case final source?) _Block.source(source),
  ];
}

/// One piece of the page: a title, a paragraph or where a text comes from.
class _Block {
  const _Block._(this._runs, this._kind);

  _Block.title(String title)
    : this._([PrayerRun('༄༅། །$title')], _BlockKind.title);
  const _Block.words(List<PrayerRun> runs) : this._(runs, _BlockKind.words);
  _Block.source(String source) : this._([PrayerRun(source)], _BlockKind.source);

  final List<PrayerRun> _runs;
  final _BlockKind _kind;

  /// Yigchung against the prayer's own letters.
  static const double _small = 0.66;

  Widget build(double size, {required Color ink, required Color heading}) {
    final style = TextStyle(
      fontFamily: AppConfig.tibetanContentFont,
      fontSize: size,
      height: AppFontConfig.tibetanContentLineHeight,
      leadingDistribution: AppFontConfig.tibetanLeadingDistribution,
      color: ink,
    );
    return switch (_kind) {
      _BlockKind.title => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 4),
        child: Text(
          _runs.single.text,
          textAlign: TextAlign.center,
          style: style.copyWith(color: heading, fontWeight: FontWeight.w700),
        ),
      ),
      _BlockKind.source => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(
          _runs.single.text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: ink.withValues(alpha: 0.75)),
        ),
      ),
      _BlockKind.words => Text.rich(
        TextSpan(
          style: style,
          children: [
            for (final run in _runs)
              TextSpan(
                text: run.text,
                style: run.isSmall ? TextStyle(fontSize: size * _small) : null,
              ),
          ],
        ),
      ),
    };
  }
}

enum _BlockKind { title, words, source }
