class VocabWord {
  final int? id;
  final String word;
  final String wordRole;
  final String translation;
  final String sentenceContext;
  final int timestampMs;
  final String lessonId;
  final int interval;
  final double easeFactor;
  final DateTime nextReview;
  final int clickCount;
  final int masteryLevel;
  final int maxPronunciationScore;

  VocabWord({
    this.id,
    required this.word,
    this.wordRole = 'Unknown',
    required this.translation,
    required this.sentenceContext,
    required this.timestampMs,
    required this.lessonId,
    this.interval = 0,
    this.easeFactor = 2.5,
    DateTime? nextReview,
    this.clickCount = 0,
    this.masteryLevel = 1,
    this.maxPronunciationScore = 0,
  }) : nextReview = nextReview ?? DateTime.now();

  VocabWord copyWith({
    int? id,
    String? word,
    String? wordRole,
    String? translation,
    String? sentenceContext,
    int? timestampMs,
    String? lessonId,
    int? interval,
    double? easeFactor,
    DateTime? nextReview,
    int? clickCount,
    int? masteryLevel,
    int? maxPronunciationScore,
  }) {
    return VocabWord(
      id: id ?? this.id,
      word: word ?? this.word,
      wordRole: wordRole ?? this.wordRole,
      translation: translation ?? this.translation,
      sentenceContext: sentenceContext ?? this.sentenceContext,
      timestampMs: timestampMs ?? this.timestampMs,
      lessonId: lessonId ?? this.lessonId,
      interval: interval ?? this.interval,
      easeFactor: easeFactor ?? this.easeFactor,
      nextReview: nextReview ?? this.nextReview,
      clickCount: clickCount ?? this.clickCount,
      masteryLevel: masteryLevel ?? this.masteryLevel,
      maxPronunciationScore: maxPronunciationScore ?? this.maxPronunciationScore,
    );
  }

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'word': word,
        'word_role': wordRole,
        'translation': translation,
        'sentence_context': sentenceContext,
        'timestamp_ms': timestampMs,
        'lesson_id': lessonId,
        'interval': interval,
        'ease_factor': easeFactor,
        'next_review': nextReview.toIso8601String(),
        'click_count': clickCount,
        'mastery_level': masteryLevel,
        'max_pronunciation_score': maxPronunciationScore,
      };

  factory VocabWord.fromMap(Map<String, dynamic> map) => VocabWord(
        id: map['id'] as int?,
        word: map['word'] as String,
        wordRole: map['word_role'] as String? ?? 'Unknown',
        translation: map['translation'] as String,
        sentenceContext: map['sentence_context'] as String,
        timestampMs: map['timestamp_ms'] as int,
        lessonId: map['lesson_id'] as String,
        interval: map['interval'] as int,
        easeFactor: (map['ease_factor'] as num).toDouble(),
        nextReview: DateTime.parse(map['next_review'] as String),
        clickCount: (map['click_count'] as int?) ?? 0,
        masteryLevel: (map['mastery_level'] as int?) ?? 1,
        maxPronunciationScore: (map['max_pronunciation_score'] as int?) ?? 0,
      );
}
