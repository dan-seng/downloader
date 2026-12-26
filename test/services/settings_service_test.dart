import 'dart:io' as io;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_downloader/models/audio_config.dart';
import 'package:video_downloader/models/speed_limit.dart';
import 'package:video_downloader/services/settings_service.dart';

void main() {
  late io.Directory tempDir;
  late SettingsService service;

  setUp(() async {
    tempDir = await io.Directory.systemTemp.createTemp('vinx_settings_test_');
    service = SettingsService(customStoragePath: '${tempDir.path}/settings.json');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  test('returns defaults when settings file does not exist', () async {
    final settings = await service.load();
    expect(settings.themeMode, ThemeMode.system);
    expect(settings.downloadDirectory, isNull);
    expect(settings.notificationsEnabled, isTrue);
    expect(settings.audioFormat, AudioFormat.mp3);
    expect(settings.audioBitrate, AudioBitrate.kbps320);
    expect(settings.speedLimit, SpeedLimit.unlimited);
  });

  test('persists and restores updated settings', () async {
    const updated = AppSettings(
      themeMode: ThemeMode.dark,
      downloadDirectory: '/tmp/vinx_media',
      notificationsEnabled: false,
      audioFormat: AudioFormat.flac,
      audioBitrate: AudioBitrate.vbr,
      embedThumbnail: false,
      embedMetadata: true,
      speedLimit: SpeedLimit.mbps10,
    );

    await service.save(updated);
    final loaded = await service.load();

    expect(loaded.themeMode, ThemeMode.dark);
    expect(loaded.downloadDirectory, '/tmp/vinx_media');
    expect(loaded.notificationsEnabled, isFalse);
    expect(loaded.audioFormat, AudioFormat.flac);
    expect(loaded.audioBitrate, AudioBitrate.vbr);
    expect(loaded.embedThumbnail, isFalse);
    expect(loaded.embedMetadata, isTrue);
    expect(loaded.speedLimit, SpeedLimit.mbps10);
  });
}
