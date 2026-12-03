/// Increment 9.03 AI pipeline render compiler: compile already-admitted
/// AI / professional results into a deterministic FFmpeg argument list
/// and filter graph.
///
/// Web-safe: this library does not import the dart IO library. It does not run
/// FFmpeg, claim a completed export, or rewrite admitted 6.03 / 6.04 /
/// 7.02 / 8.01 / 8.02 / 8.04 sources.
library;

/// Thrown when an [AiRenderPipelineSpec] or one of its sub-configs is
/// illegal, or when a path would be unsafe to splice into a filter graph.
final class AiPipelineRenderException implements Exception {
  const AiPipelineRenderException(this.code, [this.detail]);

  final String code;
  final String? detail;

  @override
  String toString() => detail == null ? code : '$code: $detail';
}

/// Official aspect presets for 7.02 / 6.03 reframe export.
enum AiAspectPreset {
  nineBySixteen('9:16', 9, 16),
  oneByOne('1:1', 1, 1),
  sixteenByNine('16:9', 16, 9),
  custom('custom', 0, 0);

  const AiAspectPreset(this.id, this.ratioWidth, this.ratioHeight);

  final String id;
  final int ratioWidth;
  final int ratioHeight;

  static AiAspectPreset fromId(String id) {
    for (final preset in values) {
      if (preset.id == id || preset.name == id) return preset;
    }
    throw AiPipelineRenderException(
      'INVALID_FRAME_SIZE',
      'unknown aspect preset: $id',
    );
  }
}

/// Pixel crop window `crop=w:h:x:y` (positive size, non-negative offset).
final class CropBox {
  CropBox({
    required this.width,
    required this.height,
    required this.x,
    required this.y,
  }) {
    if (width <= 0 || height <= 0) {
      throw const AiPipelineRenderException(
        'INVALID_CROP',
        'crop width and height must be positive',
      );
    }
    if (x < 0 || y < 0) {
      throw const AiPipelineRenderException(
        'INVALID_CROP',
        'crop offset must be non-negative',
      );
    }
  }

  final int width;
  final int height;
  final int x;
  final int y;

  String get filterFragment => 'crop=$width:$height:$x:$y';

  Map<String, Object?> toJson() => {
    'width': width,
    'height': height,
    'x': x,
    'y': y,
  };

  factory CropBox.fromJson(Map<String, Object?> json) => CropBox(
    width: _requireInt(json['width'], 'crop.width', min: 1),
    height: _requireInt(json['height'], 'crop.height', min: 1),
    x: _requireInt(json['x'], 'crop.x', min: 0),
    y: _requireInt(json['y'], 'crop.y', min: 0),
  );

  @override
  bool operator ==(Object other) =>
      other is CropBox &&
      other.width == width &&
      other.height == height &&
      other.x == x &&
      other.y == y;

  @override
  int get hashCode => Object.hash(width, height, x, y);
}

/// Even target export frame size, optionally tagged with an aspect preset.
final class TargetFrameSize {
  TargetFrameSize({
    required this.width,
    required this.height,
    this.preset = AiAspectPreset.custom,
  }) {
    if (width <= 0 || height <= 0) {
      throw const AiPipelineRenderException(
        'INVALID_FRAME_SIZE',
        'target width and height must be positive',
      );
    }
    if (width.isOdd || height.isOdd) {
      throw AiPipelineRenderException(
        'INVALID_FRAME_SIZE',
        'target resolution must be even, got ${width}x$height',
      );
    }
    if (preset != AiAspectPreset.custom) {
      final expected = width * preset.ratioHeight;
      final actual = height * preset.ratioWidth;
      if (expected != actual) {
        throw AiPipelineRenderException(
          'INVALID_FRAME_SIZE',
          'target ${width}x$height does not match preset ${preset.id}',
        );
      }
    }
  }

  factory TargetFrameSize.nineBySixteen({required int width, int? height}) {
    final resolved = height ?? _scaleEven(width, 16, 9);
    return TargetFrameSize(
      width: width,
      height: resolved,
      preset: AiAspectPreset.nineBySixteen,
    );
  }

  factory TargetFrameSize.oneByOne({required int size}) => TargetFrameSize(
    width: size,
    height: size,
    preset: AiAspectPreset.oneByOne,
  );

  factory TargetFrameSize.sixteenByNine({required int width, int? height}) {
    final resolved = height ?? _scaleEven(width, 9, 16);
    return TargetFrameSize(
      width: width,
      height: resolved,
      preset: AiAspectPreset.sixteenByNine,
    );
  }

  factory TargetFrameSize.custom({required int width, required int height}) =>
      TargetFrameSize(
        width: width,
        height: height,
        preset: AiAspectPreset.custom,
      );

  final int width;
  final int height;
  final AiAspectPreset preset;

  String get filterFragment => 'scale=$width:$height';

  Map<String, Object?> toJson() => {
    'preset': preset.id,
    'width': width,
    'height': height,
  };

