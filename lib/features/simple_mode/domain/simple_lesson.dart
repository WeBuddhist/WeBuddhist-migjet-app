import 'package:flutter_pecha/features/plans/data/models/plan_subtask_audio.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';

/// Where a brick finds its lesson: a published plan of [space] with a text and
/// recordings.
class LessonSource {
  const LessonSource({
    required this.space,
    required this.language,
    this.application,
  });

  factory LessonSource.fromJson(Map<String, dynamic> json) => LessonSource(
    space: json['space'] as String,
    language: json['language'] as String,
    application: json['application'] as String?,
  );

  /// The space's ID.
  final String space;
  final String language;

  /// The app to ask as, while the space is not linked to this one. Null: this
  /// app.
  final String? application;
}

/// A class to hear again: its prayer, and the teacher's recordings in order.
class SimpleLesson {
  const SimpleLesson({
    required this.id,
    required this.title,
    required this.text,
    required this.parts,
  });

  factory SimpleLesson.fromJson(Map<String, dynamic> json) => SimpleLesson(
    id: json['id'] as String,
    title: json['title'] as String,
    text: json['text'] as String,
    parts: PlanSubtaskAudio.listFromJson(json['parts']),
  );

  /// The first text with recordings in a plan's day, or null when it has none.
  static SimpleLesson? fromPlanDay(
    Map<String, dynamic> plan,
    Map<String, dynamic> day,
  ) {
    for (final task in _maps(day['tasks'])) {
      for (final subtask in _maps(task['subtasks'])) {
        final text = subtask['content'];
        final parts = [
          for (final audio in PlanSubtaskAudio.listFromJson(subtask['audios']))
            if (audio.audioUrl.isNotEmpty) audio,
        ];
        if (subtask['content_type'] != 'TEXT' ||
            text is! String ||
            text.trim().isEmpty ||
            parts.isEmpty) {
          continue;
        }
        return SimpleLesson(
          id: plan['id'].toString(),
          title: (plan['title'] as String? ?? '').trim(),
          text: text,
          parts: parts,
        );
      }
    }
    return null;
  }

  static Iterable<Map<String, dynamic>> _maps(Object? list) =>
      list is List ? list.whereType<Map<String, dynamic>>() : const [];

  final String id;
  final String title;
  final String text;
  final List<PlanSubtaskAudio> parts;

  /// The text set like a prayer book. An empty line starts a new paragraph;
  /// other line breaks run on.
  SimplePrayer get prayer => SimplePrayer(
    title: title,
    paragraphs: [
      for (final paragraph in text.split(RegExp(r'\n\s*\n')))
        if (paragraph.trim().isNotEmpty)
          PrayerRun.parse(
            paragraph.trim().replaceAll(RegExp(r'\s*\n\s*'), ' '),
          ),
    ],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'text': text,
    'parts': [for (final part in parts) part.toJson()],
  };
}
