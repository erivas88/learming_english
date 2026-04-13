import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../../domain/models/lesson.dart';

/// Scans the asset manifest to discover paired MP3 + SRT lessons.
class LessonRepository {
  Future<List<Lesson>> getLessons() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final allKeys = manifest.listAssets();

    final srtKeys = allKeys
        .where((k) => k.startsWith('assets/subtitles/') && k.endsWith('.srt'))
        .toList();

    final mp3Keys = allKeys
        .where((k) => k.startsWith('assets/audio/') && k.endsWith('.mp3'))
        .toSet();

    final lessons = <Lesson>[];
    for (final srtPath in srtKeys) {
      final baseName = srtPath
          .replaceFirst('assets/subtitles/', '')
          .replaceFirst('.srt', '');

      final audioPath = 'assets/audio/$baseName.mp3';
      final hasAudio = mp3Keys.contains(audioPath);

      final title = baseName
          .replaceAll('_', ' ')
          .split(' ')
          .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');

      lessons.add(Lesson(
        id: baseName,
        title: title,
        audioPath: hasAudio ? audioPath : null,
        subtitlePath: srtPath,
        isLocal: false,
      ));
    }

    // Include local lessons
    try {
      final appDocsDir = await getApplicationDocumentsDirectory();
      final localAudioDir = Directory(p.join(appDocsDir.path, 'audio'));
      final localSubDir = Directory(p.join(appDocsDir.path, 'subtitles'));

      if (await localSubDir.exists()) {
        final List<FileSystemEntity> subFiles = await localSubDir.list().toList();
        final srtFiles = subFiles.whereType<File>().where((f) => f.path.endsWith('.srt'));

        for (final srtFile in srtFiles) {
          final baseName = p.basenameWithoutExtension(srtFile.path);
          final expectedAudioPath = p.join(localAudioDir.path, '$baseName.mp3');
          final hasAudio = await File(expectedAudioPath).exists();

          final title = baseName
              .replaceAll('_', ' ')
              .split(' ')
              .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
              .join(' ') + ' (Local)';

          lessons.add(Lesson(
            id: 'local_$baseName',
            title: title,
            audioPath: hasAudio ? expectedAudioPath : null,
            subtitlePath: srtFile.path,
            isLocal: true,
          ));
        }
      }
    } catch (e) {
      print('Error loading local lessons: $e');
    }

    lessons.sort((a, b) => a.title.compareTo(b.title));
    return lessons;
  }
}
