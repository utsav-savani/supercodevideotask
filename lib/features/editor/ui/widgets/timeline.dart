import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_editor/video_editor.dart';
import '../../../../core/utils/time_format.dart';
import '../../logic/editor_notifier.dart';

class TimelineWidget extends StatefulWidget {
  final EditorNotifier editorNotifier;
  final File videoFile;
  final Duration videoDuration;
  final double height;

  const TimelineWidget({
    super.key,
    required this.editorNotifier,
    required this.videoFile,
    required this.videoDuration,
    this.height = 80,
  });

  @override
  State<TimelineWidget> createState() => _TimelineWidgetState();
}

class _TimelineWidgetState extends State<TimelineWidget> {
  late VideoEditorController _videoEditorController;
  double _timelineWidth = 0;

  @override
  void initState() {
    super.initState();
    _initializeVideoEditor();
  }

  Future<void> _initializeVideoEditor() async {
    _videoEditorController = VideoEditorController.file(
      widget.videoFile,
      maxDuration: widget.videoDuration,
    );
    await _videoEditorController.initialize();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _videoEditorController.dispose();
    super.dispose();
  }

  double _durationToPixels(Duration duration) {
    if (widget.videoDuration.inMilliseconds == 0) return 0;
    return (_timelineWidth * duration.inMilliseconds) / 
           widget.videoDuration.inMilliseconds;
  }

  Duration _pixelsToDuration(double pixels) {
    if (_timelineWidth == 0) return Duration.zero;
    final ratio = pixels / _timelineWidth;
    return Duration(
      milliseconds: (widget.videoDuration.inMilliseconds * ratio).round(),
    );
  }

  void _onTapTimeline(double localX) {
    final duration = _pixelsToDuration(localX);
    widget.editorNotifier.updatePlayheadPosition(duration);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height + 40,
      color: Colors.grey[900],
      child: Column(
        children: [
          Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  TimeFormatUtils.formatDuration(widget.editorNotifier.playheadPosition),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Text(
                  TimeFormatUtils.formatDuration(widget.videoDuration),
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                _timelineWidth = constraints.maxWidth;
                
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (details) => _onTapTimeline(details.localPosition.dx),
                  onHorizontalDragStart: (details) {
                    _onTapTimeline(details.localPosition.dx.clamp(0, _timelineWidth));
                  },
                  onHorizontalDragUpdate: (details) {
                    _onTapTimeline(details.localPosition.dx.clamp(0, _timelineWidth));
                  },
                  child: Stack(
                    children: [
                      if (_videoEditorController.initialized)
                        SizedBox(
                          height: widget.height,
                          child: TrimTimeline(
                            controller: _videoEditorController,
                            padding: EdgeInsets.zero,
                          ),
                        )
                      else
                        Container(
                          height: widget.height,
                          color: Colors.grey[800],
                        ),
                      
                      ...widget.editorNotifier.segments.map((segment) {
                        final startX = _durationToPixels(segment.start);
                        final width = _durationToPixels(segment.duration);
                        final isSelected = widget.editorNotifier.selectedSegmentIndex == 
                                          segment.index;
                        
                        return Positioned(
                          left: startX,
                          width: width,
                          height: widget.height,
                          child: Container(
                            decoration: BoxDecoration(
                              color: segment.isDeleted
                                  ? Colors.red.withValues(alpha: 0.4)
                                  : isSelected
                                      ? Colors.blue.withValues(alpha: 0.3)
                                      : Colors.transparent,
                              border: Border(
                                left: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  width: 1,
                                ),
                                right: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  width: 1,
                                ),
                              ),
                            ),
                            child: InkWell(
                              onTap: () {
                                widget.editorNotifier.selectSegment(segment.index);
                              },
                              child: segment.isDeleted
                                  ? Center(
                                      child: Icon(
                                        Icons.delete_outline,
                                        color: Colors.white.withValues(alpha: 0.7),
                                        size: 20,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }),
                      
                      Positioned(
                        left: _durationToPixels(widget.editorNotifier.playheadPosition) - 1,
                        width: 2,
                        height: widget.height,
                        child: Container(
                          color: Colors.white,
                          child: Column(
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}