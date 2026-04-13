import '../../domain/models/subtitle_line.dart';

/// Parses SRT subtitle files into a list of [SubtitleLine] objects.
class SrtParser {
  // Matches: "HH:MM:SS,mmm --> HH:MM:SS,mmm"
  static final _timecodeRegex = RegExp(
    r'(\d{2}):(\d{2}):(\d{2}),(\d{3})\s*-->\s*(\d{2}):(\d{2}):(\d{2}),(\d{3})',
  );

  List<SubtitleLine> parse(String srtContent) {
    final lines = <SubtitleLine>[];
    // Split by double newline (handles both \r\n and \n)
    final blocks = srtContent
        .replaceAll('\r\n', '\n')
        .trim()
        .split(RegExp(r'\n\s*\n'));

    for (final block in blocks) {
      final trimmed = block.trim();
      if (trimmed.isEmpty) continue;

      final blockLines = trimmed.split('\n');
      if (blockLines.length < 2) continue;

      // First line: index (optional to validate)
      int index;
      try {
        index = int.parse(blockLines[0].trim());
      } catch (_) {
        continue;
      }

      // Second line: timecodes
      final timeMatch = _timecodeRegex.firstMatch(blockLines[1]);
      if (timeMatch == null) continue;

      final startTime = _toDuration(
        timeMatch.group(1)!,
        timeMatch.group(2)!,
        timeMatch.group(3)!,
        timeMatch.group(4)!,
      );
      final endTime = _toDuration(
        timeMatch.group(5)!,
        timeMatch.group(6)!,
        timeMatch.group(7)!,
        timeMatch.group(8)!,
      );

      // Remaining lines: text (strip HTML tags like <i>)
      final text = blockLines
          .sublist(2)
          .map((l) => l.replaceAll(RegExp(r'<[^>]+>'), '').trim())
          .where((l) => l.isNotEmpty)
          .join(' ');

      if (text.isEmpty) continue;

      final wordsList = text
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList();

      lines.add(SubtitleLine(
        index: index,
        startTime: startTime,
        endTime: endTime,
        text: text,
        wordsList: wordsList,
      ));
    }

    return lines;
  }

  Duration _toDuration(
      String hours, String minutes, String seconds, String millis) {
    return Duration(
      hours: int.parse(hours),
      minutes: int.parse(minutes),
      seconds: int.parse(seconds),
      milliseconds: int.parse(millis),
    );
  }
}
