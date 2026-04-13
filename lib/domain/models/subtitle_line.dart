class SubtitleLine {
  final int index;
  final Duration startTime;
  final Duration endTime;
  final String text;
  final List<String> wordsList;

  const SubtitleLine({
    required this.index,
    required this.startTime,
    required this.endTime,
    required this.text,
    required this.wordsList,
  });

  bool containsPosition(Duration position) =>
      position >= startTime && position <= endTime;
}
