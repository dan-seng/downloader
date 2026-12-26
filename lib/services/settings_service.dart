import 'dart:convert';
import 'dart:io' as io;
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart' as pp;
import '../models/audio_config.dart';
import '../models/speed_limit.dart';

/// Persisted user preferences across app restarts.
class AppSettings {
  final ThemeMode themeMode;
  final String? downloadDirectory;
  final bool notificationsEnabled;
  final AudioFormat audioFormat;
  final AudioBitrate audioBitrate;
  final bool embedThumbnail;
  final bool embedMetadata;
  final SpeedLimit speedLimit;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.downloadDirectory,
    this.notificationsEnabled = true,
    this.audioFormat = AudioFormat.mp3,
    this.audioBitrate = AudioBitrate.kbps320,
    this.embedThumbnail = true,
    this.embedMetadata = true,
    this.speedLimit = SpeedLimit.unlimited,
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? downloadDirectory,
    bool? notificationsEnabled,
    AudioFormat? audioFormat,
    AudioBitrate? audioBitrate,
    bool? embedThumbnail,
    bool? embedMetadata,
    SpeedLimit? speedLimit,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      downloadDirectory: downloadDirectory ?? this.downloadDirectory,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      audioFormat: audioFormat ?? this.audioFormat,
      audioBitrate: audioBitrate ?? this.audioBitrate,
      embedThumbnail: embedThumbnail ?? this.embedThumbnail,
      embedMetadata: embedMetadata ?? this.embedMetadata,
      speedLimit: speedLimit ?? this.speedLimit,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        if (downloadDirectory != null && downloadDirectory!.isNotEmpty)
          'downloadDirectory': downloadDirectory,
        'notificationsEnabled': notificationsEnabled,
        'audioFormat': audioFormat.id,
        'audioBitrate': audioBitrate.id,
        'embedThumbnail': embedThumbnail,
        'embedMetadata': embedMetadata,
        'speedLimit': speedLimit.name,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final themeStr = json['themeMode'] as String?;
    final themeMode = ThemeMode.values.firstWhere(
      (m) => m.name == themeStr,
      orElse: () => ThemeMode.system,
    );

    final formatStr = json['audioFormat'] as String?;
    final audioFormat = AudioFormat.values.firstWhere(
      (f) => f.id == formatStr,
      orElse: () => AudioFormat.mp3,
    );

    final bitrateStr = json['audioBitrate'] as String?;
    final audioBitrate = AudioBitrate.values.firstWhere(
      (b) => b.id == bitrateStr,
      orElse: () => AudioBitrate.kbps320,
    );

    final speedStr = json['speedLimit'] as String?;
    final speedLimit = SpeedLimit.values.firstWhere(
      (s) => s.name == speedStr,
      orElse: () => SpeedLimit.unlimited,
    );

    return AppSettings(
      themeMode: themeMode,
      downloadDirectory: json['downloadDirectory'] as String?,
      notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      audioFormat: audioFormat,
      audioBitrate: audioBitrate,
      embedThumbnail: json['embedThumbnail'] as bool? ?? true,
      embedMetadata: json['embedMetadata'] as bool? ?? true,
      speedLimit: speedLimit,
    );
  }
}

/// Service persisting lightweight JSON user preferences locally.
class SettingsService {
  final String? customStoragePath;

  const SettingsService({this.customStoragePath});

  Future<String> getStorageFilePath() async {
    final custom = customStoragePath;
    if (custom != null && custom.isNotEmpty) {
      return custom;
    }

    if (io.Platform.isAndroid) {
      try {
        final supportDir = await pp.getApplicationSupportDirectory();
        if (!supportDir.existsSync()) {
          supportDir.createSync(recursive: true);
        }
        return '${supportDir.path}/settings.json';
      } catch (_) {
        final docsDir = await pp.getApplicationDocumentsDirectory();
        if (!docsDir.existsSync()) {
          docsDir.createSync(recursive: true);
        }
        return '${docsDir.path}/settings.json';
      }
    }

    final home = io.Platform.environment['HOME'] ??
        io.Platform.environment['USERPROFILE'] ??
        io.Directory.current.path;
    final dir = io.Directory('$home/.vinx');
    if (!dir.existsSync()) {
      try {
        dir.createSync(recursive: true);
      } catch (_) {
        return '$home/.vinx_settings.json';
      }
    }
    return '${dir.path}/settings.json';
  }

  Future<AppSettings> load() async {
    try {
      final file = io.File(await getStorageFilePath());
      if (!file.existsSync()) return const AppSettings();
      final content = await file.readAsString();
      if (content.trim().isEmpty) return const AppSettings();
      final decoded = jsonDecode(content);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
    } catch (_) {
      // Non-fatal: fall back to default settings
    }
    return const AppSettings();
  }

  Future<void> save(AppSettings settings) async {
    try {
      final file = io.File(await getStorageFilePath());
      if (!file.parent.existsSync()) {
        file.parent.createSync(recursive: true);
      }
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert(settings.toJson()),
      );
    } catch (_) {
      // Non-fatal persistence failure
    }
  }
}
