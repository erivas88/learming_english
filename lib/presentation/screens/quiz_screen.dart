import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../data/db/database_helper.dart';
import '../../providers/providers.dart';

class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key});

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _quizData = [];
  int _currentIndex = 0;
  int _score = 0;
  bool _answered = false;
  int? _selectedOption;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadQuiz();
  }

  Future<void> _loadQuiz() async {
    try {
      final wordsToTest = await DatabaseHelper.instance.getWordsToReinforce();
      if (wordsToTest.isEmpty) {
        setState(() {
          _error = "No tienes suficientes palabras guardadas para un quiz.";
          _isLoading = false;
        });
        return;
      }

      final wordStrings = wordsToTest.map((w) => w.word).toList();
      final gemini = ref.read(geminiServiceProvider);
      final data = await gemini.generateQuiz(wordStrings);
      
      setState(() {
        _quizData = data;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = "Error al generar el quiz con IA: $e";
        _isLoading = false;
      });
    }
  }

  void _handleAnswer(int index) {
    if (_answered) return;
    setState(() {
      _selectedOption = index;
      _answered = true;
      if (index == _quizData[_currentIndex]['answerIndex']) {
        _score++;
      }
    });
  }

  void _nextQuestion() {
    if (_currentIndex < _quizData.length - 1) {
      setState(() {
        _currentIndex++;
        _answered = false;
        _selectedOption = null;
      });
    } else {
      _showResults();
    }
  }

  void _showResults() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        title: Text("Quiz Completado", style: GoogleFonts.outfit(color: Colors.white)),
        content: Text("Tu puntuación es $_score de ${_quizData.length}", 
          style: const TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).pop();
            },
            child: const Text("Cerrar"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Mini-Test Dinámico', style: GoogleFonts.outfit()),
      ),
      body: _isLoading
          ? _LoadingState()
          : _error != null
              ? _ErrorState(message: _error!)
              : _quizData.isEmpty
                ? _ErrorState(message: "La IA no pudo generar el quiz. Inténtalo de nuevo.")
                : _QuizBody(
                    question: _quizData[_currentIndex],
                    currentIndex: _currentIndex,
                    total: _quizData.length,
                    answered: _answered,
                    selectedOption: _selectedOption,
                    onOptionSelected: _handleAnswer,
                    onNext: _nextQuestion,
                    scheme: scheme,
                  ),
    );
  }
}

class _QuizBody extends StatelessWidget {
  final Map<String, dynamic> question;
  final int currentIndex;
  final int total;
  final bool answered;
  final int? selectedOption;
  final Function(int) onOptionSelected;
  final VoidCallback onNext;
  final ColorScheme scheme;

  const _QuizBody({
    required this.question,
    required this.currentIndex,
    required this.total,
    required this.answered,
    required this.selectedOption,
    required this.onOptionSelected,
    required this.onNext,
    required this.scheme,
  });

  @override
  Widget build(BuildContext context) {
    final options = List<String>.from(question['options']);
    final correctIndex = question['answerIndex'];

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LinearProgressIndicator(
            value: (currentIndex + 1) / total,
            backgroundColor: Colors.white10,
            valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
          ),
          const SizedBox(height: 32),
          Text(
            "Pregunta ${currentIndex + 1} de $total",
            style: const TextStyle(color: Colors.white54, fontSize: 14),
          ),
          const SizedBox(height: 16),
          Text(
            question['sentence'],
            style: GoogleFonts.outfit(
              fontSize: 22,
              fontWeight: FontWeight.w500,
              color: Colors.white,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 40),
          ...List.generate(options.length, (index) {
            Color color = Colors.white12;
            if (answered) {
              if (index == correctIndex) color = Colors.green.withValues(alpha: 0.3);
              else if (index == selectedOption) color = Colors.red.withValues(alpha: 0.3);
            } else if (selectedOption == index) {
              color = scheme.primary.withValues(alpha: 0.3);
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => onOptionSelected(index),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: answered && index == correctIndex 
                          ? Colors.green 
                          : Colors.white24,
                        width: answered && index == correctIndex ? 2 : 1,
                      ),
                    ),
                    child: Text(
                      options[index],
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
              ),
            );
          }),
          const Spacer(),
          if (answered)
            FilledButton(
              onPressed: onNext,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(currentIndex == total - 1 ? "Ver Resultados" : "Siguiente"),
            ),
        ],
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 24),
          Text("Generando Quiz con IA...", 
            style: GoogleFonts.outfit(color: Colors.white70)),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  const _ErrorState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.orange, size: 48),
            const SizedBox(height: 16),
            Text(message, 
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 16)),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text("Volver"),
            )
          ],
        ),
      ),
    );
  }
}
