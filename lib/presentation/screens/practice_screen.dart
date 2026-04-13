import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/db/database_helper.dart';
import '../../domain/models/vocab_word.dart';
import '../../services/gemini_service.dart';
import 'cloze_practice_screen.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  final GeminiService _geminiService = GeminiService();
  
  List<VocabWord> _words = [];
  int _currentIndex = 0;
  bool _isLoadingWords = true;
  
  bool _isLoadingSentences = false;
  List<String> _currentSentences = [];

  @override
  void initState() {
    super.initState();
    _loadWords();
  }

  Future<void> _loadWords() async {
    final words = await DatabaseHelper.instance.getAllWords();
    words.sort((a, b) => a.masteryLevel.compareTo(b.masteryLevel));
    
    if (mounted) {
      setState(() {
        _words = words;
        _isLoadingWords = false;
      });
      if (_words.isNotEmpty) {
        _loadSentencesForCurrentWord();
      }
    }
  }

  Future<void> _loadSentencesForCurrentWord() async {
    setState(() => _isLoadingSentences = true);
    final word = _words[_currentIndex];
    
    try {
      final sentences = await _geminiService.generateSentences(word.word);
      if (mounted && _currentIndex < _words.length && _words[_currentIndex].id == word.id) {
        setState(() {
          _currentSentences = sentences;
          _isLoadingSentences = false;
        });
      }
    } catch (e) {
      if (mounted && _currentIndex < _words.length && _words[_currentIndex].id == word.id) {
        final errorStr = e.toString();
        final isQuotaError = errorStr.toLowerCase().contains('quota') || 
                           errorStr.contains('429');
        setState(() {
          _currentSentences = [
            isQuotaError 
              ? "⚠️ Límite de cuota excedido: La IA está descansando por ahora." 
              : "Error al cargar ejemplos: $errorStr"
          ];
          _isLoadingSentences = false;
        });
      }
    }
  }

  void _nextWord() {
    if (_currentIndex < _words.length - 1) {
      setState(() {
        _currentIndex++;
      });
      _loadSentencesForCurrentWord();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('¡Has repasado todas tus palabras!'))
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingWords) {
      return const Scaffold(
        backgroundColor: Color(0xFF121212),
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_words.isEmpty) {
      return Scaffold(
        backgroundColor: const Color(0xFF121212),
        appBar: AppBar(title: const Text('Práctica Activa'), backgroundColor: const Color(0xFF121212)),
        body: const Center(child: Text('No tienes palabras guardadas todavía.', style: TextStyle(color: Colors.white))),
      );
    }

    final word = _words[_currentIndex];

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Text('Práctica Continua', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white)),
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_note, color: Colors.white),
            tooltip: 'Modo Cloze',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ClozePracticeScreen()),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Center(
              child: Text('${_currentIndex + 1} / ${_words.length}', 
                  style: const TextStyle(color: Color(0xFFBB86FC), fontWeight: FontWeight.bold)),
            ),
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Flashcard Principal
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E1E2E), Color(0xFF2A1F3D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFBB86FC).withValues(alpha: 0.2)),
                boxShadow: [
                  BoxShadow(color: const Color(0xFFBB86FC).withValues(alpha: 0.15), blurRadius: 24)
                ],
              ),
              child: Column(
                children: [
                   const Text('WORD', style: TextStyle(color: Colors.white38, fontSize: 11, letterSpacing: 2)),
                   const SizedBox(height: 16),
                  Text(word.word, 
                    style: GoogleFonts.outfit(fontSize: 48, fontWeight: FontWeight.bold, color: Colors.white), 
                    textAlign: TextAlign.center
                  ),
                  const SizedBox(height: 16),
                  Text(word.translation,
                    style: GoogleFonts.outfit(fontSize: 24, color: const Color(0xFF03DAC6)),
                    textAlign: TextAlign.center
                  ),
                  const SizedBox(height: 24),
                  IconButton(
                    iconSize: 42,
                    color: const Color(0xFFBB86FC),
                    icon: const Icon(Icons.volume_up_rounded),
                    onPressed: () => _geminiService.speakWord(word.word),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Oraciones Generadas
            Text('Ejemplos IA Contextuales:', 
                 style: GoogleFonts.poppins(fontSize: 18, color: Colors.white, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            
            Expanded(
              child: _isLoadingSentences 
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    itemCount: _currentSentences.length,
                    itemBuilder: (context, index) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.auto_awesome, color: Color(0xFFBB86FC), size: 20),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(_currentSentences[index], 
                                style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.5)
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.volume_up, color: Colors.white54, size: 20),
                              onPressed: () => _geminiService.speakWord(_currentSentences[index]),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            )
                          ],
                        ),
                      );
                    },
                  ),
            ),
            
            const SizedBox(height: 16),
            
            ElevatedButton(
              onPressed: _currentIndex < _words.length - 1 ? _nextWord : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFBB86FC),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              child: Text(_currentIndex < _words.length - 1 ? 'Siguiente Palabra' : '¡Has Terminado!', 
                  style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}
