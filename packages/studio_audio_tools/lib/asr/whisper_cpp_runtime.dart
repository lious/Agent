import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'transcription_job.dart';

/// Official pinned whisper.cpp source used by the Linux run path.
const officialWhisperCppVersion = '1.9.6';
const officialWhisperCppSourceRevision =
    '96ec4d9823e9d0211944172da35f9f29134af990';
const officialWhisperCppRepo = 'https://github.com/ggml-org/whisper.cpp';

/// Default locations for the official Linux runner. The binary lives
/// outside production weight storage and is not a second downloader.
const defaultStudioWhisperRunPaths = [
  '/workspace/toolchains/whisper.cpp/build/bin/studio-whisper-run',
];

/// One decoded token or word from whisper.cpp token timestamps.
final class WhisperCppToken {
  WhisperCppToken({
    required this.text,
    required this.t0Ms,
    required this.t1Ms,
    required this.p,
  });

  final String text;
  final int t0Ms, t1Ms;
  final double p;

  factory WhisperCppToken.fromJson(Map<String, dynamic> json) {
    return WhisperCppToken(
      text: json['text'] as String? ?? '',
      t0Ms: (json['t0Ms'] as num?)?.round() ?? 0,
      t1Ms: (json['t1Ms'] as num?)?.round() ?? 0,
      p: (json['p'] as num?)?.toDouble() ?? 0,
    );
  }
}

/// One forced-aligned word from the official energy-island pass
/// (Increment 4.47 / ADR 0330). Times are milliseconds in the window.
final class WhisperCppWord {
  WhisperCppWord({
    required this.text,
    required this.t0Ms,
    required this.t1Ms,
    required this.rawT0Ms,
    required this.rawT1Ms,
    required this.fromIsland,
  });

  final String text;
  final int t0Ms, t1Ms, rawT0Ms, rawT1Ms;
  final bool fromIsland;

  factory WhisperCppWord.fromJson(Map<String, dynamic> json) {
    return WhisperCppWord(
      text: json['text'] as String? ?? '',
      t0Ms: (json['t0Ms'] as num?)?.round() ?? 0,
      t1Ms: (json['t1Ms'] as num?)?.round() ?? 0,
      rawT0Ms: (json['rawT0Ms'] as num?)?.round() ?? (json['t0Ms'] as num?)?.round() ?? 0,
      rawT1Ms: (json['rawT1Ms'] as num?)?.round() ?? (json['t1Ms'] as num?)?.round() ?? 0,
      fromIsland: json['fromIsland'] as bool? ?? false,
    );
  }
}

final class WhisperCppSegment {
  WhisperCppSegment({
    required this.text,
    required this.t0Ms,
    required this.t1Ms,
    required this.noSpeechProb,
    required this.tokens,
  });

  final String text;
  final int t0Ms, t1Ms;
  final double noSpeechProb;
  final List<WhisperCppToken> tokens;

  factory WhisperCppSegment.fromJson(Map<String, dynamic> json) {
    return WhisperCppSegment(
      text: json['text'] as String? ?? '',
      t0Ms: (json['t0Ms'] as num?)?.round() ?? 0,
      t1Ms: (json['t1Ms'] as num?)?.round() ?? 0,
      noSpeechProb: (json['noSpeechProb'] as num?)?.toDouble() ?? 0,
      tokens: [
        for (final item in json['tokens'] as List? ?? const [])
          WhisperCppToken.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
    );
  }
}

final class WhisperCppWindow {
  WhisperCppWindow({
    required this.startSample,
    required this.endSample,
    required this.text,
    required this.rawText,
    required this.language,
    required this.maxNoSpeechProb,
    required this.rms,
    required this.kind,
    required this.repetitive,
    required this.suspectedHallucination,
    required this.segments,
    this.words = const [],
    this.speechIslandCount = 0,
    this.wordForcedAlignment = '',
  });

  final int startSample, endSample;
  final String text, rawText, language, kind;
  final double maxNoSpeechProb, rms;
  final bool repetitive, suspectedHallucination;
  final List<WhisperCppSegment> segments;
  final List<WhisperCppWord> words;
  final int speechIslandCount;
  final String wordForcedAlignment;

