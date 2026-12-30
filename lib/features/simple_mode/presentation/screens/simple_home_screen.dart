import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/config/router/app_routes.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/core/l10n/intl_format_locale.dart';
import 'package:flutter_pecha/core/theme/font_config.dart';
import 'package:flutter_pecha/core/utils/tibetan_numerals.dart';
import 'package:flutter_pecha/features/calendar/domain/models/moon_phase.dart';
import 'package:flutter_pecha/features/calendar/presentation/providers/tibetan_calendar_providers.dart';
import 'package:flutter_pecha/features/calendar/presentation/widgets/moon_phase_icon.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/providers/simple_mode_providers.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_brick_tile.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_notice_brick.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// A few large bricks and the Tibetan date. Each opens in one press.
class SimpleHomeScreen extends ConsumerStatefulWidget {
  const SimpleHomeScreen({super.key});

  @override
  ConsumerState<SimpleHomeScreen> createState() => _SimpleHomeScreenState();
}

class _SimpleHomeScreenState extends ConsumerState<SimpleHomeScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A phone left on overnight wakes to the new day's bricks.
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(simpleTodayProvider);
      ref.invalidate(simpleLessonProvider);
    }
  }

  /// Below this the bricks get too small to press, so the page scrolls.
  static const double _smallestHeight = 540;

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(simpleHomeProvider).valueOrNull;
    if (home == null) return const Scaffold();
    final brightness = Theme.of(context).brightness;
    final ink = home.ink(brightness);
    final notice = home.notice;

    return Scaffold(
      backgroundColor: home.page(brightness),
      body: SafeArea(
        child: LayoutBuilder(
          builder:
              (context, constraints) => SingleChildScrollView(
                child: SizedBox(
                  height:
                      constraints.maxHeight < _smallestHeight
                          ? _smallestHeight
                          : constraints.maxHeight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      children: [
                        _DateHeader(ink: ink),
                        ..._rows(home, ink),
                        if (notice != null) ...[
                          const SizedBox(height: 12),
                          SimpleNoticeBrick(
                            notice: notice,
                            accent: home.accent,
                            ink: ink,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
        ),
      ),
    );
  }

  /// The last two bricks share a row; the others go right across, the first
  /// a little taller.
  List<Widget> _rows(SimpleHome home, Color ink) {
    final today = ref.watch(simpleTodayProvider);
    final calendar = ref.watch(tibetanCalendarServiceProvider);
    final bricks = home.bricksOn(today);
    final lesson = ref.watch(simpleLessonProvider).valueOrNull;
    final across = bricks.length > 2 ? bricks.length - 2 : bricks.length;

    Widget tile(SimpleBrick brick, {required bool isWide}) {
      final lunarDay = brick.lunarDay;
      return SimpleBrickTile(
        brick: brick,
        isWide: isWide,
        pageInk: ink,
        lessonTitle: brick.lessons == null ? null : lesson?.title,
        nextDate:
            lunarDay == null ? null : nextLunarDay(calendar, lunarDay, today),
        onPressed: () => context.push(AppRoutes.simplePrayer(brick.id)),
      );
    }

    Widget row(int flex, Widget child) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.only(top: 12),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );

    return [
      for (final (i, brick) in bricks.take(across).indexed)
        row(i == 0 ? 12 : 10, tile(brick, isWide: true)),
      if (across < bricks.length)
        row(
          10,
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: tile(bricks[across], isWide: false)),
              const SizedBox(width: 12),
              Expanded(child: tile(bricks[across + 1], isWide: false)),
            ],
          ),
        ),
    ];
  }
}

/// The moon and the Tibetan date. Holding the moon for three seconds goes
/// back to the first page, for a helper; a tap does nothing.
class _DateHeader extends ConsumerStatefulWidget {
  const _DateHeader({required this.ink});

  final Color ink;

  @override
  ConsumerState<_DateHeader> createState() => _DateHeaderState();
}

class _DateHeaderState extends ConsumerState<_DateHeader> {
  static const _holdTime = Duration(seconds: 3);
  Timer? _hold;

  void _start() {
    _stop();
    _hold = Timer(
      _holdTime,
      () => ref.read(homeModeProvider.notifier).chooseAgain(),
    );
  }

  void _stop() => _hold?.cancel();

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final today = ref.watch(simpleTodayProvider);
    final day =
        ref.watch(tibetanCalendarServiceProvider).fromWestern(today).day;
    final language = Localizations.localeOf(context).languageCode;
    final isTibetan = AppFontConfig.isTibetanLanguage(language);

    Widget line(String text, double size, FontWeight weight) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text,
        maxLines: 1,
        style: simpleTextStyle(language, size, widget.ink, weight: weight),
      ),
    );

    return SizedBox(
      height: 76,
      child: Row(
        children: [
          Listener(
            onPointerDown: (_) => _start(),
            onPointerUp: (_) => _stop(),
            onPointerCancel: (_) => _stop(),
            child: Semantics(
              label: l10n.home_mode_choose,
              onLongPress: ref.read(homeModeProvider.notifier).chooseAgain,
              child: MoonPhaseIcon(phase: moonPhaseForLunarDay(day), size: 64),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  flex: 3,
                  child: line(
                    l10n.simple_home_tibetan_day(
                      isTibetan ? toTibetanDigits(day) : '$day',
                    ),
                    27,
                    FontWeight.w700,
                  ),
                ),
                Flexible(
                  flex: 2,
                  child: line(
                    isTibetan
                        ? _tibetanWeekdays[today.weekday - 1]
                        : DateFormat.EEEE(
                          intlFormatLocaleOf(context),
                        ).format(today),
                    19,
                    FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// `intl` has no Tibetan day names. Monday first.
  static const _tibetanWeekdays = [
    'གཟའ་ཟླ་བ།',
    'གཟའ་མིག་དམར།',
    'གཟའ་ལྷག་པ།',
    'གཟའ་ཕུར་བུ།',
    'གཟའ་པ་སངས།',
    'གཟའ་སྤེན་པ།',
    'གཟའ་ཉི་མ།',
  ];
}
