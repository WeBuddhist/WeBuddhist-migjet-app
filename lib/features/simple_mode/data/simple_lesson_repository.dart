import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_pecha/core/config/api_config.dart';
import 'package:flutter_pecha/core/network/interceptors/auth_interceptor.dart';
import 'package:flutter_pecha/core/storage/storage_keys.dart';
import 'package:flutter_pecha/core/utils/app_logger.dart';
import 'package:flutter_pecha/core/utils/local_storage_service.dart';
import 'package:flutter_pecha/features/plans/data/models/plan_subtask_audio.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_lesson.dart';

/// The newest lesson, kept on the phone so it opens with no internet.
///
/// [api] sends the app's ID, so the server answers only with plans of spaces
/// shown in this app.
class SimpleLessonRepository {
  SimpleLessonRepository({
    required this.api,
    required this.files,
    required this.storage,
    required this.folder,
  });

  final Dio api;

  /// Fetches recordings. Not [api]: they come from another server, which must
  /// not be sent the app's headers.
  final Dio files;
  final LocalStorageService storage;
  final Future<Directory> Function() folder;

  static final _logger = AppLogger('SimpleLesson');

  Future<SimpleLesson?> saved() async {
    try {
      final json = await storage.get<String>(StorageKeys.simpleLesson);
      if (json == null) return null;
      return SimpleLesson.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Asks the server, and saves the answer. Null when no lesson is published,
  /// so one that was taken back leaves the phone too. Throws with no internet.
  Future<SimpleLesson?> fetch(LessonSource source) async {
    final plans = await _get(ApiConfig.plansPath, {
      'language': source.language,
      'limit': 50,
    });
    // Picked here: the server's own tag filter answers with an error.
    final newestFirst = [
      for (final plan in (plans['plans'] as List).cast<Map<String, dynamic>>())
        if (_hasTag(plan, source.tag)) plan,
    ]..sort((a, b) => _started(b).compareTo(_started(a)));

    SimpleLesson? lesson;
    for (final plan in newestFirst) {
      final day = await _get('${ApiConfig.plansPath}/${plan['id']}/days/1');
      lesson = SimpleLesson.fromPlanDay(plan, day);
      if (lesson != null) break;
    }
    if (lesson == null) {
      await storage.remove(StorageKeys.simpleLesson);
    } else {
      await storage.set(StorageKeys.simpleLesson, jsonEncode(lesson.toJson()));
    }
    await _removeOthers(lesson);
    return lesson;
  }

  static bool _hasTag(Map<String, dynamic> plan, String tag) =>
      (plan['tags'] as List? ?? const []).whereType<Map<String, dynamic>>().any(
        (t) => t['name']?.toString().trim().toLowerCase() == tag,
      );

  static DateTime _started(Map<String, dynamic> plan) =>
      DateTime.tryParse(plan['start_date']?.toString() ?? '')?.toUtc() ??
      DateTime.utc(0);

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await api.get<Map<String, dynamic>>(
      path,
      queryParameters: query,
      options: Options(
        extra: {'no_cache': true, AuthInterceptor.anonymousKey: true},
      ),
    );
    return response.data!;
  }

  /// The recording on this phone, or its web address when it isn't yet.
  Future<Uri> locate(PlanSubtaskAudio part) async {
    final file = await _file(part);
    return await file.exists() ? file.uri : Uri.parse(part.audioUrl);
  }

  /// Saves the recordings one after the other. A failed one is tried again the
  /// next time the lesson opens.
  Future<void> download(SimpleLesson lesson) async {
    for (final part in lesson.parts) {
      final file = await _file(part);
      if (await file.exists()) continue;
      final unfinished = File('${file.path}.part');
      try {
        await files.download(part.audioUrl, unfinished.path);
        await unfinished.rename(file.path);
      } catch (e) {
        _logger.warning('A recording was not saved: ${e.runtimeType}');
      }
    }
  }

  Future<File> _file(PlanSubtaskAudio part) async =>
      File('${(await _lessons()).path}/${_name(part)}');

  /// The ID comes from the server, so nothing in it may leave the folder.
  /// iOS needs the ending to know the kind of sound.
  static String _name(PlanSubtaskAudio part) {
    final ending = RegExp(
      r'\.(mp3|m4a|wav|aac|ogg)$',
    ).firstMatch(Uri.parse(part.audioUrl).path.toLowerCase());
    return '${part.id.replaceAll(RegExp('[^A-Za-z0-9-]'), '_')}'
        '${ending?.group(0) ?? ''}';
  }

  Future<Directory> _lessons() async => Directory(
    '${(await folder()).path}/simple_lesson',
  ).create(recursive: true);

  Future<void> _removeOthers(SimpleLesson? lesson) async {
    final keep = {for (final part in lesson?.parts ?? const []) _name(part)};
    try {
      await for (final file in (await _lessons()).list()) {
        final name = file.uri.pathSegments.last;
        if (!keep.contains(name.replaceFirst(RegExp(r'\.part$'), ''))) {
          await file.delete();
        }
      }
    } catch (e) {
      _logger.warning('Old recordings were not removed: ${e.runtimeType}');
    }
  }
}
