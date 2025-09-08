import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:gal/gal.dart';
import 'package:permission_handler/permission_handler.dart';
import '../logic/editor_notifier.dart';
import 'widgets/timeline.dart';
import '../../../core/utils/time_format.dart';

class EditorPage extends StatefulWidget {
  final File videoFile;
  final Duration videoDuration;

  const EditorPage({
    super.key,
    required this.videoFile,
    required this.videoDuration,
  });

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  late EditorNotifier _editorNotifier;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _editorNotifier = EditorNotifier(
      videoFile: widget.videoFile,
      videoDuration: widget.videoDuration,
    );
    _initializeVideo();
  }

  Future<void> _initializeVideo() async {
    await Future.delayed(const Duration(milliseconds: 500));
    if (mounted) {
      setState(() {
        _isInitialized = true;
      });
    }
  }

  @override
  void dispose() {
    _editorNotifier.dispose();
    super.dispose();
  }

  void _showExportProgressDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return PopScope(
          canPop: false,
          child: Dialog(
            backgroundColor: Colors.grey[900],
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Exporting Video',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ListenableBuilder(
                    listenable: _editorNotifier,
                    builder: (context, child) {
                      return Column(
                        children: [
                          LinearProgressIndicator(
                            value: _editorNotifier.exportProgress / 100,
                            minHeight: 8,
                            backgroundColor: Colors.grey[700],
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.blue,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            '${_editorNotifier.exportProgress.toStringAsFixed(1)}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _editorNotifier.exportProgress < 100
                                ? 'Processing segments...'
                                : 'Finalizing export...',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _showExportOptions(String filePath) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.grey[900],
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_circle,
              color: Colors.green,
              size: 48,
            ),
            const SizedBox(height: 16),
            const Text(
              'Export Successful!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.folder, color: Colors.blue[300], size: 20),
                      const SizedBox(width: 8),
                      const Text(
                        'Saved Location:',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    filePath.split('/').last,
                    style: const TextStyle(
                      color: Colors.blue,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Temporary location - Save to Gallery to keep permanently',
                    style: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _ExportOptionButton(
                  icon: Icons.play_circle_outline,
                  label: 'Play',
                  onTap: () {
                    Navigator.pop(context);
                    OpenFilex.open(filePath);
                  },
                ),
                _ExportOptionButton(
                  icon: Icons.share,
                  label: 'Share',
                  onTap: () async {
                    Navigator.pop(context);
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(filePath)],
                        text: 'Check out my edited video!',
                      ),
                    );
                  },
                ),
                _ExportOptionButton(
                  icon: Icons.photo_library,
                  label: 'Gallery',
                  onTap: () async {
                    final scaffoldMessenger = ScaffoldMessenger.of(context);
                    Navigator.pop(context);
                    
                    try {
                      // First check if we already have access
                      bool hasAccess = await Gal.hasAccess();
                      
                      // For iOS, we need to handle permissions more carefully
                      if (Platform.isIOS && !hasAccess) {
                        // Request access using Gal's built-in method
                        hasAccess = await Gal.requestAccess();
                        
                        // If still no access, try permission_handler as fallback
                        if (!hasAccess) {
                          final status = await Permission.photos.request();
                          hasAccess = status.isGranted;
                        }
                      } else if (Platform.isAndroid && !hasAccess) {
                        // For Android, request access using Gal
                        hasAccess = await Gal.requestAccess();
                      }
                      
                      if (!hasAccess) {
                        scaffoldMessenger.showSnackBar(
                          SnackBar(
                            content: const Text('Permission denied. Please grant access in Settings to save videos to your gallery.'),
                            backgroundColor: Colors.orange,
                            action: SnackBarAction(
                              label: 'Settings',
                              onPressed: () async {
                                await openAppSettings();
                              },
                            ),
                          ),
                        );
                        return;
                      }
                      
                      // Verify file exists before attempting to save
                      final file = File(filePath);
                      if (!await file.exists()) {
                        scaffoldMessenger.showSnackBar(
                          const SnackBar(
                            content: Text('Video file not found. Please export again.'),
                            backgroundColor: Colors.red,
                          ),
                        );
                        return;
                      }
                      
                      // Additional iOS-specific checks
                      if (Platform.isIOS) {
                        final fileSize = await file.length();
                        if (fileSize == 0) {
                          scaffoldMessenger.showSnackBar(
                            const SnackBar(
                              content: Text('Video file is empty. Please export again.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }
                        
                        // Check file extension for iOS compatibility
                        if (!filePath.toLowerCase().endsWith('.mp4')) {
                          scaffoldMessenger.showSnackBar(
                            const SnackBar(
                              content: Text('Video format not supported by iOS. Please export as MP4.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }
                      }
                      
                      // Save video to gallery
                      await Gal.putVideo(filePath);
                      scaffoldMessenger.showSnackBar(
                        const SnackBar(
                          content: Text('Video saved to gallery successfully!'),
                          backgroundColor: Colors.green,
                          duration: Duration(seconds: 2),
                        ),
                      );
                      
                    } catch (e) {
                      String errorMessage = 'Failed to save video to gallery';
                      String errorDetails = e.toString();
                      
                      // Provide more specific error messages
                      if (e.toString().contains('Permission')) {
                        errorMessage = 'Permission denied. Please check app permissions in Settings.';
                      } else if (e.toString().contains('No such file')) {
                        errorMessage = 'Video file not found. Please export the video again.';
                      } else if (e.toString().contains('access')) {
                        errorMessage = 'Access denied. Please grant photo library permissions.';
                      } else if (e.toString().toLowerCase().contains('format') || 
                                 e.toString().toLowerCase().contains('support') ||
                                 e.toString().toLowerCase().contains('codec')) {
                        // iOS-specific format error
                        if (Platform.isIOS) {
                          errorMessage = 'Video format not supported by iOS Photos. This may be due to incompatible video encoding. Please try exporting the video again.';
                        } else {
                          errorMessage = 'Video format not supported by your device\'s gallery.';
                        }
                      }
                      
                      scaffoldMessenger.showSnackBar(
                        SnackBar(
                          content: Text(Platform.isIOS && errorDetails.toLowerCase().contains('format') 
                              ? errorMessage  // Don't show technical details for iOS format errors
                              : '$errorMessage\nError: $errorDetails'),
                          backgroundColor: Colors.red,
                          duration: const Duration(seconds: 4),
                          action: errorMessage.contains('Permission') || errorMessage.contains('access')
                              ? SnackBarAction(
                                  label: 'Settings',
                                  onPressed: () async {
                                    await openAppSettings();
                                  },
                                )
                              : null,
                        ),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.grey[900],
        elevation: 0,
        title: const Text('Edit Video'),
        actions: [
          ListenableBuilder(
            listenable: _editorNotifier,
            builder: (context, child) {
              if (_editorNotifier.isExporting) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        value: _editorNotifier.exportProgress / 100,
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.blue),
                      ),
                    ),
                  ),
                );
              }
              
              return TextButton.icon(
                onPressed: _editorNotifier.keptSegments.isEmpty
                    ? null
                    : () async {
                        _showExportProgressDialog();
                        final scaffoldMessenger = ScaffoldMessenger.of(context);
                        final navigator = Navigator.of(context);
                        
                        // Wait for export to complete
                        await _editorNotifier.exportVideo();
                        
                        // Small delay to ensure UI updates
                        await Future.delayed(const Duration(milliseconds: 500));
                        
                        if (!mounted) return;
                        navigator.pop(); // Close progress dialog
                        
                        if (_editorNotifier.exportedFilePath != null) {
                          debugPrint('Showing export options for: ${_editorNotifier.exportedFilePath}');
                          _showExportOptions(_editorNotifier.exportedFilePath!);
                        } else {
                          debugPrint('Export failed - no file path returned');
                          scaffoldMessenger.showSnackBar(
                            const SnackBar(
                              content: Text('Export failed - Check console for details'),
                              backgroundColor: Colors.red,
                              duration: Duration(seconds: 3),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.download, size: 20),
                label: const Text('Export'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.blue,
                ),
              );
            },
          ),
        ],
      ),
      body: !_isInitialized
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: Container(
                    color: Colors.black,
                    child: ListenableBuilder(
                      listenable: _editorNotifier,
                      builder: (context, child) {
                        if (_editorNotifier.videoController.value.isInitialized) {
                          return Center(
                            child: AspectRatio(
                              aspectRatio: _editorNotifier.videoController.value.aspectRatio,
                              child: VideoPlayer(_editorNotifier.videoController),
                            ),
                          );
                        }
                        return const Center(
                          child: CircularProgressIndicator(),
                        );
                      },
                    ),
                  ),
                ),
                
                Container(
                  color: Colors.grey[850],
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ListenableBuilder(
                        listenable: _editorNotifier,
                        builder: (context, child) {
                          return IconButton(
                            onPressed: _editorNotifier.isPlaying
                                ? _editorNotifier.pause
                                : _editorNotifier.play,
                            icon: Icon(
                              _editorNotifier.isPlaying
                                  ? Icons.pause
                                  : Icons.play_arrow,
                              color: Colors.white,
                              size: 32,
                            ),
                          );
                        },
                      ),
                      IconButton(
                        onPressed: () {
                          _editorNotifier.splitAtPlayhead();
                          // Show feedback
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(_editorNotifier.segments.length > 1 
                                ? 'Segment split successfully' 
                                : 'Move playhead to split position'),
                              duration: const Duration(seconds: 1),
                              backgroundColor: _editorNotifier.segments.length > 1 
                                ? Colors.green 
                                : Colors.orange,
                            ),
                          );
                        },
                        icon: const Icon(
                          Icons.cut,
                          color: Colors.white,
                          size: 28,
                        ),
                        tooltip: 'Split at playhead',
                      ),
                      ListenableBuilder(
                        listenable: _editorNotifier,
                        builder: (context, child) {
                          final canDelete = _editorNotifier.segments.length > 1 ||
                              (_editorNotifier.segments.length == 1 && 
                               !_editorNotifier.segments.first.isDeleted);
                          
                          return IconButton(
                            onPressed: canDelete
                                ? _editorNotifier.deleteSelectedSegment
                                : null,
                            icon: Icon(
                              Icons.delete_outline,
                              color: canDelete ? Colors.red : Colors.grey,
                              size: 28,
                            ),
                            tooltip: 'Delete',
                          );
                        },
                      ),
                    ],
                  ),
                ),
                
                ListenableBuilder(
                  listenable: _editorNotifier,
                  builder: (context, child) {
                    return TimelineWidget(
                      editorNotifier: _editorNotifier,
                      videoFile: widget.videoFile,
                      videoDuration: widget.videoDuration,
                    );
                  },
                ),
                
                Container(
                  color: Colors.grey[900],
                  padding: const EdgeInsets.all(16),
                  child: ListenableBuilder(
                    listenable: _editorNotifier,
                    builder: (context, child) {
                      final keptCount = _editorNotifier.keptSegments.length;
                      final totalCount = _editorNotifier.segments.length;
                      final keptDuration = _editorNotifier.keptSegments
                          .map((s) => s.duration)
                          .fold(Duration.zero, (a, b) => a + b);
                      
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$keptCount/$totalCount segments',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            'Duration: ${TimeFormatUtils.formatDuration(keptDuration)}',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _ExportOptionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ExportOptionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.blue, size: 28),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}