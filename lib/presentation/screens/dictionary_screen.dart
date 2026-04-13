import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../domain/models/vocab_word.dart';
import '../../providers/providers.dart';
import '../../providers/vocab_provider.dart';
import '../widgets/shadowing_stt_widget.dart';

class DictionaryScreen extends ConsumerStatefulWidget {
  const DictionaryScreen({super.key});

  @override
  ConsumerState<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends ConsumerState<DictionaryScreen> {
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(vocabProvider.notifier).loadAll());
  }

  @override
  Widget build(BuildContext context) {
    final vocabState = ref.watch(vocabProvider);
    final allWords = vocabState.allWords;

    final filteredWords = allWords.where((w) {
      if (_searchQuery.isEmpty) return true;
      return w.word.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          w.translation.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        title: Text(
          'Dictionary',
          style: GoogleFonts.outfit(
            fontSize: 26,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search words...',
                hintStyle: const TextStyle(color: Colors.white54),
                prefixIcon: const Icon(Icons.search, color: Colors.white54),
                filled: true,
                fillColor: const Color(0xFF1E1E2E),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val;
                });
              },
            ),
          ),
          Expanded(
            child: vocabState.isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredWords.isEmpty
                    ? Center(
                        child: Text(
                          'No words found.',
                          style: GoogleFonts.outfit(color: Colors.white54),
                        ),
                      )
                    : ListView.builder(
                        itemCount: filteredWords.length,
                        itemBuilder: (context, index) {
                          final word = filteredWords[index];
                          return Card(
                            color: const Color(0xFF1E1E2E),
                            margin: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 6),
                            child: ListTile(
                              title: Text(
                                word.word,
                                style: GoogleFonts.outfit(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                word.translation,
                                style: const TextStyle(color: Colors.white70),
                              ),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: _getRoleColor(word.wordRole),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      word.wordRole,
                                      style: const TextStyle(color: Colors.white, fontSize: 10),
                                    ),
                                  ),
                                  if (word.maxPronunciationScore > 0) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.stars, color: Colors.amber, size: 12),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${word.maxPronunciationScore}%',
                                          style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                              onTap: () {
                                _showWordDetails(context, ref, word);
                              },
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role.toLowerCase()) {
      case 'noun':
        return Colors.blueAccent;
      case 'verb':
        return Colors.green;
      case 'adjective':
        return Colors.orange;
      case 'phrasal verb':
        return Colors.deepPurpleAccent;
      case 'idiom':
        return Colors.pinkAccent;
      default:
        return Colors.grey;
    }
  }

  void _showWordDetails(BuildContext context, WidgetRef ref, VocabWord word) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E2E),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return _WordDetailsSheet(word: word);
      },
    );
  }
}

class _WordDetailsSheet extends ConsumerStatefulWidget {
  final VocabWord word;
  const _WordDetailsSheet({required this.word});

  @override
  ConsumerState<_WordDetailsSheet> createState() => _WordDetailsSheetState();
}

class _WordDetailsSheetState extends ConsumerState<_WordDetailsSheet> {
  List<String> _examples = [];
  bool _isLoadingExamples = false;

  @override
  Widget build(BuildContext context) {
    final word = widget.word;
    final geminiService = ref.read(geminiServiceProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      word.word,
                      style: GoogleFonts.outfit(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.volume_up_rounded, color: Color(0xFFBB86FC), size: 32),
                    onPressed: () {
                      geminiService.speakWord(word.word);
                    },
                  )
                ],
              ),
              const SizedBox(height: 8),
              Text(
                word.translation,
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Original Context',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  word.sentenceContext,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
              const SizedBox(height: 24),
              ShadowingSTTWidget(word: word),
              const SizedBox(height: 24),
              Center(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFBB86FC),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Generate AI Examples'),
                  onPressed: () async {
                    setState(() {
                      _isLoadingExamples = true;
                    });
                    try {
                      final ex = await geminiService.generateSentences(word.word);
                      setState(() {
                        _examples = ex;
                        _isLoadingExamples = false;
                      });
                    } catch (e) {
                      setState(() {
                        _isLoadingExamples = false;
                      });
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to generate: $e')),
                        );
                      }
                    }
                  },
                ),
              ),
              const SizedBox(height: 24),
              if (_isLoadingExamples)
                const Center(child: CircularProgressIndicator())
              else if (_examples.isNotEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'AI Generated Examples',
                      style: TextStyle(
                        color: Colors.white54,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ..._examples.map((ex) => Padding(
                          padding: const EdgeInsets.only(bottom: 12.0),
                          child: Text(
                            '• $ex',
                            style: const TextStyle(
                                color: Colors.white, fontSize: 16, height: 1.4),
                          ),
                        )),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}
