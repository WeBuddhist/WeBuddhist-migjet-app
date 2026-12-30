import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/constants/app_config.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/core/theme/font_config.dart';
import 'package:flutter_pecha/core/utils/tibetan_numerals.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/lesson_player.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/providers/simple_mode_providers.dart';

/// Under a prayer: smaller letters, play, larger letters. Under a lesson: its
/// parts, then the same buttons and one that goes back 30 seconds.
class SimpleControls extends StatelessWidget {
  const SimpleControls({
    super.key,
    required this.brick,
    required this.isPlaying,
    required this.step,
    required this.ink,
    required this.onPlay,
    required this.onResize,
    this.lesson,
  });

  final SimpleBrick brick;
  final bool isPlaying;
  final int step;
  final Color ink;
  final VoidCallback onPlay;
  final ValueChanged<int> onResize;
  final LessonPlayer? lesson;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lesson = this.lesson;
    final side = lesson == null ? 72.0 : 60.0;

    Widget letter(String label, double size, int by, {required bool atEnd}) =>
        SimpleRoundButton(
          label: label,
          size: side,
          color: ink.withValues(alpha: 0.08),
          onPressed: atEnd ? null : () => onResize(by),
          child: Text(
            'ཀ',
            textScaler: TextScaler.noScaling,
            style: TextStyle(
              fontFamily: AppConfig.tibetanSystemFont,
              fontSize: size,
              fontWeight: FontWeight.w700,
              height: AppFontConfig.tibetanCompactLineHeight,
              leadingDistribution: AppFontConfig.tibetanLeadingDistribution,
              color: ink.withValues(alpha: atEnd ? 0.3 : 1),
            ),
          ),
        );

    final smaller = letter(l10n.reader_text_smaller, 21, -1, atEnd: step == 0);
    final larger = letter(
      l10n.reader_text_larger,
      lesson == null ? 42 : 36,
      1,
      atEnd: step == SimpleTextStepNotifier.sizes.length - 1,
    );
    final play = SimpleRoundButton(
      label: isPlaying ? l10n.player_pause : l10n.player_play,
      size: 88,
      color: brick.background,
      onPressed: onPlay,
      child: Icon(
        isPlaying ? Icons.pause : Icons.play_arrow,
        size: 56,
        color: brick.ink,
      ),
    );

    return ColoredBox(
      color: brick.background.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (lesson != null) ...[
              if (lesson.failed)
                Semantics(
                  liveRegion: true,
                  label: l10n.error_offline_title,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Icon(Icons.wifi_off, size: 36, color: ink),
                  ),
                ),
              Row(
                children: [
                  for (var i = 0; i < lesson.lesson.parts.length; i++)
                    Expanded(
                      child: _PartButton(
                        player: lesson,
                        index: i,
                        color: brick.background,
                        ink: ink,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children:
                  lesson == null
                      ? [smaller, play, larger]
                      : [
                        smaller,
                        larger,
                        play,
                        SimpleRoundButton(
                          label: l10n.simple_lesson_back_30,
                          size: 72,
                          color: ink.withValues(alpha: 0.08),
                          onPressed: lesson.back,
                          child: Icon(Icons.replay_30, size: 46, color: ink),
                        ),
                      ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One recording: its number, how much was heard, and a tick at the end.
class _PartButton extends StatelessWidget {
  const _PartButton({
    required this.player,
    required this.index,
    required this.color,
    required this.ink,
  });

  final LessonPlayer player;
  final int index;
  final Color color;
  final Color ink;

  static const _radius = BorderRadius.all(Radius.circular(14));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isHere = player.part == index;
    final isHeard = player.isHeard(index);
    final isTibetan = AppFontConfig.isTibetanLanguage(
      Localizations.localeOf(context).languageCode,
    );
    final number = isTibetan ? toTibetanDigits(index + 1) : '${index + 1}';
    final left = player.left(index);
    final time =
        '${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Semantics(
        container: true,
        button: true,
        selected: isHere,
        checked: isHeard ? true : null,
        label: l10n.simple_lesson_part(number),
        excludeSemantics: true,
        onTap: () => player.open(index),
        child: Material(
          color: ink.withValues(alpha: 0.06),
          shape: RoundedRectangleBorder(
            borderRadius: _radius,
            side: isHere ? BorderSide(color: ink, width: 3) : BorderSide.none,
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => player.open(index),
            child: SizedBox(
              height: 56,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FractionallySizedBox(
                    alignment: AlignmentDirectional.centerStart,
                    widthFactor: player.share(index),
                    child: ColoredBox(color: color.withValues(alpha: 0.45)),
                  ),
                  Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child:
                          isHeard
                              ? const Icon(
                                Icons.check_circle,
                                size: 36,
                                color: Color(0xFF167C3A),
                              )
                              : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    number,
                                    style: TextStyle(
                                      fontFamily:
                                          isTibetan
                                              ? AppConfig.tibetanSystemFont
                                              : null,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      color: ink,
                                    ),
                                  ),
                                  if (isHere && left > Duration.zero) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      time,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                        color: ink,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round button with a spoken name.
class SimpleRoundButton extends StatelessWidget {
  const SimpleRoundButton({
    super.key,
    required this.label,
    required this.size,
    required this.color,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final double size;
  final Color color;
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onPressed != null,
    label: label,
    excludeSemantics: true,
    onTap: onPressed,
    child: Material(
      color: color,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: SizedBox.square(dimension: size, child: Center(child: child)),
      ),
    ),
  );
}
