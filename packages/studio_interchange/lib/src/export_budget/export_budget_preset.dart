/// Built-in and custom export volume / quality budget presets.
/// Web-safe: this library does not import the dart IO library.
library;

import 'export_budget_json.dart';
import 'export_budget_types.dart';
import 'export_budget_validate.dart';

/// A platform or delivery-volume cap that drives bitrate planning.
final class ExportBudgetPreset {
  factory ExportBudgetPreset({
    required String presetId,
    required String displayName,
    required ExportContainerFormat container,
    required ExportVideoCodec defaultCodec,
    required double maxFileSizeMb,
    required int audioBitrateKbps,
    required double minAcceptableBpp,
    required int maxWidth,
    required int maxHeight,
    required double maxFps,
    required double muxingOverheadRatio,
    int? minAudioBitrateKbps,
    List<ExportVideoCodec>? compatibleCodecs,
  }) {
    final id = requireNonEmptyString(presetId, 'presetId');
    final name = requireNonEmptyString(displayName, 'displayName');
    final maxMb = requirePositiveFinite(maxFileSizeMb, 'maxFileSizeMb');
    final audioKbps = requireIntArg(
      audioBitrateKbps,
      'audioBitrateKbps',
      min: 1,
    );
    final minAudio = requireIntArg(
      minAudioBitrateKbps ?? audioKbps,
      'minAudioBitrateKbps',
      min: 1,
    );
    if (minAudio > audioKbps) {
      throw ArgumentError.value(
        minAudioBitrateKbps,
        'minAudioBitrateKbps',
        'must be <= audioBitrateKbps ($audioKbps)',
      );
    }
    final minBpp = requirePositiveFinite(minAcceptableBpp, 'minAcceptableBpp');
    final width = requireIntArg(maxWidth, 'maxWidth', min: 2);
    final height = requireIntArg(maxHeight, 'maxHeight', min: 2);
    final fps = requirePositiveFinite(maxFps, 'maxFps');
    final overhead = canonicalizeFinite(
      muxingOverheadRatio,
      'muxingOverheadRatio',
    );
    if (overhead < 0.0 || overhead >= 1.0) {
      throw ArgumentError.value(
        muxingOverheadRatio,
        'muxingOverheadRatio',
        'must be in the range 0.0..<(1.0)',
      );
    }
    final codecs = _normalizeCompatibleCodecs(
      compatibleCodecs ?? [defaultCodec],
      defaultCodec,
    );
    return ExportBudgetPreset._(
      presetId: id,
      displayName: name,
      container: container,
      defaultCodec: defaultCodec,
      maxFileSizeMb: maxMb,
      audioBitrateKbps: audioKbps,
      minAudioBitrateKbps: minAudio,
      minAcceptableBpp: minBpp,
      maxWidth: width,
      maxHeight: height,
      maxFps: fps,
      muxingOverheadRatio: overhead,
      compatibleCodecs: codecs,
    );
  }

  const ExportBudgetPreset._({
    required this.presetId,
    required this.displayName,
    required this.container,
    required this.defaultCodec,
    required this.maxFileSizeMb,
    required this.audioBitrateKbps,
    required this.minAudioBitrateKbps,
    required this.minAcceptableBpp,
    required this.maxWidth,
    required this.maxHeight,
    required this.maxFps,
    required this.muxingOverheadRatio,
    required this.compatibleCodecs,
  });

  final String presetId;
  final String displayName;
  final ExportContainerFormat container;
  final ExportVideoCodec defaultCodec;

  /// Target file-size cap in mebibytes (1024 * 1024 bytes).
  final double maxFileSizeMb;
  final int audioBitrateKbps;

  /// Floor used when the planner must shed audio bitrate to leave room
  /// for video under a tight cap.
  final int minAudioBitrateKbps;
  final double minAcceptableBpp;
  final int maxWidth;
  final int maxHeight;
  final double maxFps;

  /// Container muxing overhead as a fraction of elementary-stream bytes.
  final double muxingOverheadRatio;

  /// Codecs the planner compares by default for this preset, in
  /// canonical family order.
  final List<ExportVideoCodec> compatibleCodecs;

