class VideoSegment {
  final Duration start;
  final Duration end;
  final bool isDeleted;
  final int index;

  VideoSegment({
    required this.start,
    required this.end,
    this.isDeleted = false,
    required this.index,
  });

  Duration get duration => end - start;

  VideoSegment copyWith({
    Duration? start,
    Duration? end,
    bool? isDeleted,
    int? index,
  }) {
    return VideoSegment(
      start: start ?? this.start,
      end: end ?? this.end,
      isDeleted: isDeleted ?? this.isDeleted,
      index: index ?? this.index,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'start': start.inMilliseconds,
      'end': end.inMilliseconds,
      'isDeleted': isDeleted,
      'index': index,
    };
  }

  factory VideoSegment.fromJson(Map<String, dynamic> json) {
    return VideoSegment(
      start: Duration(milliseconds: json['start']),
      end: Duration(milliseconds: json['end']),
      isDeleted: json['isDeleted'] ?? false,
      index: json['index'],
    );
  }

  @override
  String toString() {
    return 'VideoSegment(index: $index, start: ${start.inSeconds}s, end: ${end.inSeconds}s, deleted: $isDeleted)';
  }
}