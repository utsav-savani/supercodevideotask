import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../../../core/models/segment.dart';
import '../../../core/services/ffmpeg_service.dart';

class EditorNotifier extends ChangeNotifier {
  final File videoFile;
  final Duration videoDuration;
  late VideoPlayerController _videoController;
  
  List<VideoSegment> _segments = [];
  int _selectedSegmentIndex = 0;
  Duration _playheadPosition = Duration.zero;
  bool _isPlaying = false;
  bool _isExporting = false;
  double _exportProgress = 0.0;
  String? _exportedFilePath;
  
  List<VideoSegment> get segments => _segments;
  int get selectedSegmentIndex => _selectedSegmentIndex;
  Duration get playheadPosition => _playheadPosition;
  bool get isPlaying => _isPlaying;
  bool get isExporting => _isExporting;
  double get exportProgress => _exportProgress;
  String? get exportedFilePath => _exportedFilePath;
  VideoPlayerController get videoController => _videoController;

  List<VideoSegment> get keptSegments => 
      _segments.where((s) => !s.isDeleted).toList();

  EditorNotifier({
    required this.videoFile,
    required this.videoDuration,
  }) {
    _initializeController();
    _segments = [
      VideoSegment(
        start: Duration.zero,
        end: videoDuration,
        index: 0,
      ),
    ];
  }

  Future<void> _initializeController() async {
    _videoController = VideoPlayerController.file(videoFile);
    await _videoController.initialize();
    _videoController.addListener(_onVideoUpdate);
    notifyListeners();
  }

  void _onVideoUpdate() {
    if (_isPlaying && _videoController.value.isPlaying) {
      final currentPosition = _videoController.value.position;
      
      final nextSegment = _findNextPlayableSegment(currentPosition);
      if (nextSegment != null && currentPosition >= nextSegment.start) {
        _playheadPosition = currentPosition;
      } else if (nextSegment != null) {
        _videoController.seekTo(nextSegment.start);
        _playheadPosition = nextSegment.start;
      } else {
        pause();
      }
      
      notifyListeners();
    }
  }

  VideoSegment? _findNextPlayableSegment(Duration position) {
    final playableSegments = keptSegments;
    
    for (final segment in playableSegments) {
      if (position >= segment.start && position < segment.end) {
        return segment;
      }
      if (position < segment.start) {
        return segment;
      }
    }
    
    return null;
  }

  void updatePlayheadPosition(Duration position) {
    _playheadPosition = position;
    _updateSelectedSegment(position);
    
    if (_videoController.value.isInitialized) {
      _videoController.seekTo(position);
    }
    
    notifyListeners();
  }

  void _updateSelectedSegment(Duration position) {
    for (int i = 0; i < _segments.length; i++) {
      if (position >= _segments[i].start && position <= _segments[i].end) {
        _selectedSegmentIndex = i;
        break;
      }
    }
  }

  void selectSegment(int index) {
    if (index >= 0 && index < _segments.length) {
      _selectedSegmentIndex = index;
      notifyListeners();
    }
  }

  void splitAtPlayhead() {
    if (_selectedSegmentIndex >= _segments.length) {
      debugPrint('Split failed: Invalid segment index');
      return;
    }
    
    final currentSegment = _segments[_selectedSegmentIndex];
    debugPrint('Splitting segment at position: ${_playheadPosition.inSeconds}s');
    debugPrint('Current segment: start=${currentSegment.start.inSeconds}s, end=${currentSegment.end.inSeconds}s');
    
    // Check if playhead is within the segment
    if (_playheadPosition <= currentSegment.start || 
        _playheadPosition >= currentSegment.end) {
      debugPrint('Split failed: Playhead not within segment bounds');
      return;
    }

    final newSegments = <VideoSegment>[];
    
    for (int i = 0; i < _segments.length; i++) {
      if (i == _selectedSegmentIndex) {
        // Create first part
        newSegments.add(VideoSegment(
          start: currentSegment.start,
          end: _playheadPosition,
          isDeleted: currentSegment.isDeleted,
          index: newSegments.length,
        ));
        
        // Create second part
        newSegments.add(VideoSegment(
          start: _playheadPosition,
          end: currentSegment.end,
          isDeleted: currentSegment.isDeleted,
          index: newSegments.length,
        ));
      } else {
        newSegments.add(_segments[i].copyWith(index: newSegments.length));
      }
    }
    
    _segments = newSegments;
    _selectedSegmentIndex = newSegments.indexWhere(
      (s) => s.start == _playheadPosition
    );
    
    debugPrint('Split successful: Now have ${_segments.length} segments');
    notifyListeners();
  }

