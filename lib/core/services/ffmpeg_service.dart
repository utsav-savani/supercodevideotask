import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/ffmpeg_session.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/return_code.dart';
import 'package:ffmpeg_kit_flutter_new_min_gpl/statistics.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../models/segment.dart';
import '../utils/time_format.dart';

class FFmpegService {
  static Future<String> getOutputPath(String filename) async {
    final directory = await getApplicationDocumentsDirectory();
    final outputDir = Directory(path.join(directory.path, 'exports'));
    if (!await outputDir.exists()) {
      await outputDir.create(recursive: true);
    }
    
    // Ensure filename has .mp4 extension for iOS compatibility
    if (!filename.toLowerCase().endsWith('.mp4')) {
      final baseName = path.basenameWithoutExtension(filename);
      filename = '$baseName.mp4';
    }
    
    return path.join(outputDir.path, filename);
  }

  static Future<String?> exportSingleSegment({
    required String inputPath,
    required VideoSegment segment,
    Function(double)? onProgress,
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final outputPath = await getOutputPath('export_$timestamp.mp4');
    
    final startTime = TimeFormatUtils.formatSecondsToFFmpeg(
      segment.start.inMilliseconds / 1000.0,
    );
    final duration = TimeFormatUtils.formatSecondsToFFmpeg(
      segment.duration.inMilliseconds / 1000.0,
    );

    debugPrint('Exporting single segment:');
    debugPrint('  Input: $inputPath');
    debugPrint('  Output: $outputPath');
    debugPrint('  Start: $startTime');
    debugPrint('  Duration: $duration');

    String command = '-ss $startTime -i "$inputPath" -t $duration '
        '-c copy -movflags +faststart -y "$outputPath"';

    debugPrint('FFmpeg command: $command');

    final session = await FFmpegKit.execute(command);
    final returnCode = await session.getReturnCode();
    final logs = await session.getLogsAsString();

    if (ReturnCode.isSuccess(returnCode)) {
      debugPrint('Copy export successful');
      return outputPath;
    } else {
      debugPrint('Copy export failed, attempting re-encode. Error: $logs');
      return await _reEncodeSegment(
        inputPath: inputPath,
        segment: segment,
        outputPath: outputPath,
        onProgress: onProgress,
      );
    }
  }

  static Future<String?> _reEncodeSegment({
    required String inputPath,
    required VideoSegment segment,
    required String outputPath,
    Function(double)? onProgress,
  }) async {
    final startTime = TimeFormatUtils.formatSecondsToFFmpeg(
      segment.start.inMilliseconds / 1000.0,
    );
    final duration = TimeFormatUtils.formatSecondsToFFmpeg(
      segment.duration.inMilliseconds / 1000.0,
    );

    // iOS-compatible H.264 settings with Main@L4.1 profile
    String command = '-ss $startTime -i "$inputPath" -t $duration '
        '-vf "scale=trunc(iw/2)*2:trunc(ih/2)*2,fps=30,format=yuv420p" '
        '-c:v libx264 -preset medium -crf 23 '
        '-profile:v main -level:v 4.1 '  // iOS-compatible profile
        '-pix_fmt yuv420p '              // iOS-compatible pixel format
        '-c:a aac -ar 48000 -ac 2 -b:a 128k '
        '-movflags +faststart -f mp4 -y "$outputPath"';

    debugPrint('Re-encode command: $command');

    final completer = Completer<String?>();
    
    await FFmpegKit.executeAsync(
      command,
      (FFmpegSession session) async {
        final returnCode = await session.getReturnCode();
        if (ReturnCode.isSuccess(returnCode)) {
          debugPrint('Re-encode successful');
          completer.complete(outputPath);
        } else {
          final logs = await session.getLogsAsString();
          debugPrint('Re-encode failed: $logs');
          completer.complete(null);
        }
      },
      null,
      (Statistics statistics) {
        if (onProgress != null && segment.duration.inMilliseconds > 0) {
          final time = statistics.getTime();
          final progress = (time / segment.duration.inMilliseconds) * 100;
          onProgress(progress.clamp(0, 100));
        }
      },
    );

    return completer.future;
  }

  static Future<String?> exportMultipleSegments({
    required String inputPath,
    required List<VideoSegment> segments,
    required Duration totalDuration,
    Function(double)? onProgress,
  }) async {
    final keptSegments = segments.where((s) => !s.isDeleted).toList();
    
    if (keptSegments.isEmpty) {
      return null;
    }

    if (keptSegments.length == 1) {
      return exportSingleSegment(
        inputPath: inputPath,
        segment: keptSegments.first,
        onProgress: onProgress,
      );
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final outputPath = await getOutputPath('export_multi_$timestamp.mp4');

    String filterComplex = '';
    String concatFilter = '';
    
    for (int i = 0; i < keptSegments.length; i++) {
      final segment = keptSegments[i];
      final startTime = segment.start.inMilliseconds / 1000.0;
      final endTime = segment.end.inMilliseconds / 1000.0;
      
      filterComplex += '[0:v]trim=start=$startTime:end=$endTime,setpts=PTS-STARTPTS[v$i];';
      filterComplex += '[0:a]atrim=start=$startTime:end=$endTime,asetpts=PTS-STARTPTS[a$i];';
      
      concatFilter += '[v$i][a$i]';
    }
    
    concatFilter += 'concat=n=${keptSegments.length}:v=1:a=1[outv][outa]';
    filterComplex += concatFilter;

    // iOS-compatible H.264 settings with Main@L4.1 profile
    String command = '-i "$inputPath" '
        '-filter_complex "$filterComplex" '
        '-map "[outv]" -map "[outa]" '
        '-c:v libx264 -preset medium -crf 23 '
        '-profile:v main -level:v 4.1 '  // iOS-compatible profile
        '-pix_fmt yuv420p '              // iOS-compatible pixel format
        '-c:a aac -ar 48000 -ac 2 -b:a 128k '
        '-movflags +faststart -f mp4 -y "$outputPath"';

    debugPrint('Multi-segment export command:');
    debugPrint('Filter complex: $filterComplex');
    debugPrint('Full command: $command');

    final completer = Completer<String?>();
    
    await FFmpegKit.executeAsync(
      command,
      (FFmpegSession session) async {
        final returnCode = await session.getReturnCode();
        if (ReturnCode.isSuccess(returnCode)) {
          debugPrint('Multi-segment export successful');
          debugPrint('Output saved to: $outputPath');
          completer.complete(outputPath);
        } else {
          final logs = await session.getLogsAsString();
          debugPrint('Multi-segment export failed: $logs');
          completer.complete(null);
        }
      },
      null,
      (Statistics statistics) {
        if (onProgress != null && totalDuration.inMilliseconds > 0) {
          final time = statistics.getTime();
          final totalExportDuration = keptSegments
              .map((s) => s.duration.inMilliseconds)
              .reduce((a, b) => a + b);
          final progress = (time / totalExportDuration) * 100;
          onProgress(progress.clamp(0, 100));
        }
      },
    );

    return completer.future;
  }

  static Future<void> cancelAllSessions() async {
    await FFmpegKit.cancel();
  }
}