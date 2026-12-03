/// Increment 11.01 adaptive hardware encoder planner: parse already-captured
/// `ffmpeg -encoders` / `ffmpeg -hwaccels` text and pick a deterministic
/// encoder plus FFmpeg arguments.
///
/// Web-safe: this library does not import the dart IO library. It does not
/// spawn FFmpeg, claim a completed export, or rewrite admitted hardware
/// codec port policy.
library;

/// Thrown when a probe, request, or JSON payload is illegal, or when no
/// encoder can satisfy the request.
final class HardwareCodecPlannerException implements Exception {
  const HardwareCodecPlannerException(this.code, [this.detail]);

  final String code;
  final String? detail;

  @override
  String toString() => detail == null ? code : '$code: $detail';
}

/// Target bitstream family requested by the caller.
enum VideoCodecFamily {
  h264('h264'),
  hevc('hevc'),
  prores('prores'),
  vp9('vp9');

  const VideoCodecFamily(this.id);

  final String id;

  static VideoCodecFamily fromId(String id) {
    for (final value in values) {
      if (value.id == id || value.name == id) return value;
    }
    throw HardwareCodecPlannerException(
      'UNKNOWN_CODEC',
      'unknown video codec family: $id',
    );
  }
}

/// Host / delivery platform used to rank hardware backends.
enum TargetPlatformKind {
  macOS('macOS'),
  linux('linux'),
  windows('windows'),
  android('android'),
  ios('ios'),
  web('web');

  const TargetPlatformKind(this.id);

  final String id;

  static TargetPlatformKind fromId(String id) {
    for (final value in values) {
      if (value.id == id || value.name == id) return value;
    }
    throw HardwareCodecPlannerException(
      'UNKNOWN_PLATFORM',
      'unknown target platform: $id',
    );
  }

  /// Deterministic hardware preference, always ending in software.
  List<HardwareCodecBackend> get preferredBackends {
    switch (this) {
      case TargetPlatformKind.macOS:
      case TargetPlatformKind.ios:
        return const [
          HardwareCodecBackend.videotoolbox,
          HardwareCodecBackend.software,
        ];
      case TargetPlatformKind.linux:
      case TargetPlatformKind.windows:
        return const [
          HardwareCodecBackend.nvenc,
          HardwareCodecBackend.qsv,
          HardwareCodecBackend.vaapi,
          HardwareCodecBackend.amf,
          HardwareCodecBackend.software,
        ];
      case TargetPlatformKind.android:
        return const [
          HardwareCodecBackend.mediacodec,
          HardwareCodecBackend.software,
        ];
      case TargetPlatformKind.web:
        return const [HardwareCodecBackend.software];
    }
  }
}

/// Encoder implementation family.
enum HardwareCodecBackend {
  videotoolbox('videotoolbox'),
  nvenc('nvenc'),
  qsv('qsv'),
  vaapi('vaapi'),
  amf('amf'),
  mediacodec('mediacodec'),
  software('software');

  const HardwareCodecBackend(this.id);

  final String id;

  bool get isHardware => this != HardwareCodecBackend.software;

  static HardwareCodecBackend fromId(String id) {
    for (final value in values) {
      if (value.id == id || value.name == id) return value;
    }
    throw HardwareCodecPlannerException(
      'UNKNOWN_BACKEND',
      'unknown hardware backend: $id',
    );
  }
}

/// Output-quality ladder used to emit deterministic encode arguments.
enum EncodeQualityTier {
  fast('fast'),
  balanced('balanced'),
  high('high'),
  master('master');

  const EncodeQualityTier(this.id);

  final String id;

  static EncodeQualityTier fromId(String id) {
    for (final value in values) {
      if (value.id == id || value.name == id) return value;
    }
    throw HardwareCodecPlannerException(
      'UNKNOWN_QUALITY',
      'unknown quality tier: $id',
    );
  }
}

/// One officially recognized encoder, optionally annotated with whether
/// its matching decode/encode hwaccel appeared in the same probe.
final class HardwareEncoderCapability {
  factory HardwareEncoderCapability({
    required String name,
    required VideoCodecFamily family,
    required HardwareCodecBackend backend,
    required bool supports10Bit,
    required bool supportsAlpha,
    bool hwaccelAdvertised = false,
    String? requiredHwaccel,
  }) {
    final created = HardwareEncoderCapability._(
      name: name,
      family: family,
      backend: backend,
      supports10Bit: supports10Bit,
      supportsAlpha: supportsAlpha,
      hwaccelAdvertised: hwaccelAdvertised,
      requiredHwaccel: requiredHwaccel,
    );
    created._assertCatalog();
    return created;
  }

  const HardwareEncoderCapability._({
    required this.name,
    required this.family,
    required this.backend,
    required this.supports10Bit,
    required this.supportsAlpha,
    this.hwaccelAdvertised = false,
    this.requiredHwaccel,
  });

  final String name;
  final VideoCodecFamily family;
  final HardwareCodecBackend backend;
  final bool supports10Bit;
  final bool supportsAlpha;
  final bool hwaccelAdvertised;
  final String? requiredHwaccel;

  bool get isHardware => backend.isHardware;

  Map<String, Object?> toJson() => {
    'name': name,
    'family': family.id,
    'backend': backend.id,
    'isHardware': isHardware,
    'supports10Bit': supports10Bit,
    'supportsAlpha': supportsAlpha,
    'hwaccelAdvertised': hwaccelAdvertised,
    'requiredHwaccel': requiredHwaccel,
  };