  void deleteSelectedSegment() {
    if (_selectedSegmentIndex >= _segments.length) return;
    
    final allDeleted = _segments.every((s) => s.isDeleted || s == _segments[_selectedSegmentIndex]);
    if (allDeleted) {
      return;
    }

    _segments[_selectedSegmentIndex] = _segments[_selectedSegmentIndex].copyWith(
      isDeleted: true,
    );
    
    final nextKeptSegment = _findNextKeptSegment(_selectedSegmentIndex);
    if (nextKeptSegment != -1) {
      _selectedSegmentIndex = nextKeptSegment;
      _playheadPosition = _segments[nextKeptSegment].start;
      _videoController.seekTo(_playheadPosition);
    }
    
    notifyListeners();
  }

  int _findNextKeptSegment(int fromIndex) {
    for (int i = fromIndex + 1; i < _segments.length; i++) {
      if (!_segments[i].isDeleted) return i;
    }
    
    for (int i = 0; i < fromIndex; i++) {
      if (!_segments[i].isDeleted) return i;
    }
    
    return -1;
  }

  Future<void> play() async {
    if (!_videoController.value.isInitialized) return;
    
    final nextSegment = _findNextPlayableSegment(_playheadPosition);
    if (nextSegment == null) return;
    
    if (_playheadPosition < nextSegment.start || 
        _playheadPosition >= nextSegment.end) {
      await _videoController.seekTo(nextSegment.start);
      _playheadPosition = nextSegment.start;
    }
    
    _isPlaying = true;
    await _videoController.play();
    notifyListeners();
    
    _monitorPlayback();
  }

  void _monitorPlayback() {
    if (!_isPlaying) return;
    
    Future.delayed(const Duration(milliseconds: 50), () {
      if (!_isPlaying) return;
      
      final position = _videoController.value.position;
      final currentSegment = _getCurrentPlayableSegment(position);
      
      if (currentSegment == null || position >= currentSegment.end) {
        final nextSegment = _getNextPlayableSegment(currentSegment);
        
        if (nextSegment != null) {
          _videoController.seekTo(nextSegment.start);
          _playheadPosition = nextSegment.start;
        } else {
          pause();
          return;
        }
      } else {
        _playheadPosition = position;
      }
      
      notifyListeners();
      _monitorPlayback();
    });
  }

  VideoSegment? _getCurrentPlayableSegment(Duration position) {
    for (final segment in keptSegments) {
      if (position >= segment.start && position < segment.end) {
        return segment;
      }
    }
    return null;
  }

  VideoSegment? _getNextPlayableSegment(VideoSegment? currentSegment) {
    if (currentSegment == null) return keptSegments.isNotEmpty ? keptSegments.first : null;
    
    final currentIndex = keptSegments.indexOf(currentSegment);
    if (currentIndex < keptSegments.length - 1) {
      return keptSegments[currentIndex + 1];
    }
    
    return null;
  }

  void pause() {
    _isPlaying = false;
    _videoController.pause();
    notifyListeners();
  }

  Future<void> exportVideo() async {
    if (_isExporting) return;
    
    debugPrint('Starting export...');
    _isExporting = true;
    _exportProgress = 0.0;
    _exportedFilePath = null;
    notifyListeners();

    try {
      final keptSegmentsList = keptSegments;
      
      debugPrint('Kept segments count: ${keptSegmentsList.length}');
      if (keptSegmentsList.isEmpty) {
        throw Exception('No segments to export');
      }

      // Debug segment info
      for (var seg in keptSegmentsList) {
        debugPrint('Segment: start=${seg.start.inSeconds}s, end=${seg.end.inSeconds}s, duration=${seg.duration.inSeconds}s');
      }

      String? outputPath;
      
      if (keptSegmentsList.length == 1) {
        debugPrint('Exporting single segment...');
        outputPath = await FFmpegService.exportSingleSegment(
          inputPath: videoFile.path,
          segment: keptSegmentsList.first,
          onProgress: (progress) {
            _exportProgress = progress;
            debugPrint('Export progress: $progress%');
            notifyListeners();
          },
        );
      } else {
        debugPrint('Exporting multiple segments...');
        outputPath = await FFmpegService.exportMultipleSegments(
          inputPath: videoFile.path,
          segments: _segments,
          totalDuration: videoDuration,
          onProgress: (progress) {
            _exportProgress = progress;
            debugPrint('Export progress: $progress%');
            notifyListeners();
          },
        );
      }

      // Verify file exists
      if (outputPath != null) {
        final file = File(outputPath);
        if (await file.exists()) {
          final fileSize = await file.length();
          debugPrint('Export completed successfully!');
          debugPrint('File: $outputPath');
          debugPrint('Size: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');
          _exportedFilePath = outputPath;
        } else {
          debugPrint('ERROR: Export file not found at: $outputPath');
          _exportedFilePath = null;
        }
      } else {
        debugPrint('ERROR: Export returned null path');
        _exportedFilePath = null;
      }
      _exportProgress = 100.0;
      debugPrint('Export process finished');
    } catch (e, stackTrace) {
      debugPrint('Export error: $e');
      debugPrint('Stack trace: $stackTrace');
      _exportedFilePath = null;
    } finally {
      _isExporting = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _videoController.removeListener(_onVideoUpdate);
    _videoController.dispose();
    super.dispose();
  }
}