import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:translator/translator.dart';

import '../../domain/models/subtitle_line.dart';
import '../../domain/models/vocab_word.dart';
import '../../data/db/database_helper.dart';
import '../../providers/providers.dart';
import '../../providers/vocab_provider.dart';

class SubtitleLineWidget extends ConsumerWidget {
  final SubtitleLine line;
  final bool isActive;
  final int index;
  final VoidCallback onTap;

  const SubtitleLineWidget({
    super.key,
    required this.line,
    required this.isActive,
    required this.index,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final loopingIndex = ref.watch(audioPlayerProvider.notifier).loopingIndex;
    final isLooping = loopingIndex == index;

    return AnimatedScale(
      scale: isActive ? 1.03 : 1.0,
      duration: const Duration(milliseconds: 200),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          decoration: BoxDecoration(
            color: isActive
                ? scheme.primary.withValues(alpha: 0.18)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: isActive
                ? Border.all(color: scheme.primary.withValues(alpha:  0.5), width: 1)
                : null,
          ),
          child: SizedBox(
            width: double.infinity,
            child: SelectableText(
              line.text,
              style: TextStyle(
                fontSize: isActive ? 18 : 15,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isActive ? scheme.primary : scheme.onSurface.withValues(alpha: 0.75),
                height: 1.5,
              ),
              onTap: onTap,
              contextMenuBuilder: (context, editableTextState) {
                final List<ContextMenuButtonItem> buttonItems =
                    editableTextState.contextMenuButtonItems;
                
                buttonItems.insert(
                  0,
                  ContextMenuButtonItem(
                    label: 'Guardar/Traducir',
                    onPressed: () {
                      final selection = editableTextState.textEditingValue.selection;
                      final selectedText = selection.textInside(line.text).trim();
                      
                      editableTextState.hideToolbar();
                      editableTextState.userUpdateTextEditingValue(
                        editableTextState.textEditingValue.copyWith(
                          selection: const TextSelection.collapsed(offset: 0),
                        ),
                        SelectionChangedCause.tap,
                      );

                      if (selectedText.isNotEmpty) {
                        _saveAndTranslateSelection(context, ref, selectedText, line);
                      }
                    },
                  ),
                );

                return AdaptiveTextSelectionToolbar.buttonItems(
                  anchors: editableTextState.contextMenuAnchors,
                  buttonItems: buttonItems,
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveAndTranslateSelection(
    BuildContext context,
    WidgetRef ref,
    String selectedPhrase,
    SubtitleLine line,
  ) async {
    final wordCtrl = TextEditingController(text: selectedPhrase);
    final translationCtrl = TextEditingController();
    final lessonState = ref.read(lessonProvider);
    final audioPos = ref.read(audioPlayerProvider).position;

    // Fire auto-translate in background
    GoogleTranslator().translate(selectedPhrase, to: 'es').then((translation) {
      if (translationCtrl.text.isEmpty && translation.text != selectedPhrase) {
        translationCtrl.text = translation.text;
      }
    }).catchError((_) {});

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E1E2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('💾 Save Phrase',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _dialogLabel('Phrase'),
            const SizedBox(height: 4),
            _dialogField(wordCtrl, hint: 'Phrase'),
            const SizedBox(height: 12),
            _dialogLabel('Translation'),
            const SizedBox(height: 4),
            _dialogField(translationCtrl, hint: 'Enter translation…'),
            const SizedBox(height: 12),
            _dialogLabel('Context'),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white10,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                line.text,
                style: const TextStyle(
                    color: Colors.white70, fontSize: 13, height: 1.4),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5))),
          ),
          FilledButton(
            onPressed: () async {
              final vocab = VocabWord(
                word: wordCtrl.text.trim(),
                translation: translationCtrl.text.trim(),
                sentenceContext: line.text,
                timestampMs: audioPos.inMilliseconds,
                lessonId: lessonState.lesson?.id ?? '',
                nextReview: DateTime.now(),
              );

              try {
                await DatabaseHelper.instance.incrementWordClick(selectedPhrase.toLowerCase());
                await ref.read(vocabProvider.notifier).insertWord(vocab);
                await DatabaseHelper.instance.logDailyWordLearned();

                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text('✅ Guardado: "${wordCtrl.text.trim()}"'),
                      backgroundColor: const Color(0xFF2E7D52),
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 3),
                    ),
                  );
                }
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(
                      content: Text('⚠️ Error de DB (Haz Hot Restart): $e'),
                      backgroundColor: Colors.redAccent,
                      behavior: SnackBarBehavior.floating,
                      duration: const Duration(seconds: 5),
                    ),
                  );
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _dialogLabel(String text) => Text(
        text,
        style: const TextStyle(
            color: Colors.white54, fontSize: 11, letterSpacing: 0.8),
      );

  Widget _dialogField(TextEditingController ctrl, {required String hint}) =>
      TextField(
        controller: ctrl,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white38),
          filled: true,
          fillColor: Colors.white12,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border:
              OutlineInputBorder(borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none),
        ),
      );
}

