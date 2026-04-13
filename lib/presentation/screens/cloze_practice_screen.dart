import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../domain/models/vocab_word.dart';
import '../../providers/providers.dart';
import '../../providers/vocab_provider.dart';

class ClozePracticeScreen extends ConsumerStatefulWidget {
  const ClozePracticeScreen({super.key});

  @override
  ConsumerState<ClozePracticeScreen> createState() => _ClozePracticeScreenState();
}

class _ClozePracticeScreenState extends ConsumerState<ClozePracticeScreen> {
  late List<VocabWord> _shuffledWords;
  int _currentIndex = 0;
  final TextEditingController _controller = TextEditingController();
  bool _isChecking = false;
  bool _isCorrect = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _initWords());
  }

  void _initWords() {
    final allWords = ref.read(vocabProvider).allWords.toList();
    allWords.shuffle(Random());
    setState(() {
      _shuffledWords = allWords.take(10).toList();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _checkAnswer() {
    final word = _shuffledWords[_currentIndex];
    final input = _controller.text.trim().toLowerCase();
    final targetText = word.word.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), '');
    final cleanInput = input.replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), '');

    setState(() {
      _isChecking = true;
      _isCorrect = input.isNotEmpty && targetText.contains(cleanInput);
    });
  }

  void _nextWord() {
    setState(() {
      _isChecking = false;
      _isCorrect = false;
      _controller.clear();
      _currentIndex++;
    });
    if (_currentIndex >= _shuffledWords.length) {
      _initWords();
      _currentIndex = 0;
    }
  }

  void _playContextAudio(VocabWord word) {
    // Attempt to find the audioPath for word.lessonId
    final lessonListAsync = ref.read(lessonListProvider);
    lessonListAsync.whenData((lessons) {
      try {
        final lesson = lessons.firstWhere((l) => l.id == word.lessonId);
        if (lesson.audioPath != null) {
          ref.read(audioPlayerProvider.notifier).playContext(word.timestampMs, lesson.audioPath!);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No original audio file found for this lesson.')),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lesson source not found.')),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (ref.watch(vocabProvider).isLoading || _shuffledWords == null) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_shuffledWords.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF121212),
        appBar: AppBar(title: const Text('Cloze Practice')),
        body: const Center(child: Text('No words to practice yet.', style: TextStyle(color: Colors.white))),
      );
    }

    final word = _shuffledWords[_currentIndex];
    
    // Replace target word in sentence context with _________
    // A simple case-insensitive replacement
    final pattern = RegExp(word.word, caseSensitive: false);
    final clozeSentence = word.sentenceContext.replaceAll(pattern, '_______');

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text('${_currentIndex + 1} / ${_shuffledWords.length}'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const Spacer(),
            Text(
              'Fill in the blank:',
              style: GoogleFonts.outfit(fontSize: 18, color: Colors.white54),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white12),
              ),
              child: Text(
                clozeSentence,
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 22,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _playContextAudio(word),
              icon: const Icon(Icons.volume_up),
              label: const Text('Play Scenario Audio'),
            ),
            const Spacer(),
            if (!_isChecking)
              TextField(
                controller: _controller,
                style: const TextStyle(color: Colors.white, fontSize: 18),
                decoration: InputDecoration(
                  hintText: 'Type your answer...',
                  filled: true,
                  fillColor: const Color(0xFF1E1E2E),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onSubmitted: (_) => _checkAnswer(),
              ),
            if (_isChecking)
               Column(
                children: [
                   Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _isCorrect ? Icons.check_circle : Icons.cancel,
                        color: _isCorrect ? Colors.green : Colors.red,
                        size: 32,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isCorrect ? 'Correct!' : 'Incorrect!',
                        style: GoogleFonts.outfit(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: _isCorrect ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Answer: \${word.word}',
                    style: const TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                ],
              ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isChecking ? _nextWord : _checkAnswer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFBB86FC),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(
                  _isChecking ? 'Next Word' : 'Check',
                  style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
