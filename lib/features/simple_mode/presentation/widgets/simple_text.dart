import 'package:flutter/material.dart';
import 'package:flutter_pecha/core/theme/font_config.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';

/// A brick's name, in the interface language, on one line. It gets smaller
/// rather than cut when the phone's own text is very large.
class SimpleText extends StatelessWidget {
  const SimpleText(
    this.text, {
    super.key,
    required this.size,
    required this.color,
    this.weight = FontWeight.w700,
  });

  final LocalText text;
  final double size;
  final Color color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final language = text.languageFor(
      Localizations.localeOf(context).languageCode,
    );
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        text.of(language),
        maxLines: 1,
        style: simpleTextStyle(language, size, color, weight: weight),
      ),
    );
  }
}

TextStyle simpleTextStyle(
  String language,
  double size,
  Color color, {
  FontWeight weight = FontWeight.w700,
}) => TextStyle(
  fontFamily: AppFontConfig.getFontFamily(language, FontType.system),
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: AppFontConfig.getLineHeight(language, compact: true),
  leadingDistribution: TextLeadingDistribution.even,
);
