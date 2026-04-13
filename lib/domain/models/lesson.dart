class Lesson {
  final String id;
  final String title;
  final String? audioPath; // null if no paired MP3
  final String subtitlePath;
  final bool isLocal;

  const Lesson({
    required this.id,
    required this.title,
    this.audioPath,
    required this.subtitlePath,
    this.isLocal = false,
  });

  bool get hasAudio => audioPath != null;
}
