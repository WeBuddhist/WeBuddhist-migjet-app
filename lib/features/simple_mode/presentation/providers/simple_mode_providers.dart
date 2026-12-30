import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pecha/core/brand/brand.dart';
import 'package:flutter_pecha/core/di/core_providers.dart';
import 'package:flutter_pecha/core/storage/storage_keys.dart';
import 'package:flutter_pecha/core/utils/local_storage_service.dart';
import 'package:flutter_pecha/features/simple_mode/data/simple_home_source.dart';
import 'package:flutter_pecha/features/simple_mode/data/simple_lesson_repository.dart';
import 'package:flutter_pecha/features/simple_mode/domain/home_mode.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_home.dart';
import 'package:flutter_pecha/features/simple_mode/domain/simple_lesson.dart';
import 'package:flutter_pecha/features/simple_mode/presentation/lesson_player.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// The Home this phone opens. Always [HomeMode.normal] where the brand has
/// Simple mode off.
final homeModeProvider = StateNotifierProvider<HomeModeNotifier, HomeMode>(
  (ref) => HomeModeNotifier(
    ref.read(localStorageServiceProvider),
    isEnabled: Brand.featureSimple,
  ),
);

class HomeModeNotifier extends StateNotifier<HomeMode> {
  HomeModeNotifier(this._storage, {required bool isEnabled})
    : super(isEnabled ? HomeMode.loading : HomeMode.normal) {
    if (isEnabled) _load();
  }

  final LocalStorageService _storage;

  Future<void> _load() async {
    String? saved;
    try {
      saved = await _storage.get<String>(StorageKeys.homeMode);
    } catch (_) {
      // Unreadable storage: ask again.
    }
    if (!mounted || state != HomeMode.loading) return;
    state = saved == HomeMode.simple.name ? HomeMode.simple : HomeMode.unset;
  }

  Future<void> chooseSimple() async {
    state = HomeMode.simple;
    await _storage.set(StorageKeys.homeMode, HomeMode.simple.name);
  }

  /// Not saved: until they sign in, the next start asks again, so nobody is
  /// left on the login page after pressing Normal by mistake.
  Future<void> chooseNormal() async {
    state = HomeMode.normal;
    await _storage.remove(StorageKeys.homeMode);
  }

  /// Back to the first page. The saved choice stays until a new one is made.
  void chooseAgain() => state = HomeMode.choosing;
}

final _sourceProvider = Provider<SimpleHomeSource>(
  (ref) => SimpleHomeSource(bundle: rootBundle),
);

final simpleHomeProvider = FutureProvider<SimpleHome>(
  (ref) => ref.watch(_sourceProvider).loadHome(),
);

final simplePrayersProvider = FutureProvider<Map<String, SimplePrayer>>(
  (ref) => ref.watch(_sourceProvider).loadPrayers(),
);

final simpleLessonRepositoryProvider = Provider<SimpleLessonRepository>(
  (ref) => SimpleLessonRepository(
    api: ref.watch(dioProvider),
    files: Dio(),
    storage: ref.watch(localStorageServiceProvider),
    folder: getApplicationSupportDirectory,
  ),
);

/// The newest lesson: first the one on the phone, then the server's answer.
/// Asked again when the Simple Home opens and when the app comes back.
final simpleLessonProvider = StreamProvider.autoDispose<SimpleLesson?>((
  ref,
) async* {
  final home = await ref.watch(simpleHomeProvider.future);
  final source = home.bricks.map((b) => b.lessons).nonNulls.firstOrNull;
  if (source == null) return;
  final repository = ref.watch(simpleLessonRepositoryProvider);
  final saved = await repository.saved();
  if (saved != null) yield saved;
  try {
    yield await repository.fetch(source);
  } catch (_) {
    // No internet: the saved lesson stays.
  }
});

final lessonVoiceProvider = Provider<LessonVoice Function()>(
  (ref) => JustAudioLessonVoice.new,
);

/// Today. Read again at midnight, when the Simple Home opens, and when the app
/// comes back to the front.
final simpleTodayProvider = Provider.autoDispose<DateTime>((ref) {
  final now = DateTime.now();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(midnight.difference(now), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return now;
});

/// Letter size on the prayer page, as a step. Kept for the next prayer.
final simpleTextStepProvider =
    StateNotifierProvider<SimpleTextStepNotifier, int>(
      (ref) => SimpleTextStepNotifier(ref.read(localStorageServiceProvider)),
    );

class SimpleTextStepNotifier extends StateNotifier<int> {
  SimpleTextStepNotifier(this._storage) : super(1) {
    _load();
  }

  static const List<double> sizes = [22, 27, 34, 42];

  final LocalStorageService _storage;
  bool _changed = false;

  Future<void> _load() async {
    try {
      final saved = await _storage.get<int>(StorageKeys.simpleTextStep);
      if (!mounted || _changed || saved == null) return;
      state = saved.clamp(0, sizes.length - 1);
    } catch (_) {
      // Keep the usual size.
    }
  }

  Future<void> change(int by) async {
    _changed = true;
    state = (state + by).clamp(0, sizes.length - 1);
    await _storage.set(StorageKeys.simpleTextStep, state);
  }
}