  factory HardwareEncoderCapability.fromJson(Map<String, Object?> json) {
    final name = _requireString(json['name'], 'encoder.name');
    final catalog = officialEncoderCatalog[name];
    if (catalog == null) {
      throw HardwareCodecPlannerException(
        'UNKNOWN_ENCODER',
        'unknown encoder: $name',
      );
    }
    final capability = HardwareEncoderCapability(
      name: name,
      family: VideoCodecFamily.fromId(
        _requireString(json['family'], 'encoder.family'),
      ),
      backend: HardwareCodecBackend.fromId(
        _requireString(json['backend'], 'encoder.backend'),
      ),
      supports10Bit: _requireBool(
        json['supports10Bit'],
        'encoder.supports10Bit',
      ),
      supportsAlpha: _requireBool(
        json['supportsAlpha'],
        'encoder.supportsAlpha',
      ),
      hwaccelAdvertised: _optionalBool(
        json['hwaccelAdvertised'],
        'encoder.hwaccelAdvertised',
        defaultValue: false,
      ),
      requiredHwaccel: _optionalString(
        json['requiredHwaccel'],
        'encoder.requiredHwaccel',
      ),
    );
    if (json.containsKey('isHardware') &&
        _requireBool(json['isHardware'], 'encoder.isHardware') !=
            capability.isHardware) {
      throw HardwareCodecPlannerException(
        'INVALID_JSON',
        'encoder.isHardware does not match backend ${capability.backend.id}',
      );
    }
    return capability;
  }

  HardwareEncoderCapability withHwaccelAdvertised(bool advertised) {
    if (advertised == hwaccelAdvertised) return this;
    return HardwareEncoderCapability._(
      name: name,
      family: family,
      backend: backend,
      supports10Bit: supports10Bit,
      supportsAlpha: supportsAlpha,
      hwaccelAdvertised: advertised,
      requiredHwaccel: requiredHwaccel,
    );
  }

  void _assertCatalog() {
    final known = officialEncoderCatalog[name];
    if (known == null) {
      throw HardwareCodecPlannerException(
        'UNKNOWN_ENCODER',
        'unknown encoder: $name',
      );
    }
    if (known.family != family ||
        known.backend != backend ||
        known.supports10Bit != supports10Bit ||
        known.supportsAlpha != supportsAlpha ||
        known.requiredHwaccel != requiredHwaccel) {
      throw HardwareCodecPlannerException(
        'INVALID_ENCODER',
        'capability metadata for $name does not match the official catalog',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is HardwareEncoderCapability &&
      other.name == name &&
      other.family == family &&
      other.backend == backend &&
      other.supports10Bit == supports10Bit &&
      other.supportsAlpha == supportsAlpha &&
      other.hwaccelAdvertised == hwaccelAdvertised &&
      other.requiredHwaccel == requiredHwaccel;

  @override
  int get hashCode => Object.hash(
    name,
    family,
    backend,
    supports10Bit,
    supportsAlpha,
    hwaccelAdvertised,
    requiredHwaccel,
  );
}

/// Official encoder catalog used both to parse probe text and to
/// reconstruct JSON. Names are exact FFmpeg encoder ids.
const officialEncoderCatalog = <String, HardwareEncoderCapability>{
  'h264_videotoolbox': HardwareEncoderCapability._(
    name: 'h264_videotoolbox',
    family: VideoCodecFamily.h264,
    backend: HardwareCodecBackend.videotoolbox,
    supports10Bit: false,
    supportsAlpha: false,
    requiredHwaccel: 'videotoolbox',
  ),
  'hevc_videotoolbox': HardwareEncoderCapability._(
    name: 'hevc_videotoolbox',
    family: VideoCodecFamily.hevc,
    backend: HardwareCodecBackend.videotoolbox,
    supports10Bit: true,
    supportsAlpha: false,
    requiredHwaccel: 'videotoolbox',
  ),
  'prores_videotoolbox': HardwareEncoderCapability._(
    name: 'prores_videotoolbox',
    family: VideoCodecFamily.prores,
    backend: HardwareCodecBackend.videotoolbox,
    supports10Bit: true,
    supportsAlpha: true,
    requiredHwaccel: 'videotoolbox',
  ),
  'h264_nvenc': HardwareEncoderCapability._(
    name: 'h264_nvenc',
    family: VideoCodecFamily.h264,
    backend: HardwareCodecBackend.nvenc,
    supports10Bit: false,
    supportsAlpha: false,
    requiredHwaccel: 'cuda',
  ),
  'hevc_nvenc': HardwareEncoderCapability._(
    name: 'hevc_nvenc',
    family: VideoCodecFamily.hevc,
    backend: HardwareCodecBackend.nvenc,
    supports10Bit: true,
    supportsAlpha: false,
    requiredHwaccel: 'cuda',
  ),
  'h264_qsv': HardwareEncoderCapability._(
    name: 'h264_qsv',
    family: VideoCodecFamily.h264,
    backend: HardwareCodecBackend.qsv,
    supports10Bit: false,
    supportsAlpha: false,
    requiredHwaccel: 'qsv',
  ),
  'hevc_qsv': HardwareEncoderCapability._(
    name: 'hevc_qsv',
    family: VideoCodecFamily.hevc,
    backend: HardwareCodecBackend.qsv,
    supports10Bit: true,
    supportsAlpha: false,
    requiredHwaccel: 'qsv',
  ),
  'vp9_qsv': HardwareEncoderCapability._(
    name: 'vp9_qsv',
    family: VideoCodecFamily.vp9,
    backend: HardwareCodecBackend.qsv,
    supports10Bit: true,
    supportsAlpha: false,
    requiredHwaccel: 'qsv',
  ),
  'h264_vaapi': HardwareEncoderCapability._(
    name: 'h264_vaapi',
    family: VideoCodecFamily.h264,
    backend: HardwareCodecBackend.vaapi,
    supports10Bit: false,
    supportsAlpha: false,
    requiredHwaccel: 'vaapi',
  ),
  'hevc_vaapi': HardwareEncoderCapability._(
    name: 'hevc_vaapi',
    family: VideoCodecFamily.hevc,
    backend: HardwareCodecBackend.vaapi,
    supports10Bit: true,
    supportsAlpha: false,
    requiredHwaccel: 'vaapi',
  ),
  'vp9_vaapi': HardwareEncoderCapability._(
    name: 'vp9_vaapi',
    family: VideoCodecFamily.vp9,
    backend: HardwareCodecBackend.vaapi,
    supports10Bit: true,
    supportsAlpha: false,
    requiredHwaccel: 'vaapi',
  ),
  'h264_amf': HardwareEncoderCapability._(
    name: 'h264_amf',
    family: VideoCodecFamily.h264,
    backend: HardwareCodecBackend.amf,
    supports10Bit: false,
    supportsAlpha: false,
  ),
  'hevc_amf': HardwareEncoderCapability._(
    name: 'hevc_amf',
    family: VideoCodecFamily.hevc,
    backend: HardwareCodecBackend.amf,
    supports10Bit: true,
    supportsAlpha: false,
  ),
  'h264_mediacodec': HardwareEncoderCapability._(
    name: 'h264_mediacodec',
    family: VideoCodecFamily.h264,
    backend: HardwareCodecBackend.mediacodec,
    supports10Bit: false,
    supportsAlpha: false,
    requiredHwaccel: 'mediacodec',
  ),
  'hevc_mediacodec': HardwareEncoderCapability._(
    name: 'hevc_mediacodec',
    family: VideoCodecFamily.hevc,
    backend: HardwareCodecBackend.mediacodec,
    supports10Bit: false,
    supportsAlpha: false,
    requiredHwaccel: 'mediacodec',
  ),
  'libx264': HardwareEncoderCapability._(
    name: 'libx264',
    family: VideoCodecFamily.h264,
    backend: HardwareCodecBackend.software,
    supports10Bit: true,
    supportsAlpha: false,
  ),
  'libx265': HardwareEncoderCapability._(
    name: 'libx265',
    family: VideoCodecFamily.hevc,
    backend: HardwareCodecBackend.software,
    supports10Bit: true,
    supportsAlpha: false,
  ),
  'prores_ks': HardwareEncoderCapability._(
    name: 'prores_ks',
    family: VideoCodecFamily.prores,
    backend: HardwareCodecBackend.software,
    supports10Bit: true,
    supportsAlpha: true,
  ),
  'libvpx-vp9': HardwareEncoderCapability._(
    name: 'libvpx-vp9',
    family: VideoCodecFamily.vp9,
    backend: HardwareCodecBackend.software,
    supports10Bit: true,
    supportsAlpha: true,
  ),
};

/// Stable catalog order used when ranking equal-preference encoders.
const officialEncoderOrder = <String>[
  'h264_videotoolbox',
  'hevc_videotoolbox',
  'prores_videotoolbox',
  'h264_nvenc',
  'hevc_nvenc',
  'h264_qsv',
  'hevc_qsv',
  'vp9_qsv',
  'h264_vaapi',
  'hevc_vaapi',
  'vp9_vaapi',
  'h264_amf',
  'hevc_amf',
  'h264_mediacodec',
  'hevc_mediacodec',
  'libx264',
  'libx265',
  'prores_ks',
  'libvpx-vp9',
];

/// Parsed `ffmpeg -encoders` / `ffmpeg -hwaccels` inventory.
final class HardwareCodecProbeResult {
  HardwareCodecProbeResult({
    required List<HardwareEncoderCapability> encoders,
    required List<String> hwaccels,
    required List<String> videoEncoderNames,
  }) : encoders = List<HardwareEncoderCapability>.unmodifiable(encoders),
       hwaccels = List<String>.unmodifiable(hwaccels),
       videoEncoderNames = List<String>.unmodifiable(videoEncoderNames);

  final List<HardwareEncoderCapability> encoders;
  final List<String> hwaccels;
  final List<String> videoEncoderNames;

  /// Parses already-captured FFmpeg help text. This does not spawn a process.
  factory HardwareCodecProbeResult.parse({
    required String encodersText,
    required String hwaccelsText,
  }) {
    final videoEncoderNames = _parseVideoEncoderNames(encodersText);
    final hwaccels = _parseHwaccels(hwaccelsText);
    final advertised = hwaccels.toSet();
    final encoders = <HardwareEncoderCapability>[];
    for (final name in officialEncoderOrder) {
      if (!videoEncoderNames.contains(name)) continue;
      final catalog = officialEncoderCatalog[name]!;
      final accel = catalog.requiredHwaccel;
      encoders.add(
        catalog.withHwaccelAdvertised(
          accel != null && advertised.contains(accel),
        ),
      );
    }
    return HardwareCodecProbeResult(
      encoders: encoders,
      hwaccels: hwaccels,
      videoEncoderNames: videoEncoderNames,
    );
  }

  HardwareEncoderCapability? encoderNamed(String name) {
    for (final encoder in encoders) {
      if (encoder.name == name) return encoder;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
    'encoders': [for (final encoder in encoders) encoder.toJson()],
    'hwaccels': hwaccels,
    'videoEncoderNames': videoEncoderNames,
  };

  factory HardwareCodecProbeResult.fromJson(Map<String, Object?> json) {
    return HardwareCodecProbeResult(
      encoders: [
        for (final item in _requireList(json['encoders'], 'probe.encoders'))
          HardwareEncoderCapability.fromJson(_asMap(item, 'probe.encoders[]')),
      ],
      hwaccels: _requireStringList(json['hwaccels'], 'probe.hwaccels'),
      videoEncoderNames: _requireStringList(
        json['videoEncoderNames'],
        'probe.videoEncoderNames',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HardwareCodecProbeResult &&
      _listEquals(other.encoders, encoders) &&
      _listEquals(other.hwaccels, hwaccels) &&
      _listEquals(other.videoEncoderNames, videoEncoderNames);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(encoders),
    Object.hashAll(hwaccels),
    Object.hashAll(videoEncoderNames),
  );
}

/// Inputs that steer encoder ranking and argument generation.
final class AdaptiveEncoderRequest {
  AdaptiveEncoderRequest({
    required this.targetCodec,
    required this.platform,
    this.quality = EncodeQualityTier.balanced,
    this.require10Bit = false,
    this.requireAlpha = false,
    Set<String> failedEncoders = const {},
  }) : failedEncoders = Set<String>.unmodifiable(
         _normalizedFailed(failedEncoders),
       );

  final VideoCodecFamily targetCodec;
  final TargetPlatformKind platform;
  final EncodeQualityTier quality;
  final bool require10Bit;
  final bool requireAlpha;
  final Set<String> failedEncoders;

  Map<String, Object?> toJson() => {
    'targetCodec': targetCodec.id,
    'platform': platform.id,
    'quality': quality.id,
    'require10Bit': require10Bit,
    'requireAlpha': requireAlpha,
    'failedEncoders': failedEncoders.toList(),
  };

  factory AdaptiveEncoderRequest.fromJson(Map<String, Object?> json) {
    return AdaptiveEncoderRequest(
      targetCodec: VideoCodecFamily.fromId(
        _requireString(json['targetCodec'], 'request.targetCodec'),
      ),
      platform: TargetPlatformKind.fromId(
        _requireString(json['platform'], 'request.platform'),
      ),
      quality: EncodeQualityTier.fromId(
        _optionalString(json['quality'], 'request.quality') ??
            EncodeQualityTier.balanced.id,
      ),
      require10Bit: _optionalBool(
        json['require10Bit'],
        'request.require10Bit',
        defaultValue: false,
      ),
      requireAlpha: _optionalBool(
        json['requireAlpha'],
        'request.requireAlpha',
        defaultValue: false,
      ),
      failedEncoders: _requireStringList(
        json['failedEncoders'] ?? const <String>[],
        'request.failedEncoders',
      ).toSet(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AdaptiveEncoderRequest &&
      other.targetCodec == targetCodec &&
      other.platform == platform &&
      other.quality == quality &&
      other.require10Bit == require10Bit &&
      other.requireAlpha == requireAlpha &&
      _setEquals(other.failedEncoders, failedEncoders);

  @override
  int get hashCode => Object.hash(
    targetCodec,
    platform,
    quality,
    require10Bit,
    requireAlpha,
    Object.hashAll(failedEncoders),
  );
}

/// Deterministic encoder choice plus arguments that can be spliced into an
/// FFmpeg command line (`-c:v`, `-pix_fmt`, quality flags).
final class AdaptiveEncoderPlan {
  AdaptiveEncoderPlan({
    required this.request,
    required this.selected,
    required List<String> ffmpegArgs,
    required this.pixelFormat,
    required this.usedFallback,
    required this.fallbackReasonZh,
    required this.fallbackReasonEn,
    required List<String> candidateChain,
    required List<String> consideredEncoders,
  }) : ffmpegArgs = List<String>.unmodifiable(ffmpegArgs),
       candidateChain = List<String>.unmodifiable(candidateChain),
       consideredEncoders = List<String>.unmodifiable(consideredEncoders) {
    if (ffmpegArgs.isEmpty || ffmpegArgs.first != '-c:v') {
      throw const HardwareCodecPlannerException(
        'INVALID_PLAN',
        'ffmpegArgs must start with -c:v',
      );
    }
    if (ffmpegArgs.length < 2 || ffmpegArgs[1] != selected.name) {
      throw const HardwareCodecPlannerException(
        'INVALID_PLAN',
        'ffmpegArgs encoder does not match the selected encoder',
      );
    }
    if (!ffmpegArgs.contains('-pix_fmt') ||
        ffmpegArgs[ffmpegArgs.indexOf('-pix_fmt') + 1] != pixelFormat) {
      throw const HardwareCodecPlannerException(
        'INVALID_PLAN',
        'ffmpegArgs pixel format does not match pixelFormat',
      );
    }
    if (usedFallback) {
      if (fallbackReasonZh == null ||
          fallbackReasonZh!.trim().isEmpty ||
          fallbackReasonEn == null ||
          fallbackReasonEn!.trim().isEmpty) {
        throw const HardwareCodecPlannerException(
          'INVALID_PLAN',
          'software / constraint fallback requires bilingual reasons',
        );
      }
    } else if (fallbackReasonZh != null || fallbackReasonEn != null) {
      throw const HardwareCodecPlannerException(
        'INVALID_PLAN',
        'hardware selection must not carry fallback reasons',
      );
    }
    if (candidateChain.isEmpty || candidateChain.first != selected.name) {
      throw const HardwareCodecPlannerException(
        'INVALID_PLAN',
        'candidateChain must start with the selected encoder',
      );
    }
  }

  final AdaptiveEncoderRequest request;
  final HardwareEncoderCapability selected;
  final List<String> ffmpegArgs;
  final String pixelFormat;
  final bool usedFallback;
  final String? fallbackReasonZh;
  final String? fallbackReasonEn;
  final List<String> candidateChain;
  final List<String> consideredEncoders;

  bool get isHardware => selected.isHardware;

  String get encoder => selected.name;

  VideoCodecFamily get family => selected.family;

  HardwareCodecBackend get backend => selected.backend;

  Map<String, Object?> toJson() => {
    'request': request.toJson(),
    'selected': selected.toJson(),
    'encoder': encoder,
    'family': family.id,
    'backend': backend.id,
    'isHardware': isHardware,
    'ffmpegArgs': ffmpegArgs,
    'pixelFormat': pixelFormat,
    'usedFallback': usedFallback,
    'fallbackReasonZh': fallbackReasonZh,
    'fallbackReasonEn': fallbackReasonEn,
    'candidateChain': candidateChain,
    'consideredEncoders': consideredEncoders,
  };

  factory AdaptiveEncoderPlan.fromJson(Map<String, Object?> json) {
    return AdaptiveEncoderPlan(
      request: AdaptiveEncoderRequest.fromJson(
        _asMap(json['request'], 'plan.request'),
      ),
      selected: HardwareEncoderCapability.fromJson(
        _asMap(json['selected'], 'plan.selected'),
      ),
      ffmpegArgs: _requireStringList(json['ffmpegArgs'], 'plan.ffmpegArgs'),
      pixelFormat: _requireString(json['pixelFormat'], 'plan.pixelFormat'),
      usedFallback: _requireBool(json['usedFallback'], 'plan.usedFallback'),
      fallbackReasonZh: _optionalString(
        json['fallbackReasonZh'],
        'plan.fallbackReasonZh',
      ),
      fallbackReasonEn: _optionalString(
        json['fallbackReasonEn'],
        'plan.fallbackReasonEn',
      ),
      candidateChain: _requireStringList(
        json['candidateChain'],
        'plan.candidateChain',
      ),
      consideredEncoders: _requireStringList(
        json['consideredEncoders'],
        'plan.consideredEncoders',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AdaptiveEncoderPlan &&
      other.request == request &&
      other.selected == selected &&
      _listEquals(other.ffmpegArgs, ffmpegArgs) &&
      other.pixelFormat == pixelFormat &&
      other.usedFallback == usedFallback &&
      other.fallbackReasonZh == fallbackReasonZh &&
      other.fallbackReasonEn == fallbackReasonEn &&
      _listEquals(other.candidateChain, candidateChain) &&
      _listEquals(other.consideredEncoders, consideredEncoders);

  @override
  int get hashCode => Object.hash(
    request,
    selected,
    Object.hashAll(ffmpegArgs),
    pixelFormat,
    usedFallback,
    fallbackReasonZh,
    fallbackReasonEn,
    Object.hashAll(candidateChain),
    Object.hashAll(consideredEncoders),
  );
}

/// Pure planner. Callers capture FFmpeg help text themselves; this class
/// never touches the filesystem or a process.
final class AdaptiveEncoderPlanner {
  const AdaptiveEncoderPlanner();

  HardwareCodecProbeResult parseProbe({
    required String encodersText,
    required String hwaccelsText,
  }) => HardwareCodecProbeResult.parse(
    encodersText: encodersText,
    hwaccelsText: hwaccelsText,
  );

  AdaptiveEncoderPlan plan({
    required HardwareCodecProbeResult probe,
    required AdaptiveEncoderRequest request,
  }) {
    final considered = _consideredEncoders(probe, request);
    final eligible = [
      for (final encoder in considered)
        if (_isEligible(encoder, request)) encoder,
    ];
    if (eligible.isEmpty) {
      throw HardwareCodecPlannerException(
        'NO_ENCODER_AVAILABLE',
        _noEncoderDetail(request, considered),
      );
    }
    final selected = eligible.first;
    final usedFallback = _usedFallback(selected, request);
    final reasons = usedFallback
        ? _fallbackReasons(
            selected: selected,
            request: request,
            considered: considered,
          )
        : (zh: null, en: null);
    final pixelFormat = _pixelFormat(selected, request);
    return AdaptiveEncoderPlan(
      request: request,
      selected: selected,
      ffmpegArgs: _ffmpegArgs(selected, request, pixelFormat),
      pixelFormat: pixelFormat,
      usedFallback: usedFallback,
      fallbackReasonZh: reasons.zh,
      fallbackReasonEn: reasons.en,
      candidateChain: [for (final encoder in eligible) encoder.name],
      consideredEncoders: [for (final encoder in considered) encoder.name],
    );
  }

  AdaptiveEncoderPlan planFromProbeTexts({
    required String encodersText,
    required String hwaccelsText,
    required AdaptiveEncoderRequest request,
  }) {
    return plan(
      probe: parseProbe(encodersText: encodersText, hwaccelsText: hwaccelsText),
      request: request,
    );
  }
}

List<HardwareEncoderCapability> _consideredEncoders(
  HardwareCodecProbeResult probe,
  AdaptiveEncoderRequest request,
) {
  final backends = request.platform.preferredBackends;
  final backendRank = <HardwareCodecBackend, int>{
    for (var i = 0; i < backends.length; i++) backends[i]: i,
  };

  bool allowedBackend(HardwareEncoderCapability encoder) {
    return backendRank.containsKey(encoder.backend);
  }

  bool inFamily(HardwareEncoderCapability encoder, VideoCodecFamily family) {
    return encoder.family == family;
  }

  final primary = probe.encoders
      .where((encoder) => inFamily(encoder, request.targetCodec))
      .where(allowedBackend)
      .toList();

  // Alpha cannot be carried by H.264 / HEVC. When requested, also consider
  // the official alpha-capable software encoders if they were probed.
  final extras = <HardwareEncoderCapability>[];
  if (request.requireAlpha &&
      (request.targetCodec == VideoCodecFamily.h264 ||
          request.targetCodec == VideoCodecFamily.hevc)) {
    for (final name in const ['prores_ks', 'libvpx-vp9']) {
      final encoder = probe.encoderNamed(name);
      if (encoder != null &&
          allowedBackend(encoder) &&
          extras.every((item) => item.name != encoder.name) &&
          primary.every((item) => item.name != encoder.name)) {
        extras.add(encoder);
      }
    }
  }

  final all = [...primary, ...extras];
  all.sort((a, b) {
    final backendCmp = (backendRank[a.backend] ?? 99).compareTo(
      backendRank[b.backend] ?? 99,
    );
    if (backendCmp != 0) return backendCmp;
    final familyCmp = _familyPreference(
      request,
      a.family,
    ).compareTo(_familyPreference(request, b.family));
    if (familyCmp != 0) return familyCmp;
    return officialEncoderOrder
        .indexOf(a.name)
        .compareTo(officialEncoderOrder.indexOf(b.name));
  });
  return all;
}

int _familyPreference(AdaptiveEncoderRequest request, VideoCodecFamily family) {
  if (family == request.targetCodec) return 0;
  if (family == VideoCodecFamily.prores) return 1;
  if (family == VideoCodecFamily.vp9) return 2;
  return 3;
}

bool _isEligible(
  HardwareEncoderCapability encoder,
  AdaptiveEncoderRequest request,
) {
  if (request.failedEncoders.contains(encoder.name)) return false;
  if (request.require10Bit && !encoder.supports10Bit) return false;
  if (request.requireAlpha && !encoder.supportsAlpha) return false;
  return true;
}

bool _usedFallback(
  HardwareEncoderCapability selected,
  AdaptiveEncoderRequest request,
) {
  if (!selected.isHardware) return true;
  if (selected.family != request.targetCodec) return true;
  return false;
}

({String zh, String en}) _fallbackReasons({
  required HardwareEncoderCapability selected,
  required AdaptiveEncoderRequest request,
  required List<HardwareEncoderCapability> considered,
}) {
  final failed = [
    for (final encoder in considered)
      if (request.failedEncoders.contains(encoder.name)) encoder.name,
  ];
  if (failed.isNotEmpty) {
    final joined = failed.join(', ');
    return (
      zh: '硬件编码器 $joined 运行失败，已回退到软件编码器 ${selected.name}。',
      en: 'Hardware encoder $joined failed at runtime; fell back to software encoder ${selected.name}.',
    );
  }
  if (request.platform == TargetPlatformKind.web) {
    return (
      zh: 'Web 平台不提供硬件编码器，已回退到软件编码器 ${selected.name}。',
      en: 'The Web platform does not expose hardware encoders; fell back to software encoder ${selected.name}.',
    );
  }
  if (request.requireAlpha &&
      (selected.family != request.targetCodec ||
          considered.any(
            (encoder) =>
                encoder.isHardware &&
                encoder.family == request.targetCodec &&
                !encoder.supportsAlpha,
          ))) {
    return (
      zh: '目标编码器不支持 Alpha 透明通道，已回退到 ${selected.name}。',
      en: 'The requested encoder does not support an alpha channel; fell back to ${selected.name}.',
    );
  }
  if (request.require10Bit &&
      considered.any(
        (encoder) =>
            encoder.isHardware &&
            encoder.family == request.targetCodec &&
            !encoder.supports10Bit &&
            !request.failedEncoders.contains(encoder.name),
      )) {
    return (
      zh: '所选硬件编码器不支持 10-bit，已回退到软件编码器 ${selected.name}。',
      en: 'The preferred hardware encoder does not support 10-bit; fell back to software encoder ${selected.name}.',
    );
  }
  return (
    zh: '探测结果中没有可用的硬件编码器，已回退到软件编码器 ${selected.name}。',
    en: 'No usable hardware encoder was advertised; fell back to software encoder ${selected.name}.',
  );
}

String _noEncoderDetail(
  AdaptiveEncoderRequest request,
  List<HardwareEncoderCapability> considered,
) {
  final constraints = <String>[
    'codec=${request.targetCodec.id}',
    'platform=${request.platform.id}',
    if (request.require10Bit) 'require10Bit',
    if (request.requireAlpha) 'requireAlpha',
    if (request.failedEncoders.isNotEmpty)
      'failed=${(request.failedEncoders.toList()..sort()).join(",")}',
    if (considered.isNotEmpty)
      'considered=${considered.map((encoder) => encoder.name).join(",")}',
  ];
  return 'no encoder satisfies ${constraints.join(' ')}';
}

String _pixelFormat(
  HardwareEncoderCapability encoder,
  AdaptiveEncoderRequest request,
) {
  if (request.requireAlpha && encoder.supportsAlpha) {
    if (encoder.family == VideoCodecFamily.prores) return 'yuva444p10le';
    if (request.require10Bit) return 'yuva420p10le';
    return 'yuva420p';
  }
  if (encoder.family == VideoCodecFamily.prores) return 'yuv422p10le';
  if (request.require10Bit && encoder.supports10Bit) {
    switch (encoder.backend) {
      case HardwareCodecBackend.nvenc:
      case HardwareCodecBackend.qsv:
      case HardwareCodecBackend.vaapi:
      case HardwareCodecBackend.videotoolbox:
      case HardwareCodecBackend.amf:
        return 'p010le';
      case HardwareCodecBackend.mediacodec:
      case HardwareCodecBackend.software:
        return 'yuv420p10le';
    }
  }
  switch (encoder.backend) {
    case HardwareCodecBackend.qsv:
    case HardwareCodecBackend.vaapi:
      return 'nv12';
    case HardwareCodecBackend.nvenc:
    case HardwareCodecBackend.videotoolbox:
    case HardwareCodecBackend.amf:
    case HardwareCodecBackend.mediacodec:
    case HardwareCodecBackend.software:
      return 'yuv420p';
  }
}

List<String> _ffmpegArgs(
  HardwareEncoderCapability encoder,
  AdaptiveEncoderRequest request,
  String pixelFormat,
) {
  return [
    '-c:v',
    encoder.name,
    '-pix_fmt',
    pixelFormat,
    ..._qualityArgs(encoder, request),
  ];
}

List<String> _qualityArgs(
  HardwareEncoderCapability encoder,
  AdaptiveEncoderRequest request,
) {
  final quality = request.quality;
  switch (encoder.name) {
    case 'libx264':
      return [
        '-preset',
        _x264Preset(quality),
        if (request.require10Bit) ...['-profile:v', 'high10'],
        '-crf',
        _x264Crf(quality),
      ];
    case 'libx265':
      return [
        '-preset',
        _x264Preset(quality),
        if (request.require10Bit) ...['-profile:v', 'main10'],
        '-crf',
        _x265Crf(quality),
      ];
    case 'libvpx-vp9':
      return [
        '-deadline',
        quality == EncodeQualityTier.master ? 'best' : 'good',
        '-cpu-used',
        _vp9CpuUsed(quality),
        '-crf',
        _vp9Crf(quality),
        '-b:v',
        '0',
        if (request.requireAlpha) ...['-auto-alt-ref', '0'],
        if (request.require10Bit) ...['-profile:v', '2'],
      ];
    case 'prores_ks':
    case 'prores_videotoolbox':
      return ['-profile:v', '${_proresProfile(quality, request.requireAlpha)}'];
    case 'h264_nvenc':
    case 'hevc_nvenc':
      return [
        '-preset',
        _nvencPreset(quality),
        '-rc',
        'vbr',
        '-cq',
        _nvencCq(quality),
        if (request.require10Bit &&
            encoder.family == VideoCodecFamily.hevc) ...[
          '-profile:v',
          'main10',
        ],
      ];
    case 'h264_qsv':
    case 'hevc_qsv':
    case 'vp9_qsv':
      return [
        '-preset',
        _qsvPreset(quality),
        '-global_quality',
        _qsvQuality(quality),
        if (request.require10Bit &&
            encoder.family != VideoCodecFamily.h264) ...[
          '-profile:v',
          'main10',
        ],
      ];
    case 'h264_vaapi':
    case 'hevc_vaapi':
    case 'vp9_vaapi':
      return [
        '-rc_mode',
        'CQP',
        '-qp',
        _vaapiQp(quality),
        if (request.require10Bit &&
            encoder.family != VideoCodecFamily.h264) ...[
          '-profile:v',
          'main10',
        ],
      ];
    case 'h264_amf':
    case 'hevc_amf':
      return [
        '-quality',
        _amfQuality(quality),
        '-rc',
        'cqp',
        '-qp_i',
        _amfQp(quality),
        if (request.require10Bit &&
            encoder.family == VideoCodecFamily.hevc) ...[
          '-profile:v',
          'main10',
        ],
      ];
    case 'h264_videotoolbox':
    case 'hevc_videotoolbox':
      return [
        '-q:v',
        _videotoolboxQuality(quality),
        if (request.require10Bit &&
            encoder.family == VideoCodecFamily.hevc) ...[
          '-profile:v',
          'main10',
        ],
      ];
    case 'h264_mediacodec':
    case 'hevc_mediacodec':
      return ['-b:v', _mediacodecBitrate(quality)];
    default:
      return const [];
  }
}

String _x264Preset(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return 'veryfast';
    case EncodeQualityTier.balanced:
      return 'medium';
    case EncodeQualityTier.high:
      return 'slow';
    case EncodeQualityTier.master:
      return 'veryslow';
  }
}

String _x264Crf(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return '23';
    case EncodeQualityTier.balanced:
      return '20';
    case EncodeQualityTier.high:
      return '18';
    case EncodeQualityTier.master:
      return '14';
  }
}

String _x265Crf(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return '28';
    case EncodeQualityTier.balanced:
      return '24';
    case EncodeQualityTier.high:
      return '20';
    case EncodeQualityTier.master:
      return '16';
  }
}

String _vp9CpuUsed(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return '5';
    case EncodeQualityTier.balanced:
      return '2';
    case EncodeQualityTier.high:
      return '1';
    case EncodeQualityTier.master:
      return '0';
  }
}

String _vp9Crf(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return '32';
    case EncodeQualityTier.balanced:
      return '28';
    case EncodeQualityTier.high:
      return '24';
    case EncodeQualityTier.master:
      return '18';
  }
}

int _proresProfile(EncodeQualityTier quality, bool requireAlpha) {
  if (requireAlpha) {
    return quality == EncodeQualityTier.master ? 5 : 4;
  }
  switch (quality) {
    case EncodeQualityTier.fast:
      return 0;
    case EncodeQualityTier.balanced:
      return 2;
    case EncodeQualityTier.high:
    case EncodeQualityTier.master:
      return 3;
  }
}

String _nvencPreset(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return 'p1';
    case EncodeQualityTier.balanced:
      return 'p4';
    case EncodeQualityTier.high:
      return 'p6';
    case EncodeQualityTier.master:
      return 'p7';
  }
}

String _nvencCq(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return '28';
    case EncodeQualityTier.balanced:
      return '23';
    case EncodeQualityTier.high:
      return '19';
    case EncodeQualityTier.master:
      return '15';
  }
}

String _qsvPreset(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return 'veryfast';
    case EncodeQualityTier.balanced:
      return 'medium';
    case EncodeQualityTier.high:
      return 'slow';
    case EncodeQualityTier.master:
      return 'veryslow';
  }
}

String _qsvQuality(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return '28';
    case EncodeQualityTier.balanced:
      return '23';
    case EncodeQualityTier.high:
      return '19';
    case EncodeQualityTier.master:
      return '15';
  }
}

String _vaapiQp(EncodeQualityTier quality) => _qsvQuality(quality);

String _amfQuality(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return 'speed';
    case EncodeQualityTier.balanced:
      return 'balanced';
    case EncodeQualityTier.high:
    case EncodeQualityTier.master:
      return 'quality';
  }
}

String _amfQp(EncodeQualityTier quality) => _qsvQuality(quality);

String _videotoolboxQuality(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return '65';
    case EncodeQualityTier.balanced:
      return '50';
    case EncodeQualityTier.high:
      return '40';
    case EncodeQualityTier.master:
      return '30';
  }
}

String _mediacodecBitrate(EncodeQualityTier quality) {
  switch (quality) {
    case EncodeQualityTier.fast:
      return '6M';
    case EncodeQualityTier.balanced:
      return '12M';
    case EncodeQualityTier.high:
      return '16M';
    case EncodeQualityTier.master:
      return '25M';
  }
}

final _videoEncoderLine = RegExp(r'^\s*V[A-Za-z.]{5}\s+(\S+)');
final _encoderName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]*$');
final _hwaccelName = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]*$');

