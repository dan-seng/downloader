import '../core/utils/formatters.dart';
import 'video_format.dart';
import 'video_info.dart';

/// Represents a simplified, user-friendly download quality and format option.
class QualityOption {
  final String id;
  final String label;
  final String extension;
  final int? height;
  final bool isAudioOnly;
  final String formatSpecifier;
  final int? estimatedBytes;
  final bool isSizeEstimated;

  const QualityOption({
    required this.id,
    required this.label,
    required this.extension,
    this.height,
    this.isAudioOnly = false,
    required this.formatSpecifier,
    this.estimatedBytes,
    this.isSizeEstimated = false,
  });

  String get formattedSize {
    if (estimatedBytes == null || estimatedBytes! <= 0) return '';
    final formatted = Formatters.formatBytes(estimatedBytes);
    return isSizeEstimated ? '~$formatted' : formatted;
  }

  /// Derives user-friendly quality choices from a [VideoInfo] payload.
  static List<QualityOption> fromVideoInfo(VideoInfo videoInfo) {
    final options = <QualityOption>[];
    final duration = videoInfo.duration;

    // Collect available video heights
    final heights = <int>{};
    for (final f in videoInfo.formats) {
      if (f.height != null && f.height! > 0) {
        heights.add(f.height!);
      }
    }

    final sortedHeights = heights.toList()..sort((a, b) => b.compareTo(a));

    VideoFormat? pickBestAudio() {
      final candidates = videoInfo.formats.where((f) => f.isAudioOnly).toList();
      if (candidates.isEmpty) return null;

      // Prefer AAC/M4A (matches MP4 merge & yt-dlp selection), exact-size non-HLS streams,
      // then highest known size/bitrate.
      candidates.sort((a, b) {
        final aAac = a.isAac || a.extension == 'm4a' ? 1 : 0;
        final bAac = b.isAac || b.extension == 'm4a' ? 1 : 0;
        if (aAac != bAac) return bAac.compareTo(aAac);

        final aExact = a.hasExactSize ? 1 : 0;
        final bExact = b.hasExactSize ? 1 : 0;
        if (aExact != bExact) return bExact.compareTo(aExact);

        final aNonHls = a.isHls ? 0 : 1;
        final bNonHls = b.isHls ? 0 : 1;
        if (aNonHls != bNonHls) return bNonHls.compareTo(aNonHls);

        final aSize = a.estimatedSizeBytes(duration) ?? 0;
        final bSize = b.estimatedSizeBytes(duration) ?? 0;
        if (aSize != bSize) return bSize.compareTo(aSize);

        return (b.tbr ?? 0).compareTo(a.tbr ?? 0);
      });
      return candidates.first;
    }

    VideoFormat? pickBestVideo(int targetHeight) {
      final candidates = videoInfo.formats
          .where((f) =>
              f.hasVideo &&
              f.height != null &&
              (f.height == targetHeight || (f.height! - targetHeight).abs() <= 16))
          .toList();
      if (candidates.isEmpty) return null;

      // Prefer H.264/MP4 streams with exact byte sizes over HLS (`m3u8_native`)
      // streams whose `tbr` reflects peak bandwidth instead of average bitrate.
      candidates.sort((a, b) {
        final aH264 = a.isH264 ? 1 : 0;
        final bH264 = b.isH264 ? 1 : 0;
        if (aH264 != bH264) return bH264.compareTo(aH264);

        final aMp4 = a.extension == 'mp4' ? 1 : 0;
        final bMp4 = b.extension == 'mp4' ? 1 : 0;
        if (aMp4 != bMp4) return bMp4.compareTo(aMp4);

        final aExact = a.hasExactSize ? 1 : 0;
        final bExact = b.hasExactSize ? 1 : 0;
        if (aExact != bExact) return bExact.compareTo(aExact);

        final aNonHls = a.isHls ? 0 : 1;
        final bNonHls = b.isHls ? 0 : 1;
        if (aNonHls != bNonHls) return bNonHls.compareTo(aNonHls);

        final aSize = a.estimatedSizeBytes(duration) ?? 0;
        final bSize = b.estimatedSizeBytes(duration) ?? 0;
        if (aSize != bSize) return bSize.compareTo(aSize);

        return (b.tbr ?? 0).compareTo(a.tbr ?? 0);
      });
      return candidates.first;
    }

    final bestAudio = pickBestAudio();

    // Helper to calculate estimated bytes and accuracy flag for a resolution.
    (int?, bool) estimateForHeight(int targetHeight) {
      final vFormat = pickBestVideo(targetHeight);
      if (vFormat == null) return (null, false);

      final vSize = vFormat.estimatedSizeBytes(duration);
      final vApprox = vFormat.isSizeApproximated(duration);

      // Combined stream already includes audio — do not double-count.
      if (vFormat.isCombined) {
        return (vSize, vApprox);
      }

      final aSize = bestAudio?.estimatedSizeBytes(duration);
      final aApprox = bestAudio?.isSizeApproximated(duration) ?? false;

      if (vSize != null && aSize != null) {
        return (vSize + aSize, vApprox || aApprox);
      } else if (vSize != null) {
        return (vSize, true);
      }
      return (null, false);
    }

    final maxHeight = sortedHeights.isNotEmpty ? sortedHeights.first : null;
    final bestSize = maxHeight != null ? estimateForHeight(maxHeight) : (null, false);
    final bestLabel = maxHeight != null
        ? 'Best Quality (${maxHeight}p)'
        : 'Best Available Quality';

    // Best Video + Audio option — prefer universal H.264/AAC for OS thumbnail compatibility.
    options.add(
      QualityOption(
        id: 'best',
        label: bestLabel,
        extension: 'mp4',
        height: maxHeight,
        formatSpecifier:
            'bv*[vcodec^=avc1]+ba[acodec^=mp4a]/bv*[ext=mp4]+ba[ext=m4a]/bv*+ba/b',
        estimatedBytes: bestSize.$1,
        isSizeEstimated: bestSize.$2,
      ),
    );

    // Dynamically generate quality options for all stream resolutions present in the video
    String getResolutionName(int height) {
      switch (height) {
        case 4320:
          return '8K (4320p)';
        case 2160:
          return '4K (2160p)';
        case 1440:
          return '2K (1440p)';
        case 1080:
          return 'Full HD (1080p)';
        case 720:
          return 'HD (720p)';
        case 480:
          return 'SD (480p)';
        case 360:
          return '360p';
        default:
          return '${height}p';
      }
    }

    for (final targetHeight in sortedHeights) {
      final name = getResolutionName(targetHeight);
      final sizeInfo = estimateForHeight(targetHeight);
      options.add(
        QualityOption(
          id: '${targetHeight}p',
          label: '$name — MP4',
          extension: 'mp4',
          height: targetHeight,
          formatSpecifier:
              'bv*[height=$targetHeight][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height=$targetHeight][ext=mp4]+ba[ext=m4a]/bv*[height=$targetHeight]+ba/b[height=$targetHeight]/bv*[height<=$targetHeight][vcodec^=avc1]+ba[acodec^=mp4a]/bv*[height<=$targetHeight]+ba/b[height<=$targetHeight]',
          estimatedBytes: sizeInfo.$1,
          isSizeEstimated: sizeInfo.$2,
        ),
      );
    }

    // Audio-only option
    final audioBytes = bestAudio?.estimatedSizeBytes(duration);
    final audioApprox = bestAudio?.isSizeApproximated(duration) ?? false;

    options.add(
      QualityOption(
        id: 'audio_best',
        label: 'Audio Only — MP3',
        extension: 'mp3',
        isAudioOnly: true,
        formatSpecifier: 'ba/b',
        estimatedBytes: audioBytes,
        isSizeEstimated: audioApprox,
      ),
    );

    return options;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QualityOption &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'QualityOption($label)';
}
