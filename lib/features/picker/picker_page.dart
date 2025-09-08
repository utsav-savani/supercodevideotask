import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:gal/gal.dart';
import 'package:path/path.dart' as path;
import '../editor/ui/editor_page.dart';

class PickerPage extends StatefulWidget {
  const PickerPage({super.key});

  @override
  State<PickerPage> createState() => _PickerPageState();
}

class _PickerPageState extends State<PickerPage> {
  bool _isLoading = false;
  String? _errorMessage;
  List<File> _exportedVideos = [];
  
  @override
  void initState() {
    super.initState();
    _loadExportedVideos();
  }
  
  Future<void> _loadExportedVideos() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final exportDir = Directory(path.join(directory.path, 'exports'));
      
      if (await exportDir.exists()) {
        final files = exportDir.listSync()
            .whereType<File>()
            .where((file) => file.path.endsWith('.mp4'))
            .toList()
          ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
        
        setState(() {
          _exportedVideos = files;
        });
        
        debugPrint('Found ${_exportedVideos.length} exported videos');
      }
    } catch (e) {
      debugPrint('Error loading exported videos: $e');
    }
  }
  
  Future<void> _deleteVideo(File file) async {
    try {
      await file.delete();
      await _loadExportedVideos();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Video deleted'),
          backgroundColor: Colors.orange,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
  
  void _showVideoOptions(File file) {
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
            Text(
              path.basename(file.path),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Size: ${(file.statSync().size / 1024 / 1024).toStringAsFixed(2)} MB',
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _VideoOptionButton(
                  icon: Icons.play_circle_outline,
                  label: 'Play',
                  onTap: () {
                    Navigator.pop(context);
                    OpenFilex.open(file.path);
                  },
                ),
                _VideoOptionButton(
                  icon: Icons.share,
                  label: 'Share',
                  onTap: () async {
                    Navigator.pop(context);
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [XFile(file.path)],
                        text: 'Check out my edited video!',
                      ),
                    );
                  },
                ),
                _VideoOptionButton(
                  icon: Icons.photo_library,
                  label: 'Save',
                  onTap: () async {
                    final scaffoldMessenger = ScaffoldMessenger.of(context);
                    Navigator.pop(context);
                    try {
                      await Gal.putVideo(file.path);
                      scaffoldMessenger.showSnackBar(
                        const SnackBar(
                          content: Text('Saved to gallery'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    } catch (e) {
                      scaffoldMessenger.showSnackBar(
                        SnackBar(
                          content: Text('Failed to save: ${e.toString()}'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                ),
                _VideoOptionButton(
                  icon: Icons.delete,
                  label: 'Delete',
                  color: Colors.red,
                  onTap: () {
                    Navigator.pop(context);
                    _deleteVideo(file);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _requestPermissions() async {
    if (Platform.isAndroid) {
      final androidVersion = await _getAndroidVersion();
      
      if (androidVersion >= 33) {
        // Android 13+ - Request specific media permissions
        final videos = await Permission.videos.request();
        if (!videos.isGranted) {
          final photos = await Permission.photos.request();
          return photos.isGranted || videos.isGranted;
        }
        return videos.isGranted;
      } else {
        // Android 12 and below - Request storage permission
        final storage = await Permission.storage.request();
        return storage.isGranted;
      }
    } else if (Platform.isIOS) {
      // iOS - Request photo library permission
      final photos = await Permission.photos.request();
      return photos.isGranted;
    }
    return true;
  }

  Future<int> _getAndroidVersion() async {
    if (Platform.isAndroid) {
      // Default to Android 13+ behavior if we can't determine version
      return 33;
    }
    return 0;
  }

  Future<void> _handlePermissionDenied() async {
    final shouldOpenSettings = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Permission Required'),
        content: const Text(
          'This app needs access to your media files to select videos for editing. '
          'Please grant permission in settings.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Open Settings'),
          ),
        ],
      ),
    );

    if (shouldOpenSettings == true) {
      await openAppSettings();
    }
  }

  Future<void> _pickVideo() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Request permissions first
      final hasPermission = await _requestPermissions();
      
      if (!hasPermission) {
        await _handlePermissionDenied();
        setState(() {
          _isLoading = false;
          _errorMessage = 'Permission denied. Please grant access to select videos.';
        });
        return;
      }

      final result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        final file = File(result.files.single.path!);
        
        if (!file.path.toLowerCase().endsWith('.mp4')) {
          setState(() {
            _errorMessage = 'Please select an MP4 video file';
            _isLoading = false;
          });
          return;
        }

        final controller = VideoPlayerController.file(file);
        
        try {
          await controller.initialize();
          final duration = controller.value.duration;
          controller.dispose();

          if (!mounted) return;

          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => EditorPage(
                videoFile: file,
                videoDuration: duration,
              ),
            ),
          );
          // Refresh the list when returning from editor
          _loadExportedVideos();
        } catch (e) {
          setState(() {
            _errorMessage = 'Failed to load video: ${e.toString()}';
          });
        }
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Error picking file: ${e.toString()}';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Video Editor'),
        backgroundColor: Colors.grey[900],
        elevation: 0,
        actions: [
          if (_exportedVideos.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadExportedVideos,
              tooltip: 'Refresh',
            ),
        ],
      ),
      body: _exportedVideos.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.video_library_outlined,
                    size: 80,
                    color: Colors.grey[600],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Select a video to edit',
                    style: TextStyle(
                      fontSize: 20,
                      color: Colors.grey[400],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'MP4 format supported',
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (_isLoading)
                    const CircularProgressIndicator()
                  else
                    ElevatedButton.icon(
                      onPressed: _pickVideo,
                      icon: const Icon(Icons.add),
                      label: const Text('Pick Video'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 16,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  if (_errorMessage != null) ...[
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.symmetric(horizontal: 32),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ],
              ),
            )
          : Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.grey[900],
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Exported Videos (${_exportedVideos.length})',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          ElevatedButton.icon(
                            onPressed: _pickVideo,
                            icon: const Icon(Icons.add, size: 20),
                            label: const Text('New'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: _exportedVideos.length,
                    itemBuilder: (context, index) {
                      final file = _exportedVideos[index];
                      final fileName = path.basename(file.path);
                      final fileSize = file.statSync().size / 1024 / 1024;
                      final modifiedDate = file.statSync().modified;
                      
                      return Card(
                        color: Colors.grey[850],
                        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                        child: ListTile(
                          leading: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.blue.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.video_file,
                              color: Colors.blue,
                              size: 28,
                            ),
                          ),
                          title: Text(
                            fileName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${fileSize.toStringAsFixed(2)} MB • ${_formatDate(modifiedDate)}',
                            style: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 12,
                            ),
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.more_vert, color: Colors.white),
                            onPressed: () => _showVideoOptions(file),
                          ),
                          onTap: () => OpenFilex.open(file.path),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
  
  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) {
      if (difference.inHours == 0) {
        if (difference.inMinutes == 0) {
          return 'Just now';
        }
        return '${difference.inMinutes}m ago';
      }
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}

class _VideoOptionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _VideoOptionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color ?? Colors.blue, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color ?? Colors.white,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}