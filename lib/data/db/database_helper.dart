import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../domain/models/vocab_word.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static Database? _db;

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'immersion_engine.db');
    return openDatabase(
      path,
      version: 5,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE vocabulary (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        word TEXT NOT NULL,
        word_role TEXT NOT NULL DEFAULT 'Unknown',
        translation TEXT NOT NULL,
        sentence_context TEXT NOT NULL,
        timestamp_ms INTEGER NOT NULL,
        lesson_id TEXT NOT NULL,
        interval INTEGER NOT NULL DEFAULT 0,
        ease_factor REAL NOT NULL DEFAULT 2.5,
        next_review TEXT NOT NULL,
        click_count INTEGER NOT NULL DEFAULT 0,
        mastery_level INTEGER NOT NULL DEFAULT 1,
        max_pronunciation_score INTEGER NOT NULL DEFAULT 0
      )
    ''');
    
    await db.execute('''
      CREATE TABLE lessons_stats (
        id TEXT PRIMARY KEY,
        lesson_name TEXT NOT NULL,
        last_opened TEXT NOT NULL,
        times_completed INTEGER NOT NULL DEFAULT 0,
        total_listening_seconds INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE daily_logs (
        date TEXT PRIMARY KEY,
        words_learned INTEGER NOT NULL DEFAULT 0,
        listening_minutes INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE word_history_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        word_id INTEGER NOT NULL,
        consultation_date TEXT NOT NULL
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add columns to existing vocabulary table
      await db.execute(
          'ALTER TABLE vocabulary ADD COLUMN click_count INTEGER NOT NULL DEFAULT 0');
      await db.execute(
          'ALTER TABLE vocabulary ADD COLUMN mastery_level INTEGER NOT NULL DEFAULT 1');
      
      // Create new tables
      await db.execute('''
        CREATE TABLE lessons_stats (
          id TEXT PRIMARY KEY,
          lesson_name TEXT NOT NULL,
          last_opened TEXT NOT NULL,
          times_completed INTEGER NOT NULL DEFAULT 0,
          total_listening_seconds INTEGER NOT NULL DEFAULT 0
        )
      ''');

      await db.execute('''
        CREATE TABLE daily_logs (
          date TEXT PRIMARY KEY,
          words_learned INTEGER NOT NULL DEFAULT 0,
          listening_minutes INTEGER NOT NULL DEFAULT 0
        )
      ''');
    }
    
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE word_history_logs (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          word_id INTEGER NOT NULL,
          consultation_date TEXT NOT NULL
        )
      ''');
    }

    if (oldVersion < 4) {
      await db.execute(
          "ALTER TABLE vocabulary ADD COLUMN word_role TEXT NOT NULL DEFAULT 'Unknown'");
    }

    if (oldVersion < 5) {
      await db.execute(
          "ALTER TABLE vocabulary ADD COLUMN max_pronunciation_score INTEGER NOT NULL DEFAULT 0");
    }
  }

  // ── CRUD ──────────────────────────────────────────────────────────

  Future<int> insertWord(VocabWord word) async {
    final db = await database;
    
    // Upsert logic: check if word exists
    final existing = await db.query(
      'vocabulary',
      where: 'LOWER(word) = ?',
      whereArgs: [word.word.toLowerCase()],
    );

    int wordId;
    if (existing.isNotEmpty) {
      wordId = existing.first['id'] as int;
      await db.rawUpdate(
        'UPDATE vocabulary SET click_count = click_count + 1 WHERE id = ?',
        [wordId],
      );
    } else {
      wordId = await db.insert(
        'vocabulary',
        word.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    // Register today's consultation in history
    final today = _todayIso();
    await db.insert('word_history_logs', {
      'word_id': wordId,
      'consultation_date': today,
    });

    return wordId;
  }

  /// Returns all words whose next_review is today or earlier.
  Future<List<VocabWord>> getWordsDue() async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    final maps = await db.query(
      'vocabulary',
      where: 'next_review <= ?',
      whereArgs: [now],
      orderBy: 'next_review ASC',
    );
    return maps.map(VocabWord.fromMap).toList();
  }

  Future<List<VocabWord>> getAllWords() async {
    final db = await database;
    final maps = await db.query('vocabulary', orderBy: 'word ASC');
    return maps.map(VocabWord.fromMap).toList();
  }

  Future<void> updateWord(VocabWord word) async {
    final db = await database;
    await db.update(
      'vocabulary',
      word.toMap(),
      where: 'id = ?',
      whereArgs: [word.id],
    );
  }

  Future<void> updatePronunciationScore(int wordId, int score) async {
    final db = await database;
    await db.rawUpdate(
      'UPDATE vocabulary SET max_pronunciation_score = ? WHERE id = ?',
      [score, wordId],
    );
  }

  Future<void> deleteWord(int id) async {
    final db = await database;
    await db.delete('vocabulary', where: 'id = ?', whereArgs: [id]);
  }

  // ── Tracking & Analytics ──────────────────────────────────────────

  Future<void> incrementWordClick(String word) async {
    final db = await database;
    // Word click logic updates click_count for all matched words
    await db.rawUpdate(
      'UPDATE vocabulary SET click_count = click_count + 1 WHERE LOWER(word) = ?',
      [word.toLowerCase()],
    );
  }

  Future<void> updateListeningTime(String lessonId, String lessonName, int seconds) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    
    // Upsert logic for lesson_stats
    final maps = await db.query('lessons_stats', where: 'id = ?', whereArgs: [lessonId]);
    if (maps.isEmpty) {
      await db.insert('lessons_stats', {
        'id': lessonId,
        'lesson_name': lessonName,
        'last_opened': now,
        'times_completed': 0,
        'total_listening_seconds': seconds
      });
    } else {
      await db.rawUpdate(
        'UPDATE lessons_stats SET last_opened = ?, total_listening_seconds = total_listening_seconds + ? WHERE id = ?',
        [now, seconds, lessonId],
      );
    }

    // Also update daily_logs listening minutes
    final today = _todayIso();
    final logs = await db.query('daily_logs', where: 'date = ?', whereArgs: [today]);
    final incrementMinutes = (seconds / 60).ceil();
    if (logs.isEmpty) {
      await db.insert('daily_logs', {
        'date': today,
        'words_learned': 0,
        'listening_minutes': incrementMinutes
      });
    } else {
      await db.rawUpdate(
        'UPDATE daily_logs SET listening_minutes = listening_minutes + ? WHERE date = ?',
        [incrementMinutes, today],
      );
    }
  }

  Future<void> logDailyWordLearned() async {
    final db = await database;
    final today = _todayIso();
    final logs = await db.query('daily_logs', where: 'date = ?', whereArgs: [today]);
    if (logs.isEmpty) {
      await db.insert('daily_logs', {
        'date': today,
        'words_learned': 1,
        'listening_minutes': 0
      });
    } else {
      await db.rawUpdate(
        'UPDATE daily_logs SET words_learned = words_learned + 1 WHERE date = ?',
        [today],
      );
    }
  }

  /// Returns Top 10 words ordered by highest clicks, lowest mastery level
  Future<List<VocabWord>> getTopWordsToReinforce() async {
    final db = await database;
    final maps = await db.query(
      'vocabulary',
      orderBy: 'click_count DESC, mastery_level ASC',
      limit: 10,
    );
    return maps.map(VocabWord.fromMap).toList();
  }

  /// Get the last 7 days of daily_logs
  Future<List<Map<String, dynamic>>> getWeeklyActivity() async {
    final db = await database;
    final cutoff = DateTime.now().subtract(const Duration(days: 7)).toIso8601String().substring(0, 10);
    return await db.query(
      'daily_logs',
      where: 'date >= ?',
      whereArgs: [cutoff],
      orderBy: 'date ASC',
    );
  }

  Future<int> getTotalListeningSeconds() async {
    final db = await database;
    final result = await db.rawQuery('SELECT SUM(total_listening_seconds) as total FROM lessons_stats');
    final sum = result.first['total'] as int?;
    return sum ?? 0;
  }

  Future<List<VocabWord>> getWordsToReinforce() async {
    final db = await database;
    final maps = await db.query(
      'vocabulary',
      orderBy: 'mastery_level ASC, click_count DESC',
      limit: 5,
    );
    return maps.map(VocabWord.fromMap).toList();
  }

  Future<int> getTotalListeningMinutes() async {
    final db = await database;
    final result = await db.rawQuery('SELECT SUM(listening_minutes) as m FROM daily_logs');
    final sum = result.first['m'] as int?;
    return sum ?? 0;
  }

  Future<Map<String, int>> getMasteryLevelStats() async {
    final db = await database;
    final maps = await db.query('vocabulary');
    int red = 0, yellow = 0, green = 0;
    for (var m in maps) {
      final level = (m['mastery_level'] as int?) ?? 1;
      if (level >= 4) green++;
      else if (level >= 2) yellow++;
      else red++;
    }
    return {'red': red, 'yellow': yellow, 'green': green};
  }

  String _todayIso() => DateTime.now().toIso8601String().substring(0, 10);
}
