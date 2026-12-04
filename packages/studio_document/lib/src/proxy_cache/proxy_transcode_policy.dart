part of 'proxy_cache.dart';

/// Built-in proxy transcode policy identifiers.
abstract final class ProxyPolicyIds {
  static const halfResH264Fast = 'half_res_h264_fast';
  static const quarterResMobileEdit = 'quarter_res_mobile_edit';
  static const proresProxy1080p = 'prores_proxy_1080p';
}

/// Named built-in proxy profile tier.
enum ProxyProfileTier {
  halfResH264Fast,
  quarterResMobileEdit,
  proresProxy1080p;

  /// Policy id written into documents and plans.
  String get policyId => switch (this) {
    ProxyProfileTier.halfResH264Fast => ProxyPolicyIds.halfResH264Fast,
    ProxyProfileTier.quarterResMobileEdit =>
      ProxyPolicyIds.quarterResMobileEdit,
    ProxyProfileTier.proresProxy1080p => ProxyPolicyIds.proresProxy1080p,
  };
}

/// Source-media thresholds that trigger generation of a proxy.
final class ProxyTriggerThresholds {
  ProxyTriggerThresholds({
    this.minWidth = proxyCacheDefaultMinWidth,
    this.minPixelCount = proxyCacheDefaultMinPixelCount,
    this.minBitrateKbps = proxyCacheDefaultMinBitrateKbps,
    this.highFrameRateFps = proxyCacheDefaultHighFrameRateFps,
    this.minBitDepth = proxyCacheDefaultMinBitDepth,
    List<String> triggerCodecs = const ['hevc', 'av1', 'raw'],
  }) : triggerCodecs = _normalizedTriggerCodecs(triggerCodecs) {
    _validateNonNegativeInt(minWidth, field: 'minWidth');
    _validateNonNegativeInt(minPixelCount, field: 'minPixelCount');
    _validateNonNegativeInt(minBitrateKbps, field: 'minBitrateKbps');
    _validateNonNegativeInt(minBitDepth, field: 'minBitDepth');
    _validatePositiveDouble(highFrameRateFps, field: 'highFrameRateFps');
  }

