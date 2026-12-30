import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/l10n/generated/app_localizations.dart';
import 'package:flutter_pecha/core/theme/font_config.dart';
import 'package:flutter_pecha/features/simple_mode/data/simple_home_source.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/widgets/simple_text.dart';

/// One large button: a picture, a name and, for a prayer day, its next date.
/// One that is coming soon is pale with a line around it, and isn't a button.
class SimpleBrickTile extends StatelessWidget {
  const SimpleBrickTile({
    super.key,
    required this.brick,
    required this.isWide,
    required this.pageInk,
    this.nextDate,
    this.lessonTitle,
    this.onPressed,
  });

  final SimpleBrick brick;

  /// Across the whole page: the picture is beside the name, not above it.
  final bool isWide;
  final Color pageInk;
  final DateTime? nextDate;

  /// The lesson it opens. Null: there is none yet.
  final String? lessonTitle;
  final VoidCallback? onPressed;

  static const _radius = BorderRadius.all(Radius.circular(24));

  @override
  Widget build(BuildContext context) {
    final lesson = lessonTitle;
    final soon = brick.isComingSoon && lesson == null;
    final ink = soon ? pageInk : brick.ink;
    final date = nextDate;

    final picture = Flexible(
      child: Opacity(
        opacity: soon ? 0.55 : 1,
        child: Image.asset(
          SimpleHomeSource.assetPath(brick.picture),
          height: isWide ? 108 : 84,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    );
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SimpleText(brick.name, size: isWide ? 28 : 23, color: ink),
        if (soon)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              AppLocalizations.of(context)!.comingSoonHeadline,
              maxLines: 1,
              style: simpleTextStyle(
                Localizations.localeOf(context).languageCode,
                18,
                ink,
                weight: FontWeight.w500,
              ),
            ),
          ),
        if (lesson != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              lesson,
              maxLines: 1,
              style: simpleTextStyle('bo', 19, ink, weight: FontWeight.w500),
            ),
          ),
        if (date != null)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${date.day}/${date.month}',
              style: TextStyle(
                fontFamily: AppFontConfig.getFontFamily('en', FontType.system),
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
      ],
    );

    final content = Center(
      child: Padding(
        padding: const EdgeInsets.all(10),
        child:
            isWide
                ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    picture,
                    const SizedBox(width: 16),
                    Flexible(flex: 2, child: words),
                  ],
                )
                : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [picture, const SizedBox(height: 4), words],
                ),
      ),
    );

    return Semantics(
      container: true,
      button: !soon,
      enabled: !soon,
      child: Material(
        color:
            soon ? brick.background.withValues(alpha: 0.14) : brick.background,
        shape: RoundedRectangleBorder(
          borderRadius: _radius,
          side:
              soon
                  ? BorderSide(color: pageInk.withValues(alpha: 0.35), width: 2)
                  : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: soon ? content : InkWell(onTap: onPressed, child: content),
      ),
    );
  }
}