List<String> _parseVideoEncoderNames(String text) {
  final names = <String>[];
  final seen = <String>{};
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final match = _videoEncoderLine.firstMatch(raw);
    if (match == null) continue;
    final name = match.group(1)!;
    if (name == '=' || !_encoderName.hasMatch(name)) continue;
    if (seen.add(name)) names.add(name);
  }
  return names;
}

List<String> _parseHwaccels(String text) {
  final items = <String>[];
  final seen = <String>{};
  for (final raw in text.split(RegExp(r'\r?\n'))) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final lower = line.toLowerCase();
    if (lower.startsWith('hardware acceleration')) continue;
    if (lower.startsWith('ffmpeg version')) continue;
    if (line.startsWith('-') || line.startsWith('[')) continue;
    if (!_hwaccelName.hasMatch(line)) continue;
    if (seen.add(line)) items.add(line);
  }
  return items;
}

Set<String> _normalizedFailed(Set<String> names) {
  final normalized = <String>{};
  final ordered = names.toList()..sort();
  for (final name in ordered) {
    if (name.trim().isEmpty) {
      throw const HardwareCodecPlannerException(
        'INVALID_REQUEST',
        'failedEncoders must not contain an empty name',
      );
    }
    normalized.add(name);
  }
  return normalized;
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

bool _setEquals<T>(Set<T> a, Set<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  return a.containsAll(b);
}

Map<String, Object?> _asMap(Object? value, String field) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw HardwareCodecPlannerException(
    'INVALID_JSON',
    '$field must be an object',
  );
}

List<Object?> _requireList(Object? value, String field) {
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw HardwareCodecPlannerException(
    'INVALID_JSON',
    '$field must be an array',
  );
}

List<String> _requireStringList(Object? value, String field) {
  final list = _requireList(value, field);
  return [
    for (var i = 0; i < list.length; i++) _requireString(list[i], '$field[$i]'),
  ];
}

String _requireString(Object? value, String field) {
  if (value is String) return value;
  throw HardwareCodecPlannerException(
    'INVALID_JSON',
    '$field must be a string, got $value',
  );
}

bool _requireBool(Object? value, String field) {
  if (value is bool) return value;
  throw HardwareCodecPlannerException(
    'INVALID_JSON',
    '$field must be a boolean, got $value',
  );
}

bool _optionalBool(Object? value, String field, {required bool defaultValue}) {
  if (value == null) return defaultValue;
  return _requireBool(value, field);
}

String? _optionalString(Object? value, String field) {
  if (value == null) return null;
  return _requireString(value, field);
}
