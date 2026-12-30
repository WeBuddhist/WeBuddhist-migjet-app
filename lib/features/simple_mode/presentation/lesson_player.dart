import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_pecha/core/storage/storage_keys.dart';
import 'package:flutter_pecha/core/utils/local_storage_service.dart';
import 'package:flutter_pecha/features/plans/data/models/plan_subtask_audio.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_lesson.dart';
import 'package:just_audio/just_audio.dart';

/// Plays one recording at a time. Behind a class so tests need no sound.
abstract class LessonVoice {
  Stream<Duration> get position;

  /// Whether it is heard now. A phone call also stops it.
  Stream<bool> get playing;
  Stream<void> get ended;

  /// Its length, when the file says so.
  Future<Duration?> load(Uri recording, Duration at);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration to);
  Future<void> dispose();
}

class JustAudioLessonVoice implements LessonVoice {
  final AudioPlayer _player = AudioPlayer();

  @override
  Stream<Duration> get position => _player.positionStream;

  @override
  Stream<bool> get playing => _player.playingStream;

  @override
  Stream<void> get ended => _player.processingStateStream.where(
    (state) => state == ProcessingState.completed,
  );

  @override
  Future<Duration?> load(Uri recording, Duration at) =>
      _player.setAudioSource(AudioSource.uri(recording), initialPosition: at);

  /// just_audio's own future lasts until the recording stops.
  @override
  Future<void> play() async => unawaited(_player.play());

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration to) => _player.seek(to);

  @override
  Future<void> dispose() => _player.dispose();
}

/// A lesson's recordings: each part remembers where it was left, and runs on
/// into the next.
class LessonPlayer extends ChangeNotifier {
  LessonPlayer({
    required this.lesson,
    required this.voice,
    required this.storage,
    required this.locate,
  }) : _heard = List.filled(lesson.parts.length, Duration.zero),
       _lengths = [
         for (final part in lesson.parts)
           Duration(milliseconds: part.durationMs ?? 0),
       ] {
    _listening = [
      voice.position.listen(_onPosition),
      voice.playing.listen(_onPlaying),
      voice.ended.listen((_) => _onEnded()),
    ];
    _restored = _restore();
  }

  final SimpleLesson lesson;
  final LessonVoice voice;
  final LocalStorageService storage;
  final Future<Uri> Function(PlanSubtaskAudio part) locate;

  static const jump = Duration(seconds: 30);

  final List<Duration> _heard;
  final List<Duration> _lengths;
  late final List<StreamSubscription<void>> _listening;
  late final Future<void> _restored;

  int _part = 0;
  int? _loaded;
  bool _isPlaying = false;
  bool _failed = false;
  bool _isDisposed = false;

  /// Counts loads, so a slow one can't start after another part was chosen.
  int _load = 0;
  Duration _saved = Duration.zero;

  int get part => _part;
  bool get isPlaying => _isPlaying;

  /// The last press couldn't play: no internet, and not on the phone yet.
  bool get failed => _failed;

  bool isHeard(int i) =>
      _lengths[i] > Duration.zero && _heard[i] >= _lengths[i];

  /// How much of part [i] was heard, 0 to 1.
  double share(int i) =>
      _lengths[i] == Duration.zero
          ? 0
          : (_heard[i].inMilliseconds / _lengths[i].inMilliseconds).clamp(0, 1);

  Duration left(int i) =>
      _lengths[i] > _heard[i] ? _lengths[i] - _heard[i] : Duration.zero;

  Future<void> toggle() async {
    await _restored;
    if (_isPlaying) {
      _isPlaying = false;
      _load++;
      notifyListeners();
      await voice.pause();
      await _save();
      return;
    }
    await _play();
  }

  /// Opens part [i] where it was left; one heard to the end starts again.
  Future<void> open(int i) async {
    await _restored;
    if (_isPlaying && i == _part) return;
    final goOn = _isPlaying;
    if (goOn) await voice.pause();
    _part = i;
    if (goOn) {
      await _play();
    } else {
      if (isHeard(i)) _heard[i] = Duration.zero;
      _loaded = null;
      _failed = false;
      _tell();
      await _save();
    }
  }

  Future<void> back() async {
    await _restored;
    final to = _heard[_part] - jump;
    _heard[_part] = to.isNegative ? Duration.zero : to;
    _tell();
    if (_loaded == _part) await voice.seek(_heard[_part]);
    await _save();
  }

  Future<void> _play() async {
    final load = ++_load;
    final i = _part;
    if (isHeard(i)) {
      _heard[i] = Duration.zero;
      _loaded = null;
    }
    _isPlaying = true;
    _failed = false;
    _tell();
    try {
      if (_loaded != i) {
        _loaded = null;
        final length = await voice.load(
          await locate(lesson.parts[i]),
          _heard[i],
        );
        if (load != _load || _isDisposed) return;
        if (length != null) _lengths[i] = length;
        _loaded = i;
      }
      await voice.play();
    } catch (_) {
      if (load != _load || _isDisposed) return;
      _isPlaying = false;
      _failed = true;
      _tell();
    }
  }

  void _onPosition(Duration position) {
    if (_loaded != _part || !_isPlaying) return;
    _heard[_part] = position;
    _tell();
    if ((position - _saved).abs() >= const Duration(seconds: 5)) _save();
  }

  void _onPlaying(bool isPlaying) {
    // While a part loads, the voice is still but the elder has pressed play.
    if (_loaded != _part || isPlaying == _isPlaying) return;
    _isPlaying = isPlaying;
    _tell();
    if (!isPlaying) _save();
  }

  Future<void> _onEnded() async {
    if (_loaded != _part) return;
    if (_lengths[_part] == Duration.zero) _lengths[_part] = _heard[_part];
    _heard[_part] = _lengths[_part];
    _loaded = null;
    if (_part < _lengths.length - 1) {
      _part++;
      await _save();
      await _play();
      return;
    }
    _isPlaying = false;
    _load++;
    _tell();
    await voice.pause();
    await _save();
  }

  void _tell() {
    if (!_isDisposed) notifyListeners();
  }

  Future<void> _restore() async {
    try {
      final json = await storage.get<String>(StorageKeys.simpleLessonPlace);
      if (json == null || _isDisposed) return;
      final place = jsonDecode(json) as Map<String, dynamic>;
      if (place['lesson'] != lesson.id) return;
      final heard = place['heard'] as Map<String, dynamic>;
      for (final (i, part) in lesson.parts.indexed) {
        _heard[i] = Duration(milliseconds: heard[part.id] as int? ?? 0);
        if (part.id == place['part']) _part = i;
      }
      _tell();
    } catch (_) {
      // Unreadable: start from the beginning.
    }
  }

  Future<void> _save() async {
    _saved = _heard[_part];
    await storage.set(
      StorageKeys.simpleLessonPlace,
      jsonEncode({
        'lesson': lesson.id,
        'part': lesson.parts[_part].id,
        'heard': {
          for (final (i, part) in lesson.parts.indexed)
            part.id: _heard[i].inMilliseconds,
        },
      }),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    for (final listening in _listening) {
      unawaited(listening.cancel());
    }
    if (_heard.any((h) => h > Duration.zero)) unawaited(_save());
    unawaited(voice.dispose());
    super.dispose();
  }
}