  factory TargetFrameSize.fromJson(Map<String, Object?> json) {
    final preset = AiAspectPreset.fromId(
      _requireString(json['preset'] ?? 'custom', 'target.preset'),
    );
    return TargetFrameSize(
      width: _requireInt(json['width'], 'target.width', min: 1),
      height: _requireInt(json['height'], 'target.height', min: 1),
      preset: preset,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TargetFrameSize &&
      other.width == width &&
      other.height == height &&
      other.preset == preset;

  @override
  int get hashCode => Object.hash(width, height, preset);
}

/// 7.02 / 6.03 subject-tracking reframe: crop box plus target frame size.
final class ReframeSpec {
  ReframeSpec({required this.crop, required this.target});

  final CropBox crop;
  final TargetFrameSize target;

  String get filterFragment =>
      '${crop.filterFragment},${target.filterFragment}';

  Map<String, Object?> toJson() => {
    'crop': crop.toJson(),
    'target': target.toJson(),
  };

  factory ReframeSpec.fromJson(Map<String, Object?> json) => ReframeSpec(
    crop: CropBox.fromJson(_asMap(json['crop'], 'reframe.crop')),
    target: TargetFrameSize.fromJson(_asMap(json['target'], 'reframe.target')),
  );

  @override
  bool operator ==(Object other) =>
      other is ReframeSpec && other.crop == crop && other.target == target;

  @override
  int get hashCode => Object.hash(crop, target);
}

/// How an 8.01 portrait-matte product is wired into the program picture.
enum PortraitMatteSourceMode {
  replaceMain,
  overlay;

  static PortraitMatteSourceMode fromId(String id) {
    for (final mode in values) {
      if (mode.name == id) return mode;
    }
    throw AiPipelineRenderException(
      'INVALID_OVERLAY',
      'unknown portrait matte mode: $id',
    );
  }
}

/// 8.01 portrait-matte product used as the main video or as an overlay.
final class PortraitMatteSpec {
  PortraitMatteSpec({
    required this.path,
    required this.mode,
    this.overlayX = 0,
    this.overlayY = 0,
    this.overlayWidth,
    this.overlayHeight,
  }) {
    AiPipelineRenderCompiler.validatePath(path, 'portraitMatte.path');
    if (mode == PortraitMatteSourceMode.overlay) {
      if ((overlayWidth == null) != (overlayHeight == null)) {
        throw const AiPipelineRenderException(
          'INVALID_OVERLAY',
          'overlay width and height must be provided together',
        );
      }
      if (overlayWidth != null && (overlayWidth! <= 0 || overlayHeight! <= 0)) {
        throw const AiPipelineRenderException(
          'INVALID_OVERLAY',
          'overlay scale size must be positive',
        );
      }
    }
  }

  final String path;
  final PortraitMatteSourceMode mode;
  final int overlayX;
  final int overlayY;
  final int? overlayWidth;
  final int? overlayHeight;

  bool get hasOverlayScale => overlayWidth != null && overlayHeight != null;

  Map<String, Object?> toJson() => {
    'path': path,
    'mode': mode.name,
    'overlayX': overlayX,
    'overlayY': overlayY,
    'overlayWidth': overlayWidth,
    'overlayHeight': overlayHeight,
  };

  factory PortraitMatteSpec.fromJson(Map<String, Object?> json) =>
      PortraitMatteSpec(
        path: _requireString(json['path'], 'portraitMatte.path'),
        mode: PortraitMatteSourceMode.fromId(
          _requireString(json['mode'], 'portraitMatte.mode'),
        ),
        overlayX: json['overlayX'] == null
            ? 0
            : _requireInt(json['overlayX'], 'portraitMatte.overlayX'),
        overlayY: json['overlayY'] == null
            ? 0
            : _requireInt(json['overlayY'], 'portraitMatte.overlayY'),
        overlayWidth: json['overlayWidth'] == null
            ? null
            : _requireInt(
                json['overlayWidth'],
                'portraitMatte.overlayWidth',
                min: 1,
              ),
        overlayHeight: json['overlayHeight'] == null
            ? null
            : _requireInt(
                json['overlayHeight'],
                'portraitMatte.overlayHeight',
                min: 1,
              ),
      );

  @override
  bool operator ==(Object other) =>
      other is PortraitMatteSpec &&
      other.path == path &&
      other.mode == mode &&
      other.overlayX == overlayX &&
      other.overlayY == overlayY &&
      other.overlayWidth == overlayWidth &&
      other.overlayHeight == overlayHeight;

  @override
  int get hashCode =>
      Object.hash(path, mode, overlayX, overlayY, overlayWidth, overlayHeight);
}

/// 6.04 platform loudness / true-peak plan used as a `loudnorm` filter.
final class PlatformLoudnessSpec {
  PlatformLoudnessSpec({
    required this.integratedLufs,
    this.truePeakDbTp = defaultTruePeakDbTp,
    this.lra = defaultLra,
    this.presetId,
  }) {
    if (!_isFinite(integratedLufs) ||
        integratedLufs < minIntegratedLufs ||
        integratedLufs > maxIntegratedLufs) {
      throw AiPipelineRenderException(
        'INVALID_LOUDNESS',
        'integrated LUFS must be in [$minIntegratedLufs, $maxIntegratedLufs], '
            'got $integratedLufs',
      );
    }
    if (!_isFinite(truePeakDbTp) ||
        truePeakDbTp < minTruePeakDbTp ||
        truePeakDbTp > maxTruePeakDbTp) {
      throw AiPipelineRenderException(
        'INVALID_LOUDNESS',
        'true peak must be in [$minTruePeakDbTp, $maxTruePeakDbTp] dBTP, '
            'got $truePeakDbTp',
      );
    }
    if (!_isFinite(lra) || lra < minLra || lra > maxLra) {
      throw AiPipelineRenderException(
        'INVALID_LOUDNESS',
        'LRA must be in [$minLra, $maxLra], got $lra',
      );
    }
  }

  /// YouTube (−14 LUFS, −1.0 dBTP, LRA 11).
  static final youtube = PlatformLoudnessSpec(
    integratedLufs: -14,
    truePeakDbTp: defaultTruePeakDbTp,
    lra: defaultLra,
    presetId: 'youtube',
  );

  /// Apple Podcasts (−16 LUFS, −1.0 dBTP, LRA 11).
  static final applePodcasts = PlatformLoudnessSpec(
    integratedLufs: -16,
    truePeakDbTp: defaultTruePeakDbTp,
    lra: defaultLra,
    presetId: 'apple-podcasts',
  );

  /// EBU R128 (−23 LUFS, −1.0 dBTP, LRA 11).
  static final ebuR128 = PlatformLoudnessSpec(
    integratedLufs: -23,
    truePeakDbTp: defaultTruePeakDbTp,
    lra: defaultLra,
    presetId: 'ebu-r128',
  );

  static List<PlatformLoudnessSpec> get catalog => [
    youtube,
    applePodcasts,
    ebuR128,
  ];

  static const defaultTruePeakDbTp = -1.0;
  static const defaultLra = 11.0;
  static const minIntegratedLufs = -70.0;
  static const maxIntegratedLufs = 0.0;
  static const minTruePeakDbTp = -9.0;
  static const maxTruePeakDbTp = 0.0;
  static const minLra = 1.0;
  static const maxLra = 50.0;

  final double integratedLufs;
  final double truePeakDbTp;
  final double lra;
  final String? presetId;

  static const _presets = <String, List<double>>{
    'youtube': [-14.0, defaultTruePeakDbTp, defaultLra],
    'apple-podcasts': [-16.0, defaultTruePeakDbTp, defaultLra],
    'applePodcasts': [-16.0, defaultTruePeakDbTp, defaultLra],
    'ebu-r128': [-23.0, defaultTruePeakDbTp, defaultLra],
    'ebuR128': [-23.0, defaultTruePeakDbTp, defaultLra],
  };

  /// Looks up a 6.04 catalog preset; [truePeakDbTp] may override the default.
  factory PlatformLoudnessSpec.preset(
    String id, {
    double? truePeakDbTp,
    double? lra,
  }) {
    final values = _presets[id];
    if (values == null) {
      throw AiPipelineRenderException(
        'INVALID_LOUDNESS',
        'unknown platform loudness preset: $id',
      );
    }
    final canonicalId = switch (id) {
      'applePodcasts' => 'apple-podcasts',
      'ebuR128' => 'ebu-r128',
      _ => id,
    };
    return PlatformLoudnessSpec(
      integratedLufs: values[0],
      truePeakDbTp: truePeakDbTp ?? values[1],
      lra: lra ?? values[2],
      presetId: canonicalId,
    );
  }

  /// Deterministic `loudnorm=I=...:TP=...:LRA=...` fragment.
  String get filterString =>
      'loudnorm=I=${_formatLufs(integratedLufs)}'
      ':TP=${_formatTruePeak(truePeakDbTp)}'
      ':LRA=${_formatLufs(lra)}';

  PlatformLoudnessSpec withTruePeak(double truePeakDbTp) =>
      PlatformLoudnessSpec(
        integratedLufs: integratedLufs,
        truePeakDbTp: truePeakDbTp,
        lra: lra,
        presetId: presetId,
      );

  Map<String, Object?> toJson() => {
    'presetId': presetId,
    'integratedLufs': integratedLufs,
    'truePeakDbTp': truePeakDbTp,
    'lra': lra,
  };

  factory PlatformLoudnessSpec.fromJson(Map<String, Object?> json) {
    final presetRaw = json['presetId'] ?? json['preset'];
    if (presetRaw != null &&
        presetRaw.toString().isNotEmpty &&
        presetRaw.toString() != 'custom') {
      return PlatformLoudnessSpec.preset(
        presetRaw.toString(),
        truePeakDbTp: json['truePeakDbTp'] == null
            ? null
            : _requireDouble(json['truePeakDbTp'], 'loudness.truePeakDbTp'),
        lra: json['lra'] == null
            ? null
            : _requireDouble(json['lra'], 'loudness.lra'),
      );
    }
    return PlatformLoudnessSpec(
      integratedLufs: _requireDouble(
        json['integratedLufs'],
        'loudness.integratedLufs',
      ),
      truePeakDbTp: json['truePeakDbTp'] == null
          ? defaultTruePeakDbTp
          : _requireDouble(json['truePeakDbTp'], 'loudness.truePeakDbTp'),
      lra: json['lra'] == null
          ? defaultLra
          : _requireDouble(json['lra'], 'loudness.lra'),
      presetId: presetRaw?.toString(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PlatformLoudnessSpec &&
      other.integratedLufs == integratedLufs &&
      other.truePeakDbTp == truePeakDbTp &&
      other.lra == lra &&
      other.presetId == presetId;

  @override
  int get hashCode => Object.hash(integratedLufs, truePeakDbTp, lra, presetId);
}

/// 8.02 denoised voice track that replaces the program audio.
final class VoiceReplaceSpec {
  VoiceReplaceSpec({required this.denoisedAudioPath}) {
    AiPipelineRenderCompiler.validatePath(
      denoisedAudioPath,
      'voiceReplace.denoisedAudioPath',
    );
  }

  final String denoisedAudioPath;

  Map<String, Object?> toJson() => {'denoisedAudioPath': denoisedAudioPath};

  factory VoiceReplaceSpec.fromJson(Map<String, Object?> json) =>
      VoiceReplaceSpec(
        denoisedAudioPath: _requireString(
          json['denoisedAudioPath'],
          'voiceReplace.denoisedAudioPath',
        ),
      );

  @override
  bool operator ==(Object other) =>
      other is VoiceReplaceSpec && other.denoisedAudioPath == denoisedAudioPath;

  @override
  int get hashCode => denoisedAudioPath.hashCode;
}

/// Subtitle container used with the `ass` / `subtitles` filters or soft mux.
enum SubtitleFormat {
  ass,
  srt;

  static SubtitleFormat fromId(String id) {
    final normalized = id.toLowerCase();
    for (final format in values) {
      if (format.name == normalized) return format;
    }
    throw AiPipelineRenderException(
      'INVALID_SUBTITLE',
      'unknown subtitle format: $id',
    );
  }
}

/// Hard-burn into the picture, or mux as a soft MP4 `mov_text` stream.
enum SubtitleMuxMode {
  hardBurn,
  softMux;

  static SubtitleMuxMode fromId(String id) {
    for (final mode in values) {
      if (mode.name == id) return mode;
    }
    throw AiPipelineRenderException(
      'INVALID_SUBTITLE',
      'unknown subtitle mux mode: $id',
    );
  }
}

/// 8.04 bilingual ASS / SRT subtitle burn or soft-mux request.
final class SubtitleSpec {
  SubtitleSpec({required this.path, required this.format, required this.mode}) {
    AiPipelineRenderCompiler.validatePath(path, 'subtitle.path');
  }

  final String path;
  final SubtitleFormat format;
  final SubtitleMuxMode mode;

  /// `ass` for ASS hard-burn, `subtitles` for SRT (and other text) hard-burn.
  String get hardBurnFilterName =>
      format == SubtitleFormat.ass ? 'ass' : 'subtitles';

  Map<String, Object?> toJson() => {
    'path': path,
    'format': format.name,
    'mode': mode.name,
  };

  factory SubtitleSpec.fromJson(Map<String, Object?> json) => SubtitleSpec(
    path: _requireString(json['path'], 'subtitle.path'),
    format: SubtitleFormat.fromId(
      _requireString(json['format'], 'subtitle.format'),
    ),
    mode: SubtitleMuxMode.fromId(_requireString(json['mode'], 'subtitle.mode')),
  );

  @override
  bool operator ==(Object other) =>
      other is SubtitleSpec &&
      other.path == path &&
      other.format == format &&
      other.mode == mode;

  @override
  int get hashCode => Object.hash(path, format, mode);
}

/// Video / audio encode defaults used at the end of the argv list.
final class AiRenderEncodeSpec {
  AiRenderEncodeSpec({
    this.videoCodec = 'libx264',
    this.audioCodec = 'aac',
    this.container = 'mp4',
    this.pixelFormat = 'yuv420p',
    this.audioSampleRate = 48000,
    this.videoBitrateKbps,
    this.audioBitrateKbps,
    this.videoPreset,
    this.faststart = true,
  }) {
    _validateToken(videoCodec, 'encode.videoCodec');
    _validateToken(audioCodec, 'encode.audioCodec');
    _validateToken(container, 'encode.container');
    _validateToken(pixelFormat, 'encode.pixelFormat');
    if (audioSampleRate < 8000 || audioSampleRate > 192000) {
      throw AiPipelineRenderException(
        'INVALID_ENCODE',
        'audio sample rate must be in [8000, 192000], got $audioSampleRate',
      );
    }
    if (videoBitrateKbps != null && videoBitrateKbps! <= 0) {
      throw const AiPipelineRenderException(
        'INVALID_ENCODE',
        'video bitrate must be positive when set',
      );
    }
    if (audioBitrateKbps != null && audioBitrateKbps! <= 0) {
      throw const AiPipelineRenderException(
        'INVALID_ENCODE',
        'audio bitrate must be positive when set',
      );
    }
    if (videoPreset != null) {
      _validateToken(videoPreset!, 'encode.videoPreset');
    }
  }

  static final defaults = AiRenderEncodeSpec();

  final String videoCodec;
  final String audioCodec;
  final String container;
  final String pixelFormat;
  final int audioSampleRate;
  final int? videoBitrateKbps;
  final int? audioBitrateKbps;
  final String? videoPreset;
  final bool faststart;

  Map<String, Object?> toJson() => {
    'videoCodec': videoCodec,
    'audioCodec': audioCodec,
    'container': container,
    'pixelFormat': pixelFormat,
    'audioSampleRate': audioSampleRate,
    'videoBitrateKbps': videoBitrateKbps,
    'audioBitrateKbps': audioBitrateKbps,
    'videoPreset': videoPreset,
    'faststart': faststart,
  };

  factory AiRenderEncodeSpec.fromJson(Map<String, Object?> json) =>
      AiRenderEncodeSpec(
        videoCodec: json['videoCodec'] == null
            ? 'libx264'
            : _requireString(json['videoCodec'], 'encode.videoCodec'),
        audioCodec: json['audioCodec'] == null
            ? 'aac'
            : _requireString(json['audioCodec'], 'encode.audioCodec'),
        container: json['container'] == null
            ? 'mp4'
            : _requireString(json['container'], 'encode.container'),
        pixelFormat: json['pixelFormat'] == null
            ? 'yuv420p'
            : _requireString(json['pixelFormat'], 'encode.pixelFormat'),
        audioSampleRate: json['audioSampleRate'] == null
            ? 48000
            : _requireInt(
                json['audioSampleRate'],
                'encode.audioSampleRate',
                min: 8000,
                max: 192000,
              ),
        videoBitrateKbps: json['videoBitrateKbps'] == null
            ? null
            : _requireInt(
                json['videoBitrateKbps'],
                'encode.videoBitrateKbps',
                min: 1,
              ),
        audioBitrateKbps: json['audioBitrateKbps'] == null
            ? null
            : _requireInt(
                json['audioBitrateKbps'],
                'encode.audioBitrateKbps',
                min: 1,
              ),
        videoPreset: json['videoPreset'] == null
            ? null
            : _requireString(json['videoPreset'], 'encode.videoPreset'),
        faststart: json['faststart'] == null
            ? true
            : _requireBool(json['faststart'], 'encode.faststart'),
      );

  @override
  bool operator ==(Object other) =>
      other is AiRenderEncodeSpec &&
      other.videoCodec == videoCodec &&
      other.audioCodec == audioCodec &&
      other.container == container &&
      other.pixelFormat == pixelFormat &&
      other.audioSampleRate == audioSampleRate &&
      other.videoBitrateKbps == videoBitrateKbps &&
      other.audioBitrateKbps == audioBitrateKbps &&
      other.videoPreset == videoPreset &&
      other.faststart == faststart;

  @override
  int get hashCode => Object.hash(
    videoCodec,
    audioCodec,
    container,
    pixelFormat,
    audioSampleRate,
    videoBitrateKbps,
    audioBitrateKbps,
    videoPreset,
    faststart,
  );
}

/// Full 9.03 compile request. Any combination of the four AI capabilities
/// is legal; omitted capabilities are simply left out of the graph.
final class AiRenderPipelineSpec {
  AiRenderPipelineSpec({
    required this.inputVideoPath,
    required this.outputPath,
    this.inputAudioPath,
    this.reframe,
    this.portraitMatte,
    this.voiceReplace,
    this.loudness,
    this.subtitle,
    AiRenderEncodeSpec? encode,
  }) : encode = encode ?? AiRenderEncodeSpec.defaults {
    AiPipelineRenderCompiler.validatePath(inputVideoPath, 'inputVideoPath');
    AiPipelineRenderCompiler.validatePath(outputPath, 'outputPath');
    if (inputAudioPath != null) {
      AiPipelineRenderCompiler.validatePath(inputAudioPath!, 'inputAudioPath');
    }
  }

  final String inputVideoPath;
  final String outputPath;
  final String? inputAudioPath;
  final ReframeSpec? reframe;
  final PortraitMatteSpec? portraitMatte;
  final VoiceReplaceSpec? voiceReplace;
  final PlatformLoudnessSpec? loudness;
  final SubtitleSpec? subtitle;
  final AiRenderEncodeSpec encode;

  Map<String, Object?> toJson() => {
    'inputVideoPath': inputVideoPath,
    'outputPath': outputPath,
    'inputAudioPath': inputAudioPath,
    'reframe': reframe?.toJson(),
    'portraitMatte': portraitMatte?.toJson(),
    'voiceReplace': voiceReplace?.toJson(),
    'loudness': loudness?.toJson(),
    'subtitle': subtitle?.toJson(),
    'encode': encode.toJson(),
  };

  factory AiRenderPipelineSpec.fromJson(
    Map<String, Object?> json,
  ) => AiRenderPipelineSpec(
    inputVideoPath: _requireString(json['inputVideoPath'], 'inputVideoPath'),
    outputPath: _requireString(json['outputPath'], 'outputPath'),
    inputAudioPath: json['inputAudioPath'] == null
        ? null
        : _requireString(json['inputAudioPath'], 'inputAudioPath'),
    reframe: json['reframe'] == null
        ? null
        : ReframeSpec.fromJson(_asMap(json['reframe'], 'reframe')),
    portraitMatte: json['portraitMatte'] == null
        ? null
        : PortraitMatteSpec.fromJson(
            _asMap(json['portraitMatte'], 'portraitMatte'),
          ),
    voiceReplace: json['voiceReplace'] == null
        ? null
        : VoiceReplaceSpec.fromJson(
            _asMap(json['voiceReplace'], 'voiceReplace'),
          ),
    loudness: json['loudness'] == null
        ? null
        : PlatformLoudnessSpec.fromJson(_asMap(json['loudness'], 'loudness')),
    subtitle: json['subtitle'] == null
        ? null
        : SubtitleSpec.fromJson(_asMap(json['subtitle'], 'subtitle')),
    encode: json['encode'] == null
        ? null
        : AiRenderEncodeSpec.fromJson(_asMap(json['encode'], 'encode')),
  );

  @override
  bool operator ==(Object other) =>
      other is AiRenderPipelineSpec &&
      other.inputVideoPath == inputVideoPath &&
      other.outputPath == outputPath &&
      other.inputAudioPath == inputAudioPath &&
      other.reframe == reframe &&
      other.portraitMatte == portraitMatte &&
      other.voiceReplace == voiceReplace &&
      other.loudness == loudness &&
      other.subtitle == subtitle &&
      other.encode == encode;

  @override
  int get hashCode => Object.hash(
    inputVideoPath,
    outputPath,
    inputAudioPath,
    reframe,
    portraitMatte,
    voiceReplace,
    loudness,
    subtitle,
    encode,
  );
}

/// Structured compile result: argv, filter graph, mapped streams, audit meta.
final class AiPipelineCompileResult {
  const AiPipelineCompileResult({
    required this.args,
    required this.filterComplex,
    required this.mappedStreams,
    required this.metadata,
  });

  /// Deterministic FFmpeg arguments, not including the `ffmpeg` binary name.
  final List<String> args;

  /// Normalized `-filter_complex` graph (empty when no filters are needed).
  final String filterComplex;

  /// Values passed to `-map`, e.g. `[vout]`, `[aout]`, `2:s`.
  final List<String> mappedStreams;

  /// Audit metadata describing inputs, capabilities and graph labels.
  final Map<String, Object?> metadata;

  Map<String, Object?> toJson() => {
    'args': args,
    'filterComplex': filterComplex,
    'mappedStreams': mappedStreams,
    'metadata': metadata,
  };
}

/// Compiles an [AiRenderPipelineSpec] into a deterministic FFmpeg plan.
final class AiPipelineRenderCompiler {
  const AiPipelineRenderCompiler();

  /// Characters rejected in every path (NUL, C0 controls, DEL).
  static bool isForbiddenPathCodeUnit(int unit) =>
      unit == 0 || unit < 0x20 || unit == 0x7F;

  /// Rejects empty paths and NUL / control / newline characters.
  static void validatePath(String path, String field) {
    if (path.isEmpty) {
      throw AiPipelineRenderException('EMPTY_PATH', '$field must not be empty');
    }
    for (final unit in path.codeUnits) {
      if (isForbiddenPathCodeUnit(unit)) {
        throw AiPipelineRenderException(
          'INVALID_PATH',
          '$field contains a NUL, newline, or other control character',
        );
      }
    }
  }

  /// Escapes a path for use as an FFmpeg filtergraph option value.
  ///
  /// The caller must already have [validatePath] rejected illegal
  /// characters. Special filtergraph characters `\ : ' [ ] , ; =` are
  /// escaped with a backslash so they cannot inject extra filters.
  static String escapeFilterPath(String path, {String field = 'path'}) {
    validatePath(path, field);
    final buffer = StringBuffer();
    for (final unit in path.codeUnits) {
      final char = String.fromCharCode(unit);
      switch (char) {
        case r'\':
        case ':':
        case "'":
        case '[':
        case ']':
        case ',':
        case ';':
        case '=':
          buffer.write(r'\');
          buffer.write(char);
        default:
          buffer.write(char);
      }
    }
    return buffer.toString();
  }

  /// Compiles [spec] into argv, a filter graph, stream maps and metadata.
  AiPipelineCompileResult compile(AiRenderPipelineSpec spec) {
    final inputs = <_IndexedInput>[];

    void addInput(String path, String role) {
      validatePath(path, role);
      inputs.add(_IndexedInput(index: inputs.length, path: path, role: role));
    }

    addInput(spec.inputVideoPath, 'inputVideo');
    _IndexedInput? programAudio;
    if (spec.inputAudioPath != null && spec.voiceReplace == null) {
      addInput(spec.inputAudioPath!, 'inputAudio');
      programAudio = inputs.last;
    }
    _IndexedInput? matteInput;
    if (spec.portraitMatte != null) {
      addInput(spec.portraitMatte!.path, 'portraitMatte');
      matteInput = inputs.last;
    }
    _IndexedInput? voiceInput;
    if (spec.voiceReplace != null) {
      addInput(spec.voiceReplace!.denoisedAudioPath, 'denoisedAudio');
      voiceInput = inputs.last;
    }
    _IndexedInput? softSubInput;
    if (spec.subtitle != null &&
        spec.subtitle!.mode == SubtitleMuxMode.softMux) {
      addInput(spec.subtitle!.path, 'subtitle');
      softSubInput = inputs.last;
    }

    final videoFilters = <String>[];
    var videoLabel = _initialVideoLabel(
      matte: spec.portraitMatte,
      matteInput: matteInput,
    );

    if (spec.portraitMatte != null &&
        spec.portraitMatte!.mode == PortraitMatteSourceMode.overlay) {
      if (matteInput == null) {
        throw const AiPipelineRenderException(
          'INVALID_OVERLAY',
          'portrait matte overlay is missing an input',
        );
      }
      var foreground = '${matteInput.index}:v';
      if (spec.portraitMatte!.hasOverlayScale) {
        videoFilters.add(
          '[$foreground]scale=${spec.portraitMatte!.overlayWidth}:'
          '${spec.portraitMatte!.overlayHeight}[fg]',
        );
        foreground = 'fg';
      }
      videoFilters.add(
        '[$videoLabel][$foreground]overlay=${spec.portraitMatte!.overlayX}:'
        '${spec.portraitMatte!.overlayY}[ov]',
      );
      videoLabel = 'ov';
    }

    if (spec.reframe != null) {
      videoFilters.add('[$videoLabel]${spec.reframe!.filterFragment}[rf]');
      videoLabel = 'rf';
    }

    if (spec.subtitle != null &&
        spec.subtitle!.mode == SubtitleMuxMode.hardBurn) {
      final escaped = escapeFilterPath(
        spec.subtitle!.path,
        field: 'subtitle.path',
      );
      videoFilters.add(
        '[$videoLabel]${spec.subtitle!.hardBurnFilterName}='
        "filename='$escaped'[vsub]",
      );
      videoLabel = 'vsub';
    }

    final audioFilters = <String>[];
    late final String audioSource;
    if (voiceInput != null) {
      audioSource = '${voiceInput.index}:a';
    } else if (programAudio != null) {
      audioSource = '${programAudio.index}:a';
    } else {
      audioSource = '0:a';
    }

    var audioLabel = audioSource;
    if (spec.loudness != null) {
      audioFilters.add('[$audioSource]${spec.loudness!.filterString}[aout]');
      audioLabel = 'aout';
    }

    final filterComplex = [...videoFilters, ...audioFilters].join(';');

    final mappedStreams = <String>[
      _mapValue(videoLabel),
      _mapValue(audioLabel),
      if (softSubInput != null) '${softSubInput.index}:s',
    ];

    final args = <String>[
      '-y',
      '-nostdin',
      '-hide_banner',
      for (final input in inputs) ...['-i', input.path],
      if (filterComplex.isNotEmpty) ...['-filter_complex', filterComplex],
      for (final stream in mappedStreams) ...['-map', stream],
      '-c:v',
      spec.encode.videoCodec,
      '-pix_fmt',
      spec.encode.pixelFormat,
      if (spec.encode.videoPreset != null) ...[
        '-preset',
        spec.encode.videoPreset!,
      ],
      if (spec.encode.videoBitrateKbps != null) ...[
        '-b:v',
        '${spec.encode.videoBitrateKbps}k',
      ],
      '-c:a',
      spec.encode.audioCodec,
      '-ar',
      '${spec.encode.audioSampleRate}',
      if (spec.encode.audioBitrateKbps != null) ...[
        '-b:a',
        '${spec.encode.audioBitrateKbps}k',
      ],
      if (softSubInput != null) ...['-c:s', 'mov_text'],
      if (spec.encode.faststart && spec.encode.container == 'mp4') ...[
        '-movflags',
        '+faststart',
      ],
      spec.outputPath,
    ];

    final metadata = <String, Object?>{
      'version': 1,
      'capabilities': <String>[
        if (spec.reframe != null) 'reframe',
        if (spec.portraitMatte != null)
          'portraitMatte.${spec.portraitMatte!.mode.name}',
        if (spec.voiceReplace != null) 'voiceReplace',
        if (spec.loudness != null) 'loudness',
        if (spec.subtitle != null) 'subtitle.${spec.subtitle!.mode.name}',
      ],
      'inputs': [
        for (final input in inputs)
          {'index': input.index, 'role': input.role, 'path': input.path},
      ],
      'videoLabel': videoLabel,
      'audioLabel': audioLabel,
      'filterComplex': filterComplex,
      'mappedStreams': mappedStreams,
      if (spec.reframe != null) ...{
        'aspectPreset': spec.reframe!.target.preset.id,
        'targetWidth': spec.reframe!.target.width,
        'targetHeight': spec.reframe!.target.height,
        'crop': spec.reframe!.crop.toJson(),
      },
      if (spec.loudness != null) 'loudnorm': spec.loudness!.filterString,
      if (spec.subtitle != null) ...{
        'subtitleMode': spec.subtitle!.mode.name,
        'subtitleFormat': spec.subtitle!.format.name,
      },
      'encode': spec.encode.toJson(),
    };

    return AiPipelineCompileResult(
      args: List.unmodifiable(args),
      filterComplex: filterComplex,
      mappedStreams: List.unmodifiable(mappedStreams),
      metadata: Map.unmodifiable(metadata),
    );
  }
}

final class _IndexedInput {
  const _IndexedInput({
    required this.index,
    required this.path,
    required this.role,
  });

  final int index;
  final String path;
  final String role;
}

String _initialVideoLabel({
  required PortraitMatteSpec? matte,
  required _IndexedInput? matteInput,
}) {
  if (matte != null &&
      matte.mode == PortraitMatteSourceMode.replaceMain &&
      matteInput != null) {
    return '${matteInput.index}:v';
  }
  return '0:v';
}

String _mapValue(String label) => label.contains(':') ? label : '[$label]';

bool _isFinite(double value) => value.isFinite;

String _formatLufs(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return _trimTrailingZeros(value.toStringAsFixed(4));
}

String _formatTruePeak(double value) => value.toStringAsFixed(1);

String _trimTrailingZeros(String text) {
  if (!text.contains('.')) return text;
  var end = text.length;
  while (end > 0 && text.codeUnitAt(end - 1) == 0x30) {
    end--;
  }
  if (end > 0 && text.codeUnitAt(end - 1) == 0x2E) end--;
  return text.substring(0, end);
}

int _scaleEven(int width, int num, int den) {
  if (width % den != 0) {
    throw AiPipelineRenderException(
      'INVALID_FRAME_SIZE',
      'width $width is not divisible by $den, so the even target height '
          'cannot be computed exactly',
    );
  }
  final height = width * num ~/ den;
  if (height.isOdd) {
    throw AiPipelineRenderException(
      'INVALID_FRAME_SIZE',
      'computed target height $height is odd',
    );
  }
  return height;
}

void _validateToken(String value, String field) {
  if (value.isEmpty) {
    throw AiPipelineRenderException(
      'INVALID_ENCODE',
      '$field must not be empty',
    );
  }
  for (final unit in value.codeUnits) {
    if (AiPipelineRenderCompiler.isForbiddenPathCodeUnit(unit) ||
        unit == 0x20 ||
        unit == 0x3D || // =
        unit == 0x2C || // ,
        unit == 0x3B || // ;
        unit == 0x27) {
      throw AiPipelineRenderException(
        'INVALID_ENCODE',
        '$field contains an illegal character',
      );
    }
  }
}

Map<String, Object?> _asMap(Object? value, String field) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw AiPipelineRenderException('INVALID_JSON', '$field must be an object');
}

int _requireInt(Object? value, String field, {int? min, int? max}) {
  late final int parsed;
  if (value is int) {
    parsed = value;
  } else if (value is num && value == value.roundToDouble()) {
    parsed = value.round();
  } else {
    throw AiPipelineRenderException(
      'INVALID_JSON',
      '$field must be an integer, got $value',
    );
  }
  if (min != null && parsed < min) {
    throw AiPipelineRenderException(
      'INVALID_JSON',
      '$field must be >= $min, got $parsed',
    );
  }
  if (max != null && parsed > max) {
    throw AiPipelineRenderException(
      'INVALID_JSON',
      '$field must be <= $max, got $parsed',
    );
  }
  return parsed;
}

double _requireDouble(Object? value, String field) {
  if (value is num && value.isFinite) return value.toDouble();
  throw AiPipelineRenderException(
    'INVALID_JSON',
    '$field must be a finite number, got $value',
  );
}

String _requireString(Object? value, String field) {
  if (value is String) return value;
  throw AiPipelineRenderException(
    'INVALID_JSON',
    '$field must be a string, got $value',
  );
}

bool _requireBool(Object? value, String field) {
  if (value is bool) return value;
  throw AiPipelineRenderException(
    'INVALID_JSON',
    '$field must be a boolean, got $value',
  );
}