  /// Discord nitro-style 25 MB upload cap, 1080p60 H.264 in MP4.
  static final discord25Mb = ExportBudgetPreset(
    presetId: 'discord_25mb',
    displayName: 'Discord 25 MB',
    container: ExportContainerFormat.mp4,
    defaultCodec: ExportVideoCodec.h264,
    maxFileSizeMb: 25,
    audioBitrateKbps: 128,
    minAudioBitrateKbps: 96,
    minAcceptableBpp: 0.070,
    maxWidth: 1920,
    maxHeight: 1080,
    maxFps: 60,
    muxingOverheadRatio: 0.018,
    compatibleCodecs: const [
      ExportVideoCodec.h264,
      ExportVideoCodec.h265,
      ExportVideoCodec.av1,
    ],
  );

  /// Conservative email / file-share cap, 1080p30 H.264 in MP4.
  static final email50Mb = ExportBudgetPreset(
    presetId: 'email_50mb',
    displayName: 'Email 50 MB',
    container: ExportContainerFormat.mp4,
    defaultCodec: ExportVideoCodec.h264,
    maxFileSizeMb: 50,
    audioBitrateKbps: 128,
    minAudioBitrateKbps: 96,
    minAcceptableBpp: 0.080,
    maxWidth: 1920,
    maxHeight: 1080,
    maxFps: 30,
    muxingOverheadRatio: 0.018,
    compatibleCodecs: const [
      ExportVideoCodec.h264,
      ExportVideoCodec.h265,
      ExportVideoCodec.av1,
    ],
  );

  /// TikTok vertical 1080x1920 delivery with a 287 MB platform cap.
  static final tiktokVertical1080p = ExportBudgetPreset(
    presetId: 'tiktok_vertical_1080p',
    displayName: 'TikTok Vertical 1080p',
    container: ExportContainerFormat.mp4,
    defaultCodec: ExportVideoCodec.h264,
    maxFileSizeMb: 287,
    audioBitrateKbps: 192,
    minAudioBitrateKbps: 128,
    minAcceptableBpp: 0.100,
    maxWidth: 1080,
    maxHeight: 1920,
    maxFps: 60,
    muxingOverheadRatio: 0.018,
    compatibleCodecs: const [ExportVideoCodec.h264, ExportVideoCodec.h265],
  );

  /// YouTube 4K HDR delivery with a generous 2048 MB planning budget.
  static final youtube4kHdr = ExportBudgetPreset(
    presetId: 'youtube_4k_hdr',
    displayName: 'YouTube 4K HDR',
    container: ExportContainerFormat.mp4,
    defaultCodec: ExportVideoCodec.h265,
    maxFileSizeMb: 2048,
    audioBitrateKbps: 256,
    minAudioBitrateKbps: 192,
    minAcceptableBpp: 0.120,
    maxWidth: 3840,
    maxHeight: 2160,
    maxFps: 60,
    muxingOverheadRatio: 0.018,
    compatibleCodecs: const [
      ExportVideoCodec.h264,
      ExportVideoCodec.h265,
      ExportVideoCodec.av1,
    ],
  );

  /// High-quality ProRes 422 mezzanine archive in MOV.
  static final archiveMasterProres = ExportBudgetPreset(
    presetId: 'archive_master_prores',
    displayName: 'Archive Master ProRes',
    container: ExportContainerFormat.mov,
    defaultCodec: ExportVideoCodec.prores,
    maxFileSizeMb: 65536,
    audioBitrateKbps: 1536,
    minAudioBitrateKbps: 1536,
    minAcceptableBpp: 1.800,
    maxWidth: 3840,
    maxHeight: 2160,
    maxFps: 60,
    muxingOverheadRatio: 0.015,
    compatibleCodecs: const [ExportVideoCodec.prores],
  );

  /// All built-in presets, in a stable declaration order.
  static final List<ExportBudgetPreset> builtInPresets = List.unmodifiable([
    discord25Mb,
    email50Mb,
    tiktokVertical1080p,
    youtube4kHdr,
    archiveMasterProres,
  ]);

  /// Look up a built-in preset by [presetId].
  static ExportBudgetPreset byId(String presetId) {
    final id = requireNonEmptyString(presetId, 'presetId');
    for (final preset in builtInPresets) {
      if (preset.presetId == id) {
        return preset;
      }
    }
    throw ArgumentError.value(
      presetId,
      'presetId',
      'unknown built-in export budget preset',
    );
  }