  factory WhisperCppWindow.fromJson(Map<String, dynamic> json) {
    return WhisperCppWindow(
      startSample: (json['startSample'] as num?)?.round() ?? 0,
      endSample: (json['endSample'] as num?)?.round() ?? 0,
      text: json['text'] as String? ?? '',
      rawText: json['rawText'] as String? ?? json['text'] as String? ?? '',
      language: json['language'] as String? ?? '',
      maxNoSpeechProb: (json['maxNoSpeechProb'] as num?)?.toDouble() ?? 0,
      rms: (json['rms'] as num?)?.toDouble() ?? 0,
      kind: json['kind'] as String? ?? 'speech',
      repetitive: json['repetitive'] as bool? ?? false,
      suspectedHallucination: json['suspectedHallucination'] as bool? ?? false,
      segments: [
        for (final item in json['segments'] as List? ?? const [])
          WhisperCppSegment.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      words: [
        for (final item in json['words'] as List? ?? const [])
          WhisperCppWord.fromJson(Map<String, dynamic>.from(item as Map)),
      ],
      speechIslandCount: (json['speechIslandCount'] as num?)?.round() ?? 0,
      wordForcedAlignment: json['wordForcedAlignment'] as String? ?? '',
    );
  }
}

/// Result of a real Linux whisper.cpp pass. This is not a caption-table
/// write and not a V-009 pass claim.
final class WhisperCppResult {
  WhisperCppResult({
    required this.modelPath,
    required this.modelSha256,
    required this.windows,
    required this.mels,
    required this.multilingual,
    required this.modelType,
    required this.sourceRevision,
    required this.version,
  });

  final String modelPath, modelSha256, modelType, sourceRevision, version;
  final int mels;
  final bool multilingual;
  final List<WhisperCppWindow> windows;

  bool get realInferenceClaimed => true;
  bool get diarizationEnabled => false;
  bool get cloudAsrStarted => false;
}

/// Linux run path that loads the already-installed official
/// whisper-base@1.0.0 pack through the shared installer module and
/// invokes the official whisper.cpp v1.9.6 runner. Missing pack or
/// runtime does not block manual editing and is not auto-promoted to
/// a paid cloud job.
final class WhisperCppLinuxRuntime {
  WhisperCppLinuxRuntime({
    ModelPackInstaller? modelInstall,
    this.modelLifecycle,
    this.runnerPath,
    this.allowRedownload = false,
    Directory? packRoot,
  }) : modelInstall =
           modelInstall ??
           ModelPackInstaller(
             store: FilesystemModelPackStore(
               packRoot ?? Directory(defaultStudioModelPackRoot),
             ),
             transport: MemoryModelPackTransport(const []),
             trustedSignatures: const {},
             officialPins: officialStudioPackPins,
           );

  final ModelPackInstaller modelInstall;
  final ModelReadyGate? modelLifecycle;
  final String? runnerPath;
  final bool allowRedownload;

  bool get paidCloudAutoPromoted => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_WHISPER_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioWhisperRunPaths,
      _repoRunnerPath(),
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  String _repoRunnerPath() {
    final script = Platform.script.toFilePath();
    // Walk up from a package or tool path looking for the spike binary.
    var dir = Directory.current;
    for (var i = 0; i < 6; i++) {
      final candidate = File(
        '${dir.path}/tools/spikes/asr/build/studio-whisper-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    if (script.isNotEmpty) {
      var cursor = File(script).parent;
      for (var i = 0; i < 8; i++) {
        final candidate = File(
          '${cursor.path}/tools/spikes/asr/build/studio-whisper-run',
        );
        if (candidate.existsSync()) return candidate.path;
        cursor = cursor.parent;
      }
    }
    return 'tools/spikes/asr/build/studio-whisper-run';
  }

  /// Resolves and sha256-verifies the installed official pack. Re-downloads
  /// through the shared module only when [allowRedownload] is set and the
  /// pin is missing or the digest fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packWhisperBase);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialWhisperBasePin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packWhisperBase);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialWhisperBasePin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packWhisperBase);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packWhisperBase);
      }
      if (digest != expected || !_payloadSizeOk(path)) {
        throw const StudioException(modelPackBadSignature, 'digest');
      }
    }
    return path;
  }

  Directory? _packRootOrDefault() {
    final store = modelInstall.store;
    if (store is FilesystemModelPackStore) {
      return store.root;
    }
    return Directory(defaultStudioModelPackRoot);
  }

  bool _payloadSizeOk(String path) {
    final size = File(path).lengthSync();
    return size == officialWhisperBasePin.sizeBytes;
  }

  Future<String> _sha256File(String path) async {
    final bytes = await File(path).readAsBytes();
    return sha256Hex(bytes);
  }