  factory ProxyTriggerThresholds.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ProxyTriggerThresholds(
      minWidth: _asInt(
        map['minWidth'],
        defaultValue: proxyCacheDefaultMinWidth,
        field: 'minWidth',
      ),
      minPixelCount: _asInt(
        map['minPixelCount'],
        defaultValue: proxyCacheDefaultMinPixelCount,
        field: 'minPixelCount',
      ),
      minBitrateKbps: _asInt(
        map['minBitrateKbps'],
        defaultValue: proxyCacheDefaultMinBitrateKbps,
        field: 'minBitrateKbps',
      ),
      highFrameRateFps: _asDouble(
        map['highFrameRateFps'],
        defaultValue: proxyCacheDefaultHighFrameRateFps,
        field: 'highFrameRateFps',
      ),
      minBitDepth: _asInt(
        map['minBitDepth'],
        defaultValue: proxyCacheDefaultMinBitDepth,
        field: 'minBitDepth',
      ),
      triggerCodecs: _asStringList(map['triggerCodecs'], 'triggerCodecs'),
    );
  }

  /// Trigger when source width is at least this many pixels.
  final int minWidth;

  /// Trigger when `width * height` is at least this many pixels (4K default).
  final int minPixelCount;

  /// Trigger when source video bitrate is at least this many kbps.
  final int minBitrateKbps;

  /// Trigger when source frame rate is strictly greater than this value.
  final double highFrameRateFps;

  /// Trigger when source bit depth is at least this value (typically 10).
  final int minBitDepth;

  /// Canonical codec families that trigger a proxy (e.g. `hevc`, `av1`, `raw`).
  final List<String> triggerCodecs;

  /// Stable, ordered reason codes describing why [asset] triggers a proxy.
  List<String> triggerReasons(ProxySourceAsset asset) {
    final reasons = <String>[];
    final pixels = _safePixelCount(asset.width, asset.height);
    if ((minWidth > 0 && asset.width >= minWidth) ||
        (minPixelCount > 0 && pixels >= minPixelCount)) {
      reasons.add(ProxyCacheCodes.triggerResolution);
    }
    if (minBitrateKbps > 0 && asset.bitrateKbps >= minBitrateKbps) {
      reasons.add(ProxyCacheCodes.triggerBitrate);
    }
    if (asset.bitDepth >= minBitDepth && minBitDepth > 0) {
      reasons.add(ProxyCacheCodes.triggerBitDepth);
    }
    if (_codecMatchesTrigger(asset.codec, triggerCodecs)) {
      reasons.add(ProxyCacheCodes.triggerCodec);
    }
    if (asset.frameRate != null && asset.frameRate! > highFrameRateFps) {
      reasons.add(ProxyCacheCodes.triggerFrameRate);
    }
    return List.unmodifiable(reasons);
  }

  /// Whether [asset] meets any trigger threshold of this policy.
  bool isTriggered(ProxySourceAsset asset) => triggerReasons(asset).isNotEmpty;

  Map<String, Object?> toJson() => {
    'highFrameRateFps': _jsonNumber(highFrameRateFps),
    'minBitDepth': minBitDepth,
    'minBitrateKbps': minBitrateKbps,
    'minPixelCount': minPixelCount,
    'minWidth': minWidth,
    'triggerCodecs': triggerCodecs,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxyTriggerThresholds && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Resolved output size, frame rate and volume for one source asset.
final class ProxyTargetDimensions {
  const ProxyTargetDimensions({
    required this.width,
    required this.height,
    required this.frameRate,
    required this.videoBitrateKbps,
    required this.audioBitrateKbps,
    required this.estimatedOutputBytes,
  });

  final int width;
  final int height;
  final double? frameRate;
  final int videoBitrateKbps;
  final int audioBitrateKbps;
  final int estimatedOutputBytes;

  Map<String, Object?> toJson() => {
    'audioBitrateKbps': audioBitrateKbps,
    'estimatedOutputBytes': estimatedOutputBytes,
    'frameRate': frameRate == null ? null : _jsonNumber(frameRate!),
    'height': height,
    'videoBitrateKbps': videoBitrateKbps,
    'width': width,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxyTargetDimensions && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Target proxy encoding specification (resolution cap, codec, volume model).
final class ProxyTargetSpec {
  ProxyTargetSpec({
    required this.scaleFactor,
    required this.maxWidth,
    required this.maxHeight,
    required this.videoCodec,
    required this.container,
    required this.targetVideoBitrateKbps,
    required this.targetAudioBitrateKbps,
    this.maxFrameRate,
    this.referenceFrameRate = 30,
    this.videoProfile = '',
    this.pixelFormat = 'yuv420p',
    this.containerOverheadPermille = 10,
  }) {
    _validatePositiveDouble(scaleFactor, field: 'scaleFactor');
    if (scaleFactor > 1) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidRange,
        path: 'scaleFactor',
        message: 'scaleFactor must be <= 1 (proxies must not upscale)',
      );
    }
    _validatePositiveInt(maxWidth, field: 'maxWidth');
    _validatePositiveInt(maxHeight, field: 'maxHeight');
    if (maxWidth % 2 != 0 || maxHeight % 2 != 0) {
      throw ProxyCacheException(
        ProxyCacheCodes.invalidRange,
        path: 'maxWidth',
        message:
            'maxWidth and maxHeight must be even, got ${maxWidth}x$maxHeight',
      );
    }
    _validatePositiveInt(
      targetVideoBitrateKbps,
      field: 'targetVideoBitrateKbps',
    );
    _validateNonNegativeInt(
      targetAudioBitrateKbps,
      field: 'targetAudioBitrateKbps',
    );
    if (maxFrameRate != null) {
      _validatePositiveDouble(maxFrameRate!, field: 'maxFrameRate');
    }
    _validatePositiveDouble(referenceFrameRate, field: 'referenceFrameRate');
    _validateText(videoCodec, field: 'videoCodec');
    if (videoCodec.trim().isEmpty) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'videoCodec',
        message: 'videoCodec must not be empty',
      );
    }
    _validateText(container, field: 'container');
    if (container.trim().isEmpty) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'container',
        message: 'container must not be empty',
      );
    }
    _validateText(videoProfile, field: 'videoProfile');
    _validateText(pixelFormat, field: 'pixelFormat');
    _validateNonNegativeInt(
      containerOverheadPermille,
      field: 'containerOverheadPermille',
    );
    if (containerOverheadPermille > 1000) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidRange,
        path: 'containerOverheadPermille',
        message: 'containerOverheadPermille must be <= 1000',
      );
    }
  }

  factory ProxyTargetSpec.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ProxyTargetSpec(
      scaleFactor: _asDouble(map['scaleFactor'], field: 'scaleFactor'),
      maxWidth: _asInt(map['maxWidth'], field: 'maxWidth'),
      maxHeight: _asInt(map['maxHeight'], field: 'maxHeight'),
      videoCodec: _asString(map['videoCodec'], field: 'videoCodec'),
      container: _asString(map['container'], field: 'container'),
      targetVideoBitrateKbps: _asInt(
        map['targetVideoBitrateKbps'],
        field: 'targetVideoBitrateKbps',
      ),
      targetAudioBitrateKbps: _asInt(
        map['targetAudioBitrateKbps'],
        field: 'targetAudioBitrateKbps',
      ),
      maxFrameRate: _asDoubleOrNull(map['maxFrameRate'], field: 'maxFrameRate'),
      referenceFrameRate: _asDouble(
        map['referenceFrameRate'],
        defaultValue: 30,
        field: 'referenceFrameRate',
      ),
      videoProfile: _asString(
        map['videoProfile'],
        defaultValue: '',
        field: 'videoProfile',
      ),
      pixelFormat: _asString(
        map['pixelFormat'],
        defaultValue: 'yuv420p',
        field: 'pixelFormat',
      ),
      containerOverheadPermille: _asInt(
        map['containerOverheadPermille'],
        defaultValue: 10,
        field: 'containerOverheadPermille',
      ),
    );
  }

  /// Linear scale applied before the resolution cap (`0 < scale <= 1`).
  final double scaleFactor;

  /// Inclusive width cap, even-aligned. Sources are never upscaled to this.
  final int maxWidth;

  /// Inclusive height cap, even-aligned. Sources are never upscaled to this.
  final int maxHeight;

  /// Optional frame-rate cap. Null means keep the source rate (never raise it).
  final double? maxFrameRate;

  /// Frame rate at which [targetVideoBitrateKbps] is specified (default 30).
  final double referenceFrameRate;

  /// Target video codec id (`h264`, `prores_proxy`, ...).
  final String videoCodec;

  /// Optional codec profile (`high`, `baseline`, `apco`, ...).
  final String videoProfile;

  /// Target container (`mp4`, `mov`, ...).
  final String container;

  /// Target pixel format (`yuv420p`, `yuv422p10le`, ...).
  final String pixelFormat;

  /// Base video bitrate at [maxWidth] x [maxHeight] and [referenceFrameRate].
  final int targetVideoBitrateKbps;

  /// Target audio bitrate used in volume estimates.
  final int targetAudioBitrateKbps;

  /// Extra container / mux overhead in permille of the media payload (10 = 1%).
  final int containerOverheadPermille;

  /// Even-aligned, never-upscaled target width and height for [sourceWidth] x [sourceHeight].
  (int, int) resolveSize(int sourceWidth, int sourceHeight) {
    if (sourceWidth <= 0 || sourceHeight <= 0) return (0, 0);
    var width = sourceWidth * scaleFactor;
    var height = sourceHeight * scaleFactor;
    if (width > maxWidth || height > maxHeight) {
      final fitW = maxWidth / width;
      final fitH = maxHeight / height;
      final fit = fitW < fitH ? fitW : fitH;
      width *= fit;
      height *= fit;
    }
    return (
      _alignDimension(width.floor(), sourceWidth),
      _alignDimension(height.floor(), sourceHeight),
    );
  }

  /// Target frame rate: source rate optionally capped, never raised.
  double? resolveFrameRate(double? sourceFrameRate) {
    if (sourceFrameRate == null) return maxFrameRate;
    _validatePositiveDouble(sourceFrameRate, field: 'frameRate');
    if (maxFrameRate != null && sourceFrameRate > maxFrameRate!) {
      return maxFrameRate;
    }
    return sourceFrameRate;
  }

  /// Video bitrate (kbps) after scaling for target pixels and frame rate.
  int resolveVideoBitrateKbps({
    required int width,
    required int height,
    double? frameRate,
  }) {
    var bitrate = targetVideoBitrateKbps;
    final refPixels = _safePixelCount(maxWidth, maxHeight);
    final pixels = _safePixelCount(width, height);
    if (refPixels > 0 && pixels > 0 && pixels < refPixels) {
      final scaled = (bitrate * pixels) / refPixels;
      final floor = targetVideoBitrateKbps ~/ 8;
      final minBitrate = floor < 100 ? 100 : floor;
      final rounded = scaled.round();
      bitrate = rounded < minBitrate ? minBitrate : rounded;
    }
    final fps = frameRate;
    if (fps != null && fps > 0 && referenceFrameRate > 0) {
      final scale = fps / referenceFrameRate;
      if (scale != 1) {
        final scaled = (bitrate * scale).round();
        final floor = targetVideoBitrateKbps ~/ 16;
        final minBitrate = floor < 50 ? 50 : floor;
        bitrate = scaled < minBitrate ? minBitrate : scaled;
      }
    }
    if (bitrate > proxyCacheMaxSafeInt) return proxyCacheMaxSafeInt;
    return bitrate < 1 ? 1 : bitrate;
  }

  /// Estimated output bytes for a clip of [durationMs] at the resolved target.
  ///
  /// `payload = (videoKbps + audioKbps) * durationMs / 8` plus
  /// [containerOverheadPermille] of that payload. Arithmetic saturates at
  /// [proxyCacheMaxSafeInt] and never uses 64-bit overflow literals.
  int estimateOutputBytes({
    required int durationMs,
    required int width,
    required int height,
    double? frameRate,
  }) {
    _validateNonNegativeInt(durationMs, field: 'durationMs');
    if (durationMs == 0 || width <= 0 || height <= 0) return 0;
    final videoKbps = resolveVideoBitrateKbps(
      width: width,
      height: height,
      frameRate: frameRate,
    );
    final totalKbps = _saturatingAdd(videoKbps, targetAudioBitrateKbps);
    if (totalKbps > 0 && durationMs > proxyCacheMaxSafeInt ~/ totalKbps) {
      return proxyCacheMaxSafeInt;
    }
    final payload = totalKbps * durationMs ~/ 8;
    if (payload >= proxyCacheMaxSafeInt) return proxyCacheMaxSafeInt;
    final overhead = containerOverheadPermille == 0
        ? 0
        : _saturatingMul(payload, containerOverheadPermille) ~/ 1000;
    return _saturatingAdd(payload, overhead);
  }

  /// Full target resolution, rate, bitrate and volume for a source asset.
  ProxyTargetDimensions resolve(ProxySourceAsset asset) {
    final size = resolveSize(asset.width, asset.height);
    final fps = resolveFrameRate(asset.frameRate);
    final videoKbps = resolveVideoBitrateKbps(
      width: size.$1,
      height: size.$2,
      frameRate: fps,
    );
    return ProxyTargetDimensions(
      width: size.$1,
      height: size.$2,
      frameRate: fps,
      videoBitrateKbps: videoKbps,
      audioBitrateKbps: targetAudioBitrateKbps,
      estimatedOutputBytes: estimateOutputBytes(
        durationMs: asset.durationMs,
        width: size.$1,
        height: size.$2,
        frameRate: fps,
      ),
    );
  }

  Map<String, Object?> toJson() => {
    'container': container,
    'containerOverheadPermille': containerOverheadPermille,
    'maxFrameRate': maxFrameRate == null ? null : _jsonNumber(maxFrameRate!),
    'maxHeight': maxHeight,
    'maxWidth': maxWidth,
    'pixelFormat': pixelFormat,
    'referenceFrameRate': _jsonNumber(referenceFrameRate),
    'scaleFactor': _jsonNumber(scaleFactor),
    'targetAudioBitrateKbps': targetAudioBitrateKbps,
    'targetVideoBitrateKbps': targetVideoBitrateKbps,
    'videoCodec': videoCodec,
    'videoProfile': videoProfile,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxyTargetSpec && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

int _alignDimension(int computed, int source) {
  if (source <= 0) return 0;
  var value = computed;
  if (value > source) value = source;
  if (value < 0) value = 0;
  if (value >= 2) {
    value = value - (value % 2);
    if (value < 2) value = 2;
    if (value > source) {
      final evenSource = source - (source % 2);
      value = evenSource >= 2 ? evenSource : source;
    }
  }
  return value;
}

/// Immutable proxy transcode policy (thresholds + target encoding spec).
final class ProxyTranscodePolicy {
  ProxyTranscodePolicy({
    required this.id,
    required this.displayName,
    required this.description,
    required this.tier,
    required this.thresholds,
    required this.target,
  }) {
    _validateId(id, field: 'id');
    _validateText(displayName, field: 'displayName');
    if (displayName.trim().isEmpty) {
      throw const ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'displayName',
        message: 'displayName must not be empty',
      );
    }
    _validateText(description, field: 'description', maxChars: _maxNotesChars);
  }

  factory ProxyTranscodePolicy.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final schema = _asString(
      map['schemaVersion'],
      field: 'schemaVersion',
      defaultValue: proxyTranscodePolicySchemaVersion,
    );
    if (schema != proxyTranscodePolicySchemaVersion) {
      throw ProxyCacheException(
        ProxyCacheCodes.invalidStructure,
        path: 'schemaVersion',
        message: 'unsupported schemaVersion "$schema"',
      );
    }
    return ProxyTranscodePolicy(
      id: _asString(map['id'], field: 'id'),
      displayName: _asString(map['displayName'], field: 'displayName'),
      description: _asString(
        map['description'],
        defaultValue: '',
        field: 'description',
      ),
      tier: _parseEnum(
        map['tier'],
        values: ProxyProfileTier.values,
        field: 'tier',
      ),
      thresholds: ProxyTriggerThresholds.fromJson(
        _requireMap(map['thresholds'], 'thresholds'),
      ),
      target: ProxyTargetSpec.fromJson(_requireMap(map['target'], 'target')),
    );
  }

  /// Half-resolution H.264 fast proxy: scale 0.5, cap 1080p, low-latency MP4.
  static final halfResH264Fast = ProxyTranscodePolicy(
    id: ProxyPolicyIds.halfResH264Fast,
    displayName: 'Half-Res H.264 Fast',
    description:
        'Half-resolution H.264/AVC proxy capped at 1080p, with a 60 fps '
        'cap and a highly compatible MP4/yuv420p target for low-latency '
        'desktop review.',
    tier: ProxyProfileTier.halfResH264Fast,
    thresholds: ProxyTriggerThresholds(
      minWidth: proxyCacheDefaultMinWidth,
      minPixelCount: proxyCacheDefaultMinPixelCount,
      minBitrateKbps: 40000,
      highFrameRateFps: proxyCacheDefaultHighFrameRateFps,
      minBitDepth: proxyCacheDefaultMinBitDepth,
      triggerCodecs: const ['hevc', 'av1', 'raw'],
    ),
    target: ProxyTargetSpec(
      scaleFactor: 0.5,
      maxWidth: 1920,
      maxHeight: 1080,
      maxFrameRate: 60,
      referenceFrameRate: 30,
      videoCodec: 'h264',
      videoProfile: 'high',
      container: 'mp4',
      pixelFormat: 'yuv420p',
      targetVideoBitrateKbps: 8000,
      targetAudioBitrateKbps: 128,
      containerOverheadPermille: 10,
    ),
  );

  /// Quarter-resolution mobile-edit proxy: scale 0.25, cap 720p, low bitrate.
  ///
  /// A typical 4K source becomes 960x540 (540p) after the 0.25 scale; larger
  /// sources are additionally capped at 1280x720.
  static final quarterResMobileEdit = ProxyTranscodePolicy(
    id: ProxyPolicyIds.quarterResMobileEdit,
    displayName: 'Quarter-Res Mobile Edit',
    description:
        'Quarter-resolution H.264 proxy for mobile light-edit workflows, '
        'capped at 720p (typical 4K sources land at 540p) with a 30 fps '
        'cap and a low-bitrate baseline MP4 target.',
    tier: ProxyProfileTier.quarterResMobileEdit,
    thresholds: ProxyTriggerThresholds(
      minWidth: proxyCacheDefaultMinWidth,
      minPixelCount: proxyCacheDefaultMinPixelCount,
      minBitrateKbps: 25000,
      highFrameRateFps: proxyCacheDefaultHighFrameRateFps,
      minBitDepth: proxyCacheDefaultMinBitDepth,
      triggerCodecs: const ['hevc', 'av1', 'raw'],
    ),
    target: ProxyTargetSpec(
      scaleFactor: 0.25,
      maxWidth: 1280,
      maxHeight: 720,
      maxFrameRate: 30,
      referenceFrameRate: 30,
      videoCodec: 'h264',
      videoProfile: 'baseline',
      container: 'mp4',
      pixelFormat: 'yuv420p',
      targetVideoBitrateKbps: 2500,
      targetAudioBitrateKbps: 96,
      containerOverheadPermille: 10,
    ),
  );

  /// Intra-frame ProRes Proxy 1080p professional editing proxy.
  static final proresProxy1080p = ProxyTranscodePolicy(
    id: ProxyPolicyIds.proresProxy1080p,
    displayName: 'ProRes Proxy 1080p',
    description:
        'Apple ProRes 422 Proxy intra-frame 1080p editing proxy in a MOV '
        'container. Frame rate is preserved (never raised) and bitrate '
        'scales from a 45 Mbps / 30 fps 1080p reference for smooth scrubbing.',
    tier: ProxyProfileTier.proresProxy1080p,
    thresholds: ProxyTriggerThresholds(
      minWidth: proxyCacheDefaultMinWidth,
      minPixelCount: proxyCacheDefaultMinPixelCount,
      minBitrateKbps: 50000,
      highFrameRateFps: proxyCacheDefaultHighFrameRateFps,
      minBitDepth: proxyCacheDefaultMinBitDepth,
      triggerCodecs: const ['hevc', 'av1', 'raw'],
    ),
    target: ProxyTargetSpec(
      scaleFactor: 1,
      maxWidth: 1920,
      maxHeight: 1080,
      maxFrameRate: null,
      referenceFrameRate: 30,
      videoCodec: 'prores_proxy',
      videoProfile: 'apco',
      container: 'mov',
      pixelFormat: 'yuv422p10le',
      targetVideoBitrateKbps: 45000,
      targetAudioBitrateKbps: 256,
      containerOverheadPermille: 10,
    ),
  );

  static final List<ProxyTranscodePolicy> builtInPresets = List.unmodifiable([
    halfResH264Fast,
    quarterResMobileEdit,
    proresProxy1080p,
  ]);

  static ProxyTranscodePolicy? builtInById(String id) {
    for (final preset in builtInPresets) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  static ProxyTranscodePolicy? builtInByTier(ProxyProfileTier tier) {
    for (final preset in builtInPresets) {
      if (preset.tier == tier) return preset;
    }
    return null;
  }

  final String id;
  final String displayName;
  final String description;
  final ProxyProfileTier tier;
  final ProxyTriggerThresholds thresholds;
  final ProxyTargetSpec target;

  /// Whether [asset] should use a proxy under this policy.
  bool shouldGenerateProxy(ProxySourceAsset asset) =>
      thresholds.isTriggered(asset);

  /// Reason codes describing why [asset] triggers a proxy (empty if none).
  List<String> triggerReasons(ProxySourceAsset asset) =>
      thresholds.triggerReasons(asset);

  /// Resolved target dimensions, rate and estimated volume for [asset].
  ProxyTargetDimensions resolveTarget(ProxySourceAsset asset) =>
      target.resolve(asset);

  Map<String, Object?> toJson() => {
    'description': description,
    'displayName': displayName,
    'id': id,
    'schemaVersion': proxyTranscodePolicySchemaVersion,
    'target': target.toJson(),
    'thresholds': thresholds.toJson(),
    'tier': tier.name,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ProxyTranscodePolicy && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
