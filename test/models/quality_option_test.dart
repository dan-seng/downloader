import 'package:flutter_test/flutter_test.dart';
import 'package:video_downloader/models/quality_option.dart';
import 'package:video_downloader/models/video_format.dart';
import 'package:video_downloader/models/video_info.dart';

void main() {
  group('QualityOption', () {
    test('generates expected presets from high-res video formats', () {
      const video = VideoInfo(
        id: 'test-1',
        title: '4K Test',
        formats: [
          VideoFormat(formatId: '1', height: 2160, videoCodec: 'vp9'),
          VideoFormat(formatId: '2', height: 1080, videoCodec: 'h264'),
          VideoFormat(formatId: '3', height: 720, videoCodec: 'h264'),
          VideoFormat(formatId: '4', height: 480, videoCodec: 'h264'),
          VideoFormat(formatId: '5', audioCodec: 'aac'),
        ],
      );

      final options = QualityOption.fromVideoInfo(video);

      expect(options.any((o) => o.id == 'best'), isTrue);
      expect(options.any((o) => o.id == '2160p'), isTrue);
      expect(options.any((o) => o.id == '1080p'), isTrue);
      expect(options.any((o) => o.id == '720p'), isTrue);
      expect(options.any((o) => o.id == '480p'), isTrue);
      expect(options.any((o) => o.id == 'audio_best'), isTrue);
    });

    test('generates only achievable resolutions for low-res video', () {
      const video = VideoInfo(
        id: 'test-2',
        title: 'SD Test',
        formats: [
          VideoFormat(formatId: '1', height: 480, videoCodec: 'h264'),
          VideoFormat(formatId: '2', height: 360, videoCodec: 'h264'),
        ],
      );

      final options = QualityOption.fromVideoInfo(video);

      expect(options.any((o) => o.id == '1080p'), isFalse);
      expect(options.any((o) => o.id == '720p'), isFalse);
      expect(options.any((o) => o.id == '480p'), isTrue);
      expect(options.any((o) => o.id == '360p'), isTrue);
    });

    test('strict format specifier targets exact resolution without falling back to /best', () {
      const video = VideoInfo(
        id: 'test-3',
        title: 'HD Test',
        formats: [
          VideoFormat(formatId: '1', height: 1080, videoCodec: 'h264'),
          VideoFormat(formatId: '2', height: 720, videoCodec: 'h264'),
        ],
      );

      final options = QualityOption.fromVideoInfo(video);
      final option720 = options.firstWhere((o) => o.id == '720p');

      expect(option720.formatSpecifier.contains('/best'), isFalse);
      expect(option720.formatSpecifier, contains('height=720'));
      expect(option720.formatSpecifier, contains('height<=720'));
    });

    test('calculates estimated bytes when video and audio sizes are present', () {
      const video = VideoInfo(
        id: 'test-4',
        title: 'Size Test',
        formats: [
          VideoFormat(
            formatId: '1',
            height: 1080,
            videoCodec: 'h264',
            fileSize: 40000000,
          ),
          VideoFormat(
            formatId: '2',
            audioCodec: 'aac',
            fileSize: 5000000,
          ),
        ],
      );

      final options = QualityOption.fromVideoInfo(video);
      final option1080 = options.firstWhere((o) => o.id == '1080p');

      expect(option1080.estimatedBytes, equals(45000000));
      expect(option1080.isSizeEstimated, isFalse);
      expect(option1080.formattedSize, isNotEmpty);
      expect(option1080.formattedSize.startsWith('~'), isFalse);
    });

    test('estimates size from bitrate and duration when fileSize is missing', () {
      const video = VideoInfo(
        id: 'test-5',
        title: 'Bitrate Estimate Test',
        duration: Duration(seconds: 100),
        formats: [
          VideoFormat(
            formatId: '137',
            extension: 'mp4',
            height: 1080,
            videoCodec: 'avc1.640028',
            tbr: 2000.0, // 2000 kbps * 100s / 8 = 25,000,000 B
          ),
          VideoFormat(
            formatId: '140',
            extension: 'm4a',
            audioCodec: 'mp4a.40.2',
            tbr: 128.0, // 128 kbps * 100s / 8 = 1,600,000 B
          ),
        ],
      );

      final options = QualityOption.fromVideoInfo(video);
      final option1080 = options.firstWhere((o) => o.id == '1080p');
      final audio = options.firstWhere((o) => o.id == 'audio_best');

      expect(option1080.estimatedBytes, equals(26600000));
      expect(option1080.isSizeEstimated, isTrue);
      expect(option1080.formattedSize, startsWith('~'));
      expect(audio.estimatedBytes, equals(1600000));
      expect(audio.isSizeEstimated, isTrue);
    });

    test('prefers H.264/AAC in MP4 format specifier and avoids double-counting combined streams', () {
      const video = VideoInfo(
        id: 'test-6',
        title: 'Codec Preference Test',
        formats: [
          VideoFormat(
            formatId: '399',
            extension: 'mp4',
            height: 1080,
            videoCodec: 'av01.0.08M.08',
            fileSize: 15000000,
          ),
          VideoFormat(
            formatId: '22',
            extension: 'mp4',
            height: 720,
            videoCodec: 'avc1.64001F',
            audioCodec: 'mp4a.40.2',
            fileSize: 20000000,
          ),
          VideoFormat(
            formatId: '140',
            extension: 'm4a',
            audioCodec: 'mp4a.40.2',
            fileSize: 3000000,
          ),
        ],
      );

      final options = QualityOption.fromVideoInfo(video);
      final best = options.firstWhere((o) => o.id == 'best');
      final option720 = options.firstWhere((o) => o.id == '720p');

      expect(best.formatSpecifier, contains('vcodec^=avc1'));
      expect(best.formatSpecifier, contains('acodec^=mp4a'));
      expect(option720.formatSpecifier, contains('vcodec^=avc1'));
      // Combined 720p stream already includes audio, so size must not add audioFormat.
      expect(option720.estimatedBytes, equals(20000000));
    });

    test('prefers exact HTTPS stream size over inflated HLS m3u8_native peak bitrate', () {
      const video = VideoInfo(
        id: 'fi7wfk-3LAc',
        title: 'HLS vs HTTPS Size Test',
        duration: Duration(seconds: 277),
        formats: [
          // HLS peak-bitrate stream with no filesize (previously caused ~51.3 MB estimate).
          VideoFormat(
            formatId: '232',
            extension: 'mp4',
            height: 720,
            videoCodec: 'avc1.4D401F',
            protocol: 'm3u8_native',
            tbr: 1423.487,
          ),
          // Actual HTTPS DASH stream downloaded by yt-dlp.
          VideoFormat(
            formatId: '136',
            extension: 'mp4',
            height: 720,
            videoCodec: 'avc1.4D401F',
            protocol: 'https',
            tbr: 798.875,
            fileSize: 27673049,
          ),
          VideoFormat(
            formatId: '140',
            extension: 'm4a',
            audioCodec: 'mp4a.40.2',
            protocol: 'https',
            tbr: 129.503,
            fileSize: 4486912,
          ),
        ],
      );

      final options = QualityOption.fromVideoInfo(video);
      final option720 = options.firstWhere((o) => o.id == '720p');

      expect(option720.estimatedBytes, equals(27673049 + 4486912));
      expect(option720.isSizeEstimated, isFalse);
      expect(option720.formattedSize, equals('30.7 MB'));
    });
  });
}
