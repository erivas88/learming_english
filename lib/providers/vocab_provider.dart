import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/database_helper.dart';
import '../domain/models/vocab_word.dart';
import 'providers.dart';

// ── Vocab State ───────────────────────────────────────────────────────────────

class VocabState {
  final List<VocabWord> allWords;
  final List<VocabWord> dueWords;
  final bool isLoading;

  const VocabState({
    this.allWords = const [],
    this.dueWords = const [],
    this.isLoading = false,
  });

  VocabState copyWith({
    List<VocabWord>? allWords,
    List<VocabWord>? dueWords,
    bool? isLoading,
  }) =>
      VocabState(
        allWords: allWords ?? this.allWords,
        dueWords: dueWords ?? this.dueWords,
        isLoading: isLoading ?? this.isLoading,
      );
}

class VocabNotifier extends StateNotifier<VocabState> {
  final DatabaseHelper _db;
  final Ref _ref;

  VocabNotifier(this._db, this._ref) : super(const VocabState());

  Future<void> loadAll() async {
    state = state.copyWith(isLoading: true);
    final all = await _db.getAllWords();
    final due = await _db.getWordsDue();
    state = VocabState(allWords: all, dueWords: due, isLoading: false);
  }

  Future<void> insertWord(VocabWord word) async {
    // Insert immediately to keep UI fast
    final id = await _db.insertWord(word);
    final saved = word.copyWith(id: id);
    
    state = state.copyWith(
      allWords: [...state.allWords, saved],
      dueWords: [...state.dueWords, saved],
    );

    // Classify in the background
    _classifyAndSaveRole(saved);
  }

  Future<void> _classifyAndSaveRole(VocabWord word) async {
    try {
      final geminiService = _ref.read(geminiServiceProvider);
      final wordRole = await geminiService.classifyWord(word.word);
      
      final updated = word.copyWith(wordRole: wordRole);
      await _db.updateWord(updated);
      
      // Update state if still mounted/relevant
      final newAll = state.allWords.map((w) => w.id == word.id ? updated : w).toList();
      final newDue = state.dueWords.map((w) => w.id == word.id ? updated : w).toList();
      
      state = state.copyWith(allWords: newAll, dueWords: newDue);
    } catch (e) {
      // It's ok to fail background classification
    }
  }

  /// SM-2 rating: 1=Again, 2=Hard, 3=Good, 4=Easy
  Future<void> reviewWord(VocabWord word, int rating) async {
    final updated = _applySmTwo(word, rating);
    await _db.updateWord(updated);

    // Remove from due list (it's been reviewed)
    final newDue = state.dueWords.where((w) => w.id != word.id).toList();
    final newAll =
        state.allWords.map((w) => w.id == word.id ? updated : w).toList();
    state = state.copyWith(dueWords: newDue, allWords: newAll);
  }

  Future<void> updatePronunciationScore(VocabWord word, int accuracy) async {
    if (word.id == null) return;
    
    if (accuracy > word.maxPronunciationScore) {
      await _db.updatePronunciationScore(word.id!, accuracy);
      
      final updated = word.copyWith(maxPronunciationScore: accuracy);
      final newAll = state.allWords.map((w) => w.id == word.id ? updated : w).toList();
      final newDue = state.dueWords.map((w) => w.id == word.id ? updated : w).toList();
      
      state = state.copyWith(allWords: newAll, dueWords: newDue);
    }
  }

  Future<void> deleteWord(VocabWord word) async {
    if (word.id == null) return;
    await _db.deleteWord(word.id!);
    state = state.copyWith(
      allWords: state.allWords.where((w) => w.id != word.id).toList(),
      dueWords: state.dueWords.where((w) => w.id != word.id).toList(),
    );
  }

  VocabWord _applySmTwo(VocabWord word, int rating) {
    int interval = word.interval;
    double ef = word.easeFactor;

    if (rating < 3) {
      // Failed — reset
      interval = 1;
    } else {
      if (interval == 0) {
        interval = 1;
      } else if (interval == 1) {
        interval = 6;
      } else {
        interval = (interval * ef).round();
      }
      ef = (ef + 0.1 - (5 - rating) * (0.08 + (5 - rating) * 0.02))
          .clamp(1.3, 5.0);
    }

    final nextReview =
        DateTime.now().add(Duration(days: interval));

    return word.copyWith(
      interval: interval,
      easeFactor: ef,
      nextReview: nextReview,
    );
  }
}

final vocabProvider =
    StateNotifierProvider<VocabNotifier, VocabState>((ref) {
  return VocabNotifier(DatabaseHelper.instance, ref);
});