  Future<WhisperCppResult> transcribePcm(
    List<double> pcm, {
    String language = 'auto',
    int threads = 4,
  }) async {
    final tmp = Directory.systemTemp.createTempSync('studio-whisper-pcm-');
    try {
      final wav = File('${tmp.path}/input.wav');
      _writeWav16kMono(wav, pcm);
      return await transcribeWav(
        wav.path,
        language: language,
        threads: threads,
      );
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }

  Future<WhisperCppResult> transcribeWav(
    String wavPath, {
    String language = 'auto',
    int threads = 4,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException(modelAbiUnverified, 'whisper.cpp');
    }
    final modelPath = await resolveOfficialModelPath();
    final digest = await _sha256File(modelPath);
    final tmp = Directory.systemTemp.createTempSync('studio-whisper-out-');
    final outPath = '${tmp.path}/result.json';
    try {
      final result = await Process.run(runner, [
        '--model',
        modelPath,
        '--wav',
        wavPath,
        '--output',
        outPath,
        '--language',
        language,
        '--threads',
        '$threads',
        '--expect-sha256',
        digest,
      ]);
      if (result.exitCode != 0 || !File(outPath).existsSync()) {
        throw StudioException(
          modelAbiUnverified,
          'whisper.cpp exit ${result.exitCode}',
        );
      }
      final json =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (json['cloudAsrStarted'] == true) {
        throw const StudioException('TOOL_NOT_ALLOWED', 'cloudAsr');
      }
      if (json['diarizationEnabled'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'diarization',
        );
      }
      final windows = [
        for (final item in json['windows'] as List? ?? const [])
          WhisperCppWindow.fromJson(Map<String, dynamic>.from(item as Map)),
      ];
      return WhisperCppResult(
        modelPath: modelPath,
        modelSha256: digest,
        windows: windows,
        mels: (json['mels'] as num?)?.round() ?? 0,
        multilingual: json['multilingual'] as bool? ?? false,
        modelType: json['modelType'] as String? ?? '',
        sourceRevision:
            json['sourceRevision'] as String? ?? officialWhisperCppSourceRevision,
        version: json['version'] as String? ?? officialWhisperCppVersion,
      );
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }


  ModelReadyGate _ensureReadyGate() {
    final lifecycle = ModelPackLifecycle(
      installer: modelInstall,
      memoryBudgetBytes: 1 << 30,
    );
    lifecycle.load(
      packWhisperBase,
      ModelMemoryAccount(
        weightsBytes: officialWhisperBasePin.sizeBytes,
        kvBytes: 32 << 20,
        tempBufferBytes: 128 << 20,
        mediaPanelBytes: 8 << 20,
        fileSizeBytes: officialWhisperBasePin.sizeBytes,
      ),
    );
    lifecycle.markReady(packWhisperBase);
    return lifecycle;
  }

  List<AsrWindow> toAsrWindows(WhisperCppResult result) {
    return [
      for (final window in result.windows)
        AsrWindow(
          startSample: window.startSample,
          endSample: window.endSample,
          kind: _kind(window.kind),
          text: window.suspectedHallucination ? '' : window.text,
          lowConfidence: window.maxNoSpeechProb >= 0.6,
          repetitive: window.repetitive,
        ),
    ];
  }

  AsrWindowKind _kind(String kind) {
    switch (kind) {
      case 'silence':
        return AsrWindowKind.silence;
      case 'music':
        return AsrWindowKind.music;
      case 'noAudio':
        return AsrWindowKind.noAudio;
      default:
        return AsrWindowKind.speech;
    }
  }

  /// Compile a CaptionProposal from a real run. transcribe does not
  /// UPDATE the caption table. requestCloudAsr stays refused.
  Future<CaptionProposal> proposeFromWav({
    required String sourceRef,
    required String wavPath,
    List<LockedCue> lockedCues = const [],
    bool requestCloudAsr = false,
    bool requestDiarization = false,
    String language = 'auto',
    int expectedRevision = 1,
  }) async {
    if (requestCloudAsr) {
      throw const StudioException('TOOL_NOT_ALLOWED', 'cloudAsr');
    }
    if (requestDiarization) {
      throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'diarization');
    }
    final result = await transcribeWav(wavPath, language: language);
    final job = TranscriptionJob(
      modelInstall: modelInstall,
      modelLifecycle: modelLifecycle ?? _ensureReadyGate(),
    );
    return job.transcribe(
      AsrSpec(
        sourceRef: sourceRef,
        windows: toAsrWindows(result),
        lockedCues: lockedCues,
        expectedRevision: expectedRevision,
      ),
    );
  }
}

/// Official code already used when a pack is present but the runtime
/// ABI is missing or fails to run (s8o / s10). Distinct from
/// MODEL_NOT_INSTALLED.
const modelAbiUnverified = 'MODEL_ABI_UNVERIFIED';

void _writeWav16kMono(File file, List<double> pcm) {
  final data = ByteData(pcm.length * 2);
  for (var i = 0; i < pcm.length; i++) {
    final sample = (pcm[i] * 32767.0).round().clamp(-32768, 32767);
    data.setInt16(i * 2, sample, Endian.little);
  }
  final payload = data.buffer.asUint8List();
  final header = ByteData(44);
  header.setUint32(0, 0x46464952, Endian.little); // RIFF
  header.setUint32(4, 36 + payload.length, Endian.little);
  header.setUint32(8, 0x45564157, Endian.little); // WAVE
  header.setUint32(12, 0x20746d66, Endian.little); // fmt
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, asrSampleRate, Endian.little);
  header.setUint32(28, asrSampleRate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  header.setUint32(36, 0x61746164, Endian.little); // data
  header.setUint32(40, payload.length, Endian.little);
  file.writeAsBytesSync([...header.buffer.asUint8List(), ...payload]);
}
