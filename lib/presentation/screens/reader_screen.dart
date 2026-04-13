import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../providers/providers.dart';
import '../widgets/subtitle_line_widget.dart';
import '../widgets/audio_controls_widget.dart';

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key});

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positionsListener =
      ItemPositionsListener.create();
  int _lastScrolledIndex = -1;

  @override
  Widget build(BuildContext context) {
    final lessonState = ref.watch(lessonProvider);
    final lesson = lessonState.lesson;
    final subtitles = lessonState.subtitles;
    final activeIndex = lessonState.activeIndex;

    // Auto-scroll to active subtitle
    if (subtitles.isNotEmpty &&
        activeIndex != _lastScrolledIndex &&
        _scrollController.isAttached) {
      _lastScrolledIndex = activeIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollController.scrollTo(
          index: activeIndex,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOutCubic,
          alignment: 0.35, // position near top-center
        );
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        title: Text(
          lesson?.title ?? 'Reader',
          style: GoogleFonts.outfit(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: lesson == null
          ? _NoLessonPlaceholder()
          : subtitles.isEmpty
              ? const Center(
                  child: CircularProgressIndicator(),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ScrollablePositionedList.builder(
                        itemScrollController: _scrollController,
                        itemPositionsListener: _positionsListener,
                        itemCount: subtitles.length,
                        // Padding so first/last items aren't flush to edges
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        itemBuilder: (ctx, i) {
                          final line = subtitles[i];
                          return SubtitleLineWidget(
                            line: line,
                            isActive: i == activeIndex,
                            index: i,
                            onTap: () => ref
                                .read(audioPlayerProvider.notifier)
                                .seekTo(line.startTime),
                          );
                        },
                      ),
                    ),
                    const AudioControlsWidget(),
                  ],
                ),
    );
  }
}

class _NoLessonPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.play_circle_outline,
              size: 72, color: Color(0xFFBB86FC)),
          const SizedBox(height: 20),
          Text(
            'No lesson loaded',
            style: GoogleFonts.outfit(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pick a lesson from the Library tab to start.',
            style: TextStyle(color: Colors.white38),
          ),
        ],
      ),
    );
  }
}