  factory ExportBudgetPreset.fromJson(Object? json, {String path = 'preset'}) {
    final map = asJsonMap(json, path);
    return ExportBudgetPreset(
      presetId: requireJsonString(map['presetId'], '$path.presetId'),
      displayName: requireJsonString(map['displayName'], '$path.displayName'),
      container: ExportContainerFormat.fromJson(
        map['container'],
        path: '$path.container',
      ),
      defaultCodec: ExportVideoCodec.fromJson(
        map['defaultCodec'],
        path: '$path.defaultCodec',
      ),
      maxFileSizeMb: requireJsonPositiveFinite(
        map['maxFileSizeMb'],
        '$path.maxFileSizeMb',
      ),
      audioBitrateKbps: requireJsonInt(
        map['audioBitrateKbps'],
        '$path.audioBitrateKbps',
        min: 1,
      ),
      minAudioBitrateKbps: requireJsonInt(
        map['minAudioBitrateKbps'],
        '$path.minAudioBitrateKbps',
        min: 1,
      ),
      minAcceptableBpp: requireJsonPositiveFinite(
        map['minAcceptableBpp'],
        '$path.minAcceptableBpp',
      ),
      maxWidth: requireJsonInt(map['maxWidth'], '$path.maxWidth', min: 2),
      maxHeight: requireJsonInt(map['maxHeight'], '$path.maxHeight', min: 2),
      maxFps: requireJsonPositiveFinite(map['maxFps'], '$path.maxFps'),
      muxingOverheadRatio: requireJsonFinite(
        map['muxingOverheadRatio'],
        '$path.muxingOverheadRatio',
      ),
      compatibleCodecs: [
        for (final item in requireJsonList(
          map['compatibleCodecs'],
          '$path.compatibleCodecs',
        ))
          ExportVideoCodec.fromJson(item, path: '$path.compatibleCodecs[]'),
      ],
    );
  }

  Map<String, Object?> toJson() => toCanonicalJson();

  Map<String, Object?> toCanonicalJson() => orderedMap({
    'audioBitrateKbps': audioBitrateKbps,
    'compatibleCodecs': [for (final codec in compatibleCodecs) codec.id],
    'container': container.id,
    'defaultCodec': defaultCodec.id,
    'displayName': displayName,
    'maxFileSizeMb': maxFileSizeMb,
    'maxFps': maxFps,
    'maxHeight': maxHeight,
    'maxWidth': maxWidth,
    'minAcceptableBpp': minAcceptableBpp,
    'minAudioBitrateKbps': minAudioBitrateKbps,
    'muxingOverheadRatio': muxingOverheadRatio,
    'presetId': presetId,
  });

  String toCanonicalJsonString() => encodeCanonicalJson(toCanonicalJson());

  @override
  bool operator ==(Object other) =>
      other is ExportBudgetPreset &&
      other.presetId == presetId &&
      other.displayName == displayName &&
      other.container == container &&
      other.defaultCodec == defaultCodec &&
      other.maxFileSizeMb == maxFileSizeMb &&
      other.audioBitrateKbps == audioBitrateKbps &&
      other.minAudioBitrateKbps == minAudioBitrateKbps &&
      other.minAcceptableBpp == minAcceptableBpp &&
      other.maxWidth == maxWidth &&
      other.maxHeight == maxHeight &&
      other.maxFps == maxFps &&
      other.muxingOverheadRatio == muxingOverheadRatio &&
      listEquals(other.compatibleCodecs, compatibleCodecs);

  @override
  int get hashCode => Object.hash(
    presetId,
    displayName,
    container,
    defaultCodec,
    maxFileSizeMb,
    audioBitrateKbps,
    minAudioBitrateKbps,
    minAcceptableBpp,
    maxWidth,
    maxHeight,
    maxFps,
    muxingOverheadRatio,
    Object.hashAll(compatibleCodecs),
  );
}

List<ExportVideoCodec> _normalizeCompatibleCodecs(
  List<ExportVideoCodec> codecs,
  ExportVideoCodec defaultCodec,
) {
  if (codecs.isEmpty) {
    throw ArgumentError.value(codecs, 'compatibleCodecs', 'must not be empty');
  }
  final unique = <ExportVideoCodec>{};
  for (final codec in ExportVideoCodec.canonicalOrder) {
    if (codecs.contains(codec) || codec == defaultCodec) {
      unique.add(codec);
    }
  }
  // Preserve any unexpected extra values after the canonical set.
  for (final codec in codecs) {
    unique.add(codec);
  }
  unique.add(defaultCodec);
  return List.unmodifiable(unique.toList());
}
