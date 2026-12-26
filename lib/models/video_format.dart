import '../core/utils/formatters.dart';

/// Represents a single media stream/format provided by yt-dlp.
class VideoFormat {
  final String formatId;
  final String? extension;
  final int? width;
  final int? height;
  final double? fps;
  final String? videoCodec;
  final String? audioCodec;
  final int? fileSize;
  final String? formatNote;
  final String? resolution;
  final double? tbr;
  final String? protocol;

  const VideoFormat({
    required this.formatId,
    this.extension,
    this.width,
    this.height,
    this.fps,
    this.videoCodec,
    this.audioCodec,
    this.fileSize,
    this.formatNote,
    this.resolution,
    this.tbr,
    this.protocol,
  });

  /// Factory constructor to parse yt-dlp format JSON with resilient type conversion.
  factory VideoFormat.fromJson(Map<String, dynamic> json) {
    // Parse formatId safely
    final formatId = json['format_id']?.toString() ?? '';

    // File size can be given as 'filesize' or 'filesize_approx'
    final rawSize = json['filesize'] ?? json['filesize_approx'];
    int? fileSize;
    if (rawSize is num) {
      fileSize = rawSize.toInt();
    }

    // Width & Height
    final width = (json['width'] is num) ? (json['width'] as num).toInt() : null;
    final height = (json['height'] is num) ? (json['height'] as num).toInt() : null;

    // FPS
    final fps = (json['fps'] is num) ? (json['fps'] as num).toDouble() : null;

    // Total Bitrate
    final tbr = (json['tbr'] is num) ? (json['tbr'] as num).toDouble() : null;

    return VideoFormat(
      formatId: formatId,
      extension: json['ext'] as String?,
      width: width,
      height: height,
      fps: fps,
      videoCodec: json['vcodec'] as String?,
      audioCodec: json['acodec'] as String?,
      fileSize: fileSize,
      formatNote: json['format_note'] as String?,
      resolution: json['resolution'] as String?,
      tbr: tbr,
      protocol: json['protocol'] as String?,
    );
  }

  /// Whether this format contains a video track.
  bool get hasVideo => videoCodec != null && videoCodec != 'none';

  /// Whether this format contains an audio track.
  bool get hasAudio => audioCodec != null && audioCodec != 'none';

  /// Whether this stream is video-only (no audio).
  bool get isVideoOnly => hasVideo && !hasAudio;

  /// Whether this stream is audio-only (no video).
  bool get isAudioOnly => hasAudio && !hasVideo;

  /// Whether this format contains both video and audio tracks.
  bool get isCombined => hasVideo && hasAudio;

  /// Human-readable resolution label (e.g. "1080p", "720p", or "Audio only").
  String get resolutionLabel {
    if (height != null && height! > 0) {
      return '${height}p';
    }
    if (resolution != null && resolution!.isNotEmpty && resolution != 'none') {
      return resolution!;
    }
    if (isAudioOnly) {
      return 'Audio only';
    }
    return 'Unknown resolution';
  }

  /// Formatted file size string.
  String get formattedFileSize => Formatters.formatBytes(fileSize);

  /// Whether this format uses a universally supported H.264 video codec.
  bool get isH264 =>
      videoCodec != null &&
      (videoCodec!.toLowerCase().startsWith('avc1') ||
          videoCodec!.toLowerCase().startsWith('h264'));

  /// Whether this format uses a universally supported AAC audio codec.
  bool get isAac =>
      audioCodec != null &&
      (audioCodec!.toLowerCase().startsWith('mp4a') ||
          audioCodec!.toLowerCase().startsWith('aac'));

  /// Whether this format reports an exact byte size from the extractor.
  bool get hasExactSize => fileSize != null && fileSize! > 0;

  /// Whether this stream is delivered over HLS (`m3u8` / `m3u8_native`),
  /// whose `tbr` values are typically peak bandwidth rather than average bitrate.
  bool get isHls =>
      protocol != null && protocol!.toLowerCase().contains('m3u8');

  /// Returns exact [fileSize] when available, or estimates bytes from bitrate and [duration].
  int? estimatedSizeBytes(Duration? duration) {
    if (fileSize != null && fileSize! > 0) return fileSize;
    if (tbr != null && tbr! > 0 && duration != null && duration.inSeconds > 0) {
      return ((tbr! * 1000.0 / 8.0) * duration.inSeconds).round();
    }
    return null;
  }

  /// Whether [estimatedSizeBytes] relies on bitrate estimation rather than an exact byte count.
  bool isSizeApproximated(Duration? duration) {
    return (fileSize == null || fileSize! <= 0) &&
        estimatedSizeBytes(duration) != null;
  }

  @override
  String toString() =>
      'VideoFormat(id: $formatId, ext: $extension, res: $resolutionLabel, vcodec: $videoCodec, acodec: $audioCodec, size: $formattedFileSize)';
}
