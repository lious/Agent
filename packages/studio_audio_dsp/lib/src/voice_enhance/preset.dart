/// Official Increment 8.02 voice-enhance presets. These describe the
/// local runner's tone / denoise mix; the Dart library does not run
/// the model itself.
library;

/// One named local voice-enhance preset (播客口播 / 户外采访 / 强力降噪 / 轻度保真).
final class VoiceEnhancePreset {
  const VoiceEnhancePreset({
    required this.id,
    required this.label,
    required this.highpassHz,
    required this.denoiseMix,
    required this.presenceHz,
    required this.presenceGainDb,
    required this.presenceQ,
    required this.compressorThresholdDb,
    required this.compressorRatio,
    required this.compressorAttackMs,
    required this.compressorReleaseMs,
    required this.makeupDb,
    required this.limiterCeiling,
  }) : assert(highpassHz > 0),
       assert(denoiseMix >= 0 && denoiseMix <= 1),
       assert(presenceHz > 0),
       assert(presenceQ > 0),
       assert(compressorRatio >= 1),
       assert(compressorAttackMs > 0),
       assert(compressorReleaseMs > 0),
       assert(limiterCeiling > 0 && limiterCeiling <= 1);

  final String id;
  final String label;
  final double highpassHz;
  final double denoiseMix;
  final double presenceHz;
  final double presenceGainDb;
  final double presenceQ;
  final double compressorThresholdDb;
  final double compressorRatio;
  final double compressorAttackMs;
  final double compressorReleaseMs;
  final double makeupDb;
  final double limiterCeiling;

  static const podcast = VoiceEnhancePreset(
    id: 'podcast',
    label: '播客口播',
    highpassHz: 80,
    denoiseMix: 1.0,
    presenceHz: 3500,
    presenceGainDb: 2.0,
    presenceQ: 1.2,
    compressorThresholdDb: -18.0,
    compressorRatio: 2.5,
    compressorAttackMs: 8.0,
    compressorReleaseMs: 80.0,
    makeupDb: 2.0,
    limiterCeiling: 0.95,
  );

  static const outdoorInterview = VoiceEnhancePreset(
    id: 'outdoor_interview',
    label: '户外采访',
    highpassHz: 120,
    denoiseMix: 1.0,
    presenceHz: 3500,
    presenceGainDb: 1.5,
    presenceQ: 1.2,
    compressorThresholdDb: -16.0,
    compressorRatio: 3.0,
    compressorAttackMs: 6.0,
    compressorReleaseMs: 60.0,
    makeupDb: 3.0,
    limiterCeiling: 0.95,
  );

  static const strongDenoise = VoiceEnhancePreset(
    id: 'strong_denoise',
    label: '强力降噪',
    highpassHz: 150,
    denoiseMix: 1.0,
    presenceHz: 4000,
    presenceGainDb: 1.0,
    presenceQ: 1.0,
    compressorThresholdDb: -14.0,
    compressorRatio: 4.0,
    compressorAttackMs: 5.0,
    compressorReleaseMs: 50.0,
    makeupDb: 3.0,
    limiterCeiling: 0.95,
  );

  static const lightFidelity = VoiceEnhancePreset(
    id: 'light_fidelity',
    label: '轻度保真',
    highpassHz: 60,
    denoiseMix: 0.65,
    presenceHz: 3500,
    presenceGainDb: 0.8,
    presenceQ: 1.2,
    compressorThresholdDb: -20.0,
    compressorRatio: 1.5,
    compressorAttackMs: 12.0,
    compressorReleaseMs: 120.0,
    makeupDb: 1.0,
    limiterCeiling: 0.98,
  );

  static const List<VoiceEnhancePreset> catalog = [
    podcast,
    outdoorInterview,
    strongDenoise,
    lightFidelity,
  ];

  /// Looks up a catalog preset by stable id such as `podcast`.
  static VoiceEnhancePreset parse(String id) {
    for (final preset in catalog) {
      if (preset.id == id) return preset;
    }
    throw FormatException('Unknown voice enhance preset: $id');
  }

  static VoiceEnhancePreset? tryParse(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final preset in catalog) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'label': label,
        'highpassHz': highpassHz,
        'denoiseMix': denoiseMix,
        'presenceHz': presenceHz,
        'presenceGainDb': presenceGainDb,
        'presenceQ': presenceQ,
        'compressorThresholdDb': compressorThresholdDb,
        'compressorRatio': compressorRatio,
        'compressorAttackMs': compressorAttackMs,
        'compressorReleaseMs': compressorReleaseMs,
        'makeupDb': makeupDb,
        'limiterCeiling': limiterCeiling,
      };

  /// Accepts either a catalog id string or a JSON object with an `id` field.
  factory VoiceEnhancePreset.fromJson(Object? raw) {
    if (raw is String) return VoiceEnhancePreset.parse(raw);
    if (raw is Map) {
      final id = raw['id'] as String? ?? raw['preset'] as String?;
      if (id == null || id.isEmpty) {
        throw const FormatException('Voice enhance preset JSON is missing id');
      }
      return VoiceEnhancePreset.parse(id);
    }
    throw const FormatException('Voice enhance preset JSON is invalid');
  }
}
