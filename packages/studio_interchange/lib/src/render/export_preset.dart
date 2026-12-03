/// Built-in export presets for the render queue.
/// Web-safe: this library does not import the dart IO library.
library;

enum ExportPresetId { h264, prores, webm, audioOnly }

/// Structured export parameters (codec / container / bitrate / audio-only).
final class ExportPreset {
  const ExportPreset({
    required this.id,
    required this.name,
    required this.container,
    required this.audioCodec,
    required this.isAudioOnly,
    this.videoCodec,
    this.videoBitrateKbps,
    this.audioBitrateKbps,
    this.quality,
  });

  final ExportPresetId id;
  final String name;
  final String container;
  final String? videoCodec;
  final String audioCodec;
  final int? videoBitrateKbps;
  final int? audioBitrateKbps;
  final String? quality;
  final bool isAudioOnly;

  static const h264 = ExportPreset(
    id: ExportPresetId.h264,
    name: 'H.264',
    container: 'mp4',
    videoCodec: 'h264',
    audioCodec: 'aac',
    videoBitrateKbps: 12000,
    audioBitrateKbps: 320,
    quality: 'high',
    isAudioOnly: false,
  );

  static const prores = ExportPreset(
    id: ExportPresetId.prores,
    name: 'ProRes',
    container: 'mov',
    videoCodec: 'prores',
    audioCodec: 'pcm_s24le',
    quality: 'ap4h',
    isAudioOnly: false,
  );

  static const webm = ExportPreset(
    id: ExportPresetId.webm,
    name: 'WebM',
    container: 'webm',
    videoCodec: 'vp9',
    audioCodec: 'opus',
    videoBitrateKbps: 8000,
    audioBitrateKbps: 160,
    quality: 'good',
    isAudioOnly: false,
  );

  static const audioOnly = ExportPreset(
    id: ExportPresetId.audioOnly,
    name: 'Audio-only',
    container: 'm4a',
    videoCodec: null,
    audioCodec: 'aac',
    audioBitrateKbps: 256,
    quality: 'high',
    isAudioOnly: true,
  );

  static const List<ExportPreset> builtins = [h264, prores, webm, audioOnly];

  static ExportPreset byId(ExportPresetId id) {
    return builtins.firstWhere((preset) => preset.id == id);
  }

  Map<String, String> get fingerprintFields => {
        'id': id.name,
        'container': container,
        'videoCodec': ?videoCodec,
        'audioCodec': audioCodec,
        'videoBitrateKbps': ?videoBitrateKbps?.toString(),
        'audioBitrateKbps': ?audioBitrateKbps?.toString(),
        'quality': ?quality,
        'audioOnly': '$isAudioOnly',
      };

  @override
  bool operator ==(Object other) =>
      other is ExportPreset &&
      other.id == id &&
      other.name == name &&
      other.container == container &&
      other.videoCodec == videoCodec &&
      other.audioCodec == audioCodec &&
      other.videoBitrateKbps == videoBitrateKbps &&
      other.audioBitrateKbps == audioBitrateKbps &&
      other.quality == quality &&
      other.isAudioOnly == isAudioOnly;

  @override
  int get hashCode => Object.hash(
        id,
        name,
        container,
        videoCodec,
        audioCodec,
        videoBitrateKbps,
        audioBitrateKbps,
        quality,
        isAudioOnly,
      );
}
