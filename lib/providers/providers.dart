import 'dart:async';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../domain/models/lesson.dart';
import '../domain/models/subtitle_line.dart';
import '../data/parsers/srt_parser.dart';
import '../data/repositories/lesson_repository.dart';
import '../services/gemini_service.dart';
import '../data/db/database_helper.dart';
import 'package:flutter/services.dart';

final geminiServiceProvider = Provider<GeminiService>((ref) {
  return GeminiService();
});

// ── Lesson List Provider ──────────────────────────────────────────────────────

final lessonListProvider = FutureProvider<List<Lesson>>((ref) async {
  return LessonRepository().getLessons();
});

// ── Active Lesson State ───────────────────────────────────────────────────────

class LessonState {
  final Lesson? lesson;
  final List<SubtitleLine> subtitles;
  final int activeIndex;

  const LessonState({
    this.lesson,
    this.subtitles = const [],
    this.activeIndex = 0,
  });

  LessonState copyWith({
    Lesson? lesson,
    List<SubtitleLine>? subtitles,
    int? activeIndex,
  }) =>
      LessonState(
        lesson: lesson ?? this.lesson,
        subtitles: subtitles ?? this.subtitles,
        activeIndex: activeIndex ?? this.activeIndex,
      );
}

class LessonNotifier extends StateNotifier<LessonState> {
  LessonNotifier() : super(const LessonState());

  Future<void> loadLesson(Lesson lesson) async {
    String srtContent;
    if (lesson.isLocal) {
      srtContent = await File(lesson.subtitlePath).readAsString();
    } else {
      srtContent = await rootBundle.loadString(lesson.subtitlePath);
    }
    final subtitles = SrtParser().parse(srtContent);
    state = LessonState(lesson: lesson, subtitles: subtitles, activeIndex: 0);
  }

  /// Called every frame from the positionStream listener.
  void updateActiveIndex(Duration position) {
    final subs = state.subtitles;
    if (subs.isEmpty) return;

    // Binary-search for the current subtitle
    int lo = 0, hi = subs.length - 1, found = -1;
    while (lo <= hi) {
      final mid = (lo + hi) ~/ 2;
      if (subs[mid].endTime < position) {
        lo = mid + 1;
      } else if (subs[mid].startTime > position) {
        hi = mid - 1;
      } else {
        found = mid;
        break;
      }
    }

    final newIndex = found >= 0 ? found : state.activeIndex;
    if (newIndex != state.activeIndex) {
      state = state.copyWith(activeIndex: newIndex);
    }
  }
}

final lessonProvider =
    StateNotifierProvider<LessonNotifier, LessonState>((ref) {
  return LessonNotifier();
});

// ── Audio Player Provider ─────────────────────────────────────────────────────

class AudioPlayerNotifier extends StateNotifier<AudioPlayer> {
  StreamSubscription<Duration>? _positionSub;
  DateTime? _playStartTime;
  final Ref _ref;

  // New states for Speed and Shadowing (Loop)
  double _currentSpeed = 1.0;
  int? _loopingIndex; // Index of the subtitle line being looped

  AudioPlayerNotifier(this._ref) : super(AudioPlayer());

  int? get loopingIndex => _loopingIndex;
  double get currentSpeed => _currentSpeed;

  Future<void> loadAudio(Lesson lesson) async {
    _flushPlayTime();
    await state.stop();
    if (lesson.isLocal && lesson.audioPath != null) {
      await state.setFilePath(lesson.audioPath!);
    } else if (lesson.audioPath != null) {
      await state.setAsset(lesson.audioPath!);
    }
    // Ensure current speed is applied to the new asset
    await state.setSpeed(_currentSpeed);
    // Reset loop when loading new asset
    _loopingIndex = null;
    _listenToPosition();
  }

  void _listenToPosition() {
    _positionSub?.cancel();
    _positionSub = state.positionStream.listen((pos) {
      _ref.read(lessonProvider.notifier).updateActiveIndex(pos);

      // Shadowing Logic (A-B Loop)
      if (_loopingIndex != null) {
        final subtitles = _ref.read(lessonProvider).subtitles;
        if (_loopingIndex! < subtitles.length) {
          final line = subtitles[_loopingIndex!];
          if (pos >= line.endTime) {
            state.seek(line.startTime);
          }
        }
      }
    });
  }

  /// Sets the playback speed (0.8x, 1.0x, 1.2x)
  Future<void> setSpeed(double speed) async {
    _currentSpeed = speed;
    await state.setSpeed(speed);
    // StateNotifier doesn't automatically notify on internal variable changes if the state (AudioPlayer) is the same object.
    // However, the AudioPlayer itself usually has a speed stream, but we might want to trigger a rebuild.
    // For now, setting it in the player is enough if the UI watches the player.
    // To be safe and reactive with our _currentSpeed, we can notify listeners:
    state = state; 
  }

  /// Toggles looping for a specific subtitle index
  void toggleLoop(int index) {
    if (_loopingIndex == index) {
      _loopingIndex = null;
    } else {
      _loopingIndex = index;
      final line = _ref.read(lessonProvider).subtitles[index];
      state.seek(line.startTime);
      if (!state.playing) state.play();
    }
    state = state; // Trigger UI update for the loop icon
  }

  Future<void> seekTo(Duration position) => state.seek(position);

  Future<void> playPause() async {
    if (state.playing) {
      await state.pause();
      _flushPlayTime();
    } else {
      _playStartTime = DateTime.now();
      await state.play();
    }
  }

  void _flushPlayTime() {
    if (_playStartTime != null) {
      final diff = DateTime.now().difference(_playStartTime!).inSeconds;
      final lessonId = _ref.read(lessonProvider).lesson?.id;
      final lessonTitle = _ref.read(lessonProvider).lesson?.title;
      if (diff > 0 && lessonId != null) {
        DatabaseHelper.instance.updateListeningTime(lessonId, lessonTitle ?? 'Unknown', diff);
      }
      _playStartTime = null;
    }
  }

  /// Plays a 5-second window: [timestampMs - 2s, timestampMs + 3s]
  Future<void> playContext(int timestampMs, String assetPath) async {
    final currentSource = state.audioSource;
    // Re-load only if needed
    if (currentSource == null) {
      if (assetPath.startsWith('/')) { // simple check for absolute path
         await state.setFilePath(assetPath);
      } else {
         await state.setAsset(assetPath);
      }
    }
    final start = Duration(milliseconds: (timestampMs - 2000).clamp(0, 999999999));
    final end = Duration(milliseconds: timestampMs + 3000);
    await state.seek(start);
    await state.play();

    // Auto-stop when we reach end
    StreamSubscription<Duration>? sub;
    sub = state.positionStream.listen((pos) async {
      if (pos >= end) {
        await state.pause();
        sub?.cancel();
      }
    });
  }

  @override
  void dispose() {
    _flushPlayTime();
    _positionSub?.cancel();
    state.dispose();
    super.dispose();
  }
}

final audioPlayerProvider =
    StateNotifierProvider<AudioPlayerNotifier, AudioPlayer>((ref) {
  return AudioPlayerNotifier(ref);
});
