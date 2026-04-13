import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class FileImportService {
  Future<bool> importLesson() async {
    // 1. Pick MP3 audio file
    FilePickerResult? audioResult = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3'],
      dialogTitle: 'Select Lesson Audio (.mp3)',
    );

    if (audioResult == null || audioResult.files.single.path == null) {
      return false;
    }
    
    // 2. Pick paired SRT subtitle file
    FilePickerResult? subtitleResult = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['srt'],
      dialogTitle: 'Select Paired Subtitles (.srt)',
    );

    if (subtitleResult == null || subtitleResult.files.single.path == null) {
      return false;
    }

    final audioFile = File(audioResult.files.single.path!);
    final subtitleFile = File(subtitleResult.files.single.path!);

    // Ensure the base names map somehow or we just use the selected SRT's basename
    final srtBaseName = p.basenameWithoutExtension(subtitleFile.path);

    // Save mapping to application documents directory
    final appDocsDir = await getApplicationDocumentsDirectory();
    final localAudioDir = Directory(p.join(appDocsDir.path, 'audio'));
    final localSubDir = Directory(p.join(appDocsDir.path, 'subtitles'));

    if (!await localAudioDir.exists()) {
      await localAudioDir.create(recursive: true);
    }
    if (!await localSubDir.exists()) {
      await localSubDir.create(recursive: true);
    }

    final newAudioPath = p.join(localAudioDir.path, '\${srtBaseName}.mp3');
    final newSubPath = p.join(localSubDir.path, '\${srtBaseName}.srt');

    await audioFile.copy(newAudioPath);
    await subtitleFile.copy(newSubPath);

    return true;
  }
}
