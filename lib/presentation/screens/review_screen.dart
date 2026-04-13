import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/models/lesson.dart';
import '../../domain/models/vocab_word.dart';
import '../../providers/providers.dart';
import '../../providers/vocab_provider.dart';
import '../../data/repositories/lesson_repository.dart';
import '../../services/gemini_service.dart';

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  bool _showBack = false;
  List<Lesson> _lessons = [];
  String _selectedLessonId = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      ref.read(vocabProvider.notifier).loadAll();
      final lessons = await LessonRepository().getLessons();
      if (mounted) {
        setState(() => _lessons = lessons);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final vocabState = ref.watch(vocabProvider);
    final filteredDue = _selectedLessonId == 'all'
        ? vocabState.dueWords
        : vocabState.dueWords.where((w) => w.lessonId == _selectedLessonId).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        title: Text(
          'Review',
          style: GoogleFonts.outfit(
              fontSize: 26, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.ios_share_rounded, color: Colors.white70),
              tooltip: 'Export CSV',
              onPressed: vocabState.allWords.isEmpty
                  ? null
                  : () => _exportCSV(context, vocabState.allWords),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFBB86FC).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${filteredDue.length} due',
                  style: const TextStyle(
                      color: Color(0xFFBB86FC), fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ],
      ),
      body: vocabState.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (!vocabState.isLoading && vocabState.dueWords.isNotEmpty)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('Todas', style: TextStyle(color: Colors.white)),
                          selected: _selectedLessonId == 'all',
                          onSelected: (_) => setState(() => _selectedLessonId = 'all'),
                          selectedColor: const Color(0xFFBB86FC).withValues(alpha: 0.3),
                          checkmarkColor: const Color(0xFFBB86FC),
                          side: const BorderSide(color: Colors.white24),
                          backgroundColor: Colors.transparent,
                        ),
                        const SizedBox(width: 8),
                        ..._lessons.map((l) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: FilterChip(
                                label: Text(l.title, style: const TextStyle(color: Colors.white)),
                                selected: _selectedLessonId == l.id,
                                onSelected: (_) => setState(() => _selectedLessonId = l.id),
                                selectedColor: const Color(0xFFBB86FC).withValues(alpha: 0.3),
                                checkmarkColor: const Color(0xFFBB86FC),
                                side: const BorderSide(color: Colors.white24),
                                backgroundColor: Colors.transparent,
                              ),
                            )),
                      ],
                    ),
                  ),
                Expanded(
                  child: filteredDue.isEmpty
                      ? _FinishedState(
                          totalWords: vocabState.allWords.length,
                          onViewAll: () => _showAllWords(context, vocabState.allWords),
                        )
                      : Dismissible(
                          key: ValueKey(filteredDue.first.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: Colors.redAccent,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            child: const Icon(Icons.delete, color: Colors.white),
                          ),
                          onDismissed: (_) async {
                            final deletedWord = filteredDue.first;
                            try {
                              await ref.read(vocabProvider.notifier).deleteWord(deletedWord);
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('⚠️ Error DB: $e'),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                              }
                            }
                          },
                          child: _CardView(
                            word: filteredDue.first,
                            showBack: _showBack,
                            onFlip: () => setState(() => _showBack = !_showBack),
                            onRate: (rating) async {
                              setState(() => _showBack = false);
                              try {
                                await ref
                                    .read(vocabProvider.notifier)
                                    .reviewWord(filteredDue.first, rating);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('⚠️ Error: $e'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              }
                            },
                            onDelete: () async {
                              setState(() => _showBack = false);
                              try {
                                await ref
                                    .read(vocabProvider.notifier)
                                    .deleteWord(filteredDue.first);
                              } catch (e) {
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('⚠️ Error: $e'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              }
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Future<void> _exportCSV(BuildContext context, List<VocabWord> words) async {
    try {
      final buffer = StringBuffer();
      buffer.writeln('Word,Translation,Context');
      for (final w in words) {
        final ctx = w.sentenceContext.replaceAll('"', '""');
        buffer.writeln('"${w.word}","${w.translation}","$ctx"');
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/vocabulary_export.csv');
      await file.writeAsString(buffer.toString());

      final xFile = XFile(file.path, mimeType: 'text/csv');
      if (context.mounted) {
        final box = context.findRenderObject() as RenderBox?;
        // ignore: deprecated_member_use
        await Share.shareXFiles([xFile],
            subject: 'My Vocabulary Export',
            sharePositionOrigin: box!.localToGlobal(Offset.zero) & box.size);
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export CSV: $e')),
        );
      }
    }
  }

  void _showAllWords(BuildContext context, List<VocabWord> words) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('All Vocabulary (${words.length})',
                style: GoogleFonts.outfit(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: words.length,
              itemBuilder: (ctx, i) {
                final w = words[i];
                return ListTile(
                  title: Text(w.word,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                  subtitle: Text(w.translation,
                      style: const TextStyle(color: Colors.white54)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.volume_up_rounded, color: Color(0xFFBB86FC)),
                        onPressed: () => GeminiService().speakWord(w.word),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        onPressed: () {
                          ref.read(vocabProvider.notifier).deleteWord(w);
                          if (words.length == 1) Navigator.pop(context);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ── Card View ─────────────────────────────────────────────────────────────────

class _CardView extends ConsumerWidget {
  final VocabWord word;
  final bool showBack;
  final VoidCallback onFlip;
  final void Function(int rating) onRate;
  final VoidCallback onDelete;

  const _CardView({
    required this.word,
    required this.showBack,
    required this.onFlip,
    required this.onRate,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          // Card
          Expanded(
            child: GestureDetector(
              onTap: onFlip,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 350),
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: animation,
                  child: child,
                ),
                child: showBack
                    ? _BackFace(
                        key: const ValueKey('back'), word: word, onDelete: onDelete)
                    : _FrontFace(key: const ValueKey('front'), word: word),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Listen button
          _ListenButton(word: word, ref: ref),

          const SizedBox(height: 16),
          _GenAIExamplesButton(word: word.word),

          const SizedBox(height: 16),

          // Rating buttons (show only when card is flipped)
          AnimatedOpacity(
            opacity: showBack ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 250),
            child: IgnorePointer(
              ignoring: !showBack,
              child: _RatingButtons(onRate: onRate),
            ),
          ),

          if (!showBack)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Tap card to reveal',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.3),
                      fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

class _FrontFace extends StatelessWidget {
  final VocabWord word;
  const _FrontFace({super.key, required this.word});

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('WORD', style: TextStyle(color: Colors.white38, fontSize: 11,
              letterSpacing: 2)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  word.word,
                  style: GoogleFonts.outfit(
                    fontSize: 36,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                iconSize: 28,
                color: const Color(0xFFBB86FC),
                icon: const Icon(Icons.volume_up_rounded),
                onPressed: () => GeminiService().speakWord(word.word),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BackFace extends StatelessWidget {
  final VocabWord word;
  final VoidCallback onDelete;
  const _BackFace({super.key, required this.word, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      child: Stack(
        children: [
          Align(
            alignment: Alignment.topRight,
            child: IconButton(
              icon: const Icon(Icons.delete_outline,
                  color: Colors.redAccent, size: 20),
              onPressed: onDelete,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
          ),
          Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('TRANSLATION',
              style: TextStyle(color: Colors.white38, fontSize: 11,
                  letterSpacing: 2)),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  word.translation,
                  style: GoogleFonts.outfit(
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF03DAC6),
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                iconSize: 24,
                color: const Color(0xFF03DAC6),
                icon: const Icon(Icons.volume_up_rounded),
                onPressed: () => GeminiService().speakWord(word.translation), // Also speak translation perhaps? Or word? let's speak the Word.
              ),
            ],
          ),
          const SizedBox(height: 24),
          const Divider(color: Colors.white12),
          const SizedBox(height: 12),
          const Text('CONTEXT',
              style: TextStyle(color: Colors.white38, fontSize: 10,
                  letterSpacing: 2)),
          const SizedBox(height: 8),
          Text(
            word.sentenceContext,
            style: const TextStyle(
                color: Colors.white70, fontSize: 14, height: 1.5,
                fontStyle: FontStyle.italic),
            textAlign: TextAlign.center,
          ),
        ],
      ),
        ],
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  final Widget child;
  const _CardShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E1E2E), Color(0xFF2A1F3D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFBB86FC).withValues(alpha: 0.15),
            blurRadius: 24,
            spreadRadius: 2,
          ),
        ],
        border: Border.all(
            color: const Color(0xFFBB86FC).withValues(alpha: 0.2), width: 1),
      ),
      child: child,
    );
  }
}

// ── Listen Button ─────────────────────────────────────────────────────────────

class _ListenButton extends StatelessWidget {
  final VocabWord word;
  final WidgetRef ref;
  const _ListenButton({required this.word, required this.ref});

  @override
  Widget build(BuildContext context) {
    final hasLesson = word.lessonId.isNotEmpty;

    return OutlinedButton.icon(
      icon: const Icon(Icons.hearing_rounded),
      label: const Text('Listen in context'),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFBB86FC),
        side: const BorderSide(color: Color(0xFFBB86FC), width: 1.2),
        padding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: hasLesson
          ? () async {
              final lesson = await _findLesson(word.lessonId);
              if (lesson == null || !lesson.hasAudio) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('No audio found for this lesson.'),
                        backgroundColor: Colors.redAccent),
                  );
                }
                return;
              }
              await ref
                  .read(audioPlayerProvider.notifier)
                  .playContext(word.timestampMs, lesson.audioPath!);
            }
          : null,
    );
  }

  Future<Lesson?> _findLesson(String lessonId) async {
    final lessons = await LessonRepository().getLessons();
    try {
      return lessons.firstWhere((l) => l.id == lessonId);
    } catch (_) {
      return null;
    }
  }
}

// ── Rating Buttons ────────────────────────────────────────────────────────────

class _RatingButtons extends StatelessWidget {
  final void Function(int) onRate;
  const _RatingButtons({required this.onRate});

  @override
  Widget build(BuildContext context) {
    final buttons = [
      const _Btn(label: 'Again', rating: 1, color: Color(0xFFCF6679)),
      const _Btn(label: 'Hard', rating: 2, color: Color(0xFFFFB74D)),
      const _Btn(label: 'Good', rating: 3, color: Color(0xFF81C784)),
      const _Btn(label: 'Easy', rating: 4, color: Color(0xFF64B5F6)),
    ];

    return Row(
      children: buttons
          .map((b) => Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: b.color.withValues(alpha: 0.2),
                      foregroundColor: b.color,
                      side: BorderSide(color: b.color.withValues(alpha: 0.6)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () => onRate(b.rating),
                    child: Text(b.label,
                        style: const TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ),
              ))
          .toList(),
    );
  }
}

class _Btn {
  final String label;
  final int rating;
  final Color color;
  const _Btn({required this.label, required this.rating, required this.color});
}

// ── Finished State ────────────────────────────────────────────────────────────

class _FinishedState extends StatelessWidget {
  final int totalWords;
  final VoidCallback onViewAll;

  const _FinishedState({required this.totalWords, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🎉', style: TextStyle(fontSize: 72)),
            const SizedBox(height: 20),
            Text(
              'All caught up!',
              style: GoogleFonts.outfit(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  color: Colors.white),
            ),
            const SizedBox(height: 12),
            Text(
              totalWords == 0
                  ? 'Start saving words while reading to build your deck.'
                  : 'No words due for review right now.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white54, height: 1.5),
            ),
            if (totalWords > 0) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.list_alt_rounded),
                label: Text('View all $totalWords words'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFBB86FC),
                  side: const BorderSide(color: Color(0xFFBB86FC)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: onViewAll,
              ),
            ]
          ],
        ),
      ),
    );
  }
}

