import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/vocab_word.dart';
import '../../providers/vocab_provider.dart';

class ShadowingSTTWidget extends ConsumerStatefulWidget {
  final VocabWord word;

  const ShadowingSTTWidget({super.key, required this.word});

  @override
  ConsumerState<ShadowingSTTWidget> createState() => _ShadowingSTTWidgetState();
}

class _ShadowingSTTWidgetState extends ConsumerState<ShadowingSTTWidget> {
  late stt.SpeechToText _speech;
  bool _isListening = false;
  String _recognizedText = "";
  double _confidence = 1.0;
  int? _lastCalculatedScore;

  @override
  void initState() {
    super.initState();
    _speech = stt.SpeechToText();
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onStatus: (val) {
          if (val == 'done' || val == 'notListening') {
            _stopAndCalculateScore();
          }
        },
        onError: (val) {
          setState(() => _isListening = false);
          debugPrint('STT Error: \$val');
        },
      );
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (val) => setState(() {
            _recognizedText = val.recognizedWords;
            if (val.hasConfidenceRating && val.confidence > 0) {
              _confidence = val.confidence;
            }
          }),
        );
      } else {
        setState(() => _isListening = false);
        if (mounted) {
           ScaffoldMessenger.of(context).showSnackBar(
             const SnackBar(content: Text('Speech recognition not available.')),
           );
        }
      }
    } else {
      _stopAndCalculateScore();
    }
  }

  void _stopAndCalculateScore() {
    if (!_isListening) return; // Prevent multiple calls
    setState(() => _isListening = false);
    _speech.stop();
    
    if (_recognizedText.isNotEmpty) {
      final target = widget.word.sentenceContext;
      final targetWords = target.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), '').split(' ').where((w) => w.isNotEmpty).toList();
      final recWords = _recognizedText.toLowerCase().split(' ').toSet();
      
      int correct = 0;
      for (final tw in targetWords) {
        if (recWords.contains(tw)) correct++;
      }
      
      if (targetWords.isNotEmpty) {
        final accuracy = ((correct / targetWords.length) * 100).round();
        setState(() => _lastCalculatedScore = accuracy);
        
        // Dispatch to Provider
        ref.read(vocabProvider.notifier).updatePronunciationScore(widget.word, accuracy);
      }
    }
  }

  List<TextSpan> _buildDiffSpans(String target, String recognized) {
    if (recognized.isEmpty) {
      return [TextSpan(text: target, style: const TextStyle(color: Colors.white54))];
    }

    final targetWords = target.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9 ]'), '').split(' ').where((w) => w.isNotEmpty).toList();
    final originalTargetWords = target.split(' ');
    final recWords = recognized.toLowerCase().split(' ').toSet();

    List<TextSpan> spans = [];

    for (int i = 0; i < targetWords.length; i++) {
       final tw = targetWords[i];
       final originalWord = i < originalTargetWords.length ? originalTargetWords[i] : tw;
       
       if (recWords.contains(tw)) {
         spans.add(TextSpan(text: "$originalWord ", style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)));
       } else {
         spans.add(TextSpan(text: "$originalWord ", style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)));
       }
    }

    return spans;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pronunciation Check',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              if (_lastCalculatedScore != null && !_isListening)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getScoreColor(_lastCalculatedScore!).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '$_lastCalculatedScore%',
                    style: TextStyle(
                      color: _getScoreColor(_lastCalculatedScore!),
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              GestureDetector(
                onLongPressStart: (_) => _listen(),
                onLongPressEnd: (_) => _listen(),
                onTap: _listen, // Fallback for tap to toggle
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isListening ? Colors.redAccent : const Color(0xFFBB86FC),
                    shape: BoxShape.circle,
                    boxShadow: _isListening
                        ? [BoxShadow(color: Colors.redAccent.withValues(alpha: 0.5), blurRadius: 10, spreadRadius: 4)]
                        : [],
                  ),
                  child: Icon(
                    _isListening ? Icons.mic : Icons.mic_none,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: const TextStyle(fontSize: 20, height: 1.5),
              children: _buildDiffSpans(widget.word.sentenceContext, _recognizedText),
            ),
          ),
          if (_recognizedText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12.0),
              child: Text(
                'Heard: "$_recognizedText"',
                style: const TextStyle(color: Colors.white54, fontStyle: FontStyle.italic),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  Color _getScoreColor(int score) {
    if (score >= 80) return Colors.green;
    if (score >= 50) return Colors.orange;
    return Colors.redAccent;
  }
}