// ── AI Examples Button & Modal ──────────────────────────────────────────────────

class _GenAIExamplesButton extends StatefulWidget {
  final String word;
  const _GenAIExamplesButton({required this.word});

  @override
  State<_GenAIExamplesButton> createState() => _GenAIExamplesButtonState();
}

class _GenAIExamplesButtonState extends State<_GenAIExamplesButton> {
  void _openExamples() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, top: 24, left: 24, right: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Ejemplos IA para '${widget.word}'", style: GoogleFonts.poppins(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              FutureBuilder<List<String>>(
                future: GeminiService().generateSentences(widget.word),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Padding(
                      padding: EdgeInsets.all(32.0),
                      child: CircularProgressIndicator(color: Color(0xFFBB86FC)),
                    );
                  }
                  if (snapshot.hasError) {
                    final errorStr = snapshot.error.toString();
                    final isQuotaError = errorStr.toLowerCase().contains('quota') || 
                                       errorStr.contains('429');
                    
                    return Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          Icon(
                            isQuotaError ? Icons.lock_clock_rounded : Icons.error_outline, 
                            color: isQuotaError ? Colors.amber : Colors.redAccent, 
                            size: 40
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isQuotaError ? "Límite de cuota excedido" : "Error al generar ejemplos", 
                            style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600)
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isQuotaError 
                              ? "Has alcanzado el límite de uso gratuito de la IA. Por favor, espera un momento o revisa tu cuenta."
                              : errorStr, 
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white54, fontSize: 12)
                          ),
                        ],
                      ),
                    );
                  }
                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text("No se encontraron ejemplos.", style: TextStyle(color: Colors.white54)),
                    );
                  }
                  
                  final sentences = snapshot.data!;
                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: sentences.length,
                    itemBuilder: (context, index) {
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.auto_awesome, color: Color(0xFF03DAC6), size: 20),
                        title: Text(sentences[index], style: const TextStyle(color: Colors.white70, height: 1.4)),
                        trailing: IconButton(
                          icon: const Icon(Icons.volume_up, color: Colors.white38),
                          onPressed: () => GeminiService().speakWord(sentences[index]),
                        ),
                      );
                    },
                  );
                },
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      }
    );
  }

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      icon: const Icon(Icons.auto_awesome),
      label: const Text('Generar Oraciones (IA)'),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF03DAC6),
        side: const BorderSide(color: Color(0xFF03DAC6)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: _openExamples,
    );
  }
}
