import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'audio_candidate.dart';

/// Official pinned facebookresearch/demucs used by the Linux run path.
const officialDemucsVersion = '4.0.1';
const officialDemucsSourceRevision = 'ef66d254cd6d558e207eeff2c4b8d053db2e77dd';
const officialDemucsRepo = 'https://github.com/facebookresearch/demucs';
const officialHtdemucsSegmentCapSeconds = 7.8;
const officialHtdemucsProductSegmentSeconds = 6.0;
const officialHtdemucsOverlap = 0.25;
const officialHtdemucsShifts = 0;
const officialStemSampleRate = 44100;

/// Default locations for the official Linux runner. The toolchain
/// lives outside production weight storage and is not a second
/// downloader.
const defaultStudioDemucsRunPaths = [
  '/workspace/toolchains/demucs-runtime/bin/studio-demucs-run',
];

/// Result of a real Linux htdemucs pass. This is not a V-010 pass
/// claim and does not auto-accept or overwrite the original.
final class HtdemucsSeparationResult {
  HtdemucsSeparationResult({
    required this.checkpointPath,
    required this.checkpointSha256,
    required this.sources,
    required this.stemPaths,
    required this.sampleRate,
    required this.channels,
    required this.inputSampleCount,
    required this.outputSampleCount,
    required this.segmentSeconds,
    required this.segmentCapSeconds,
    required this.overlap,
    required this.shifts,
    required this.residualRelativeRms,
    required this.residualIsZeroClaimed,
    required this.reconstructionWithResidualRelativeRms,
    required this.hasNan,
    required this.hasClip,
    required this.originalOverwritten,
    required this.version,
    required this.sourceRevision,
    required this.bagOfModels,
    required this.htdemucsFt,
    required this.accompanimentDefinition,
    required this.accompanimentContainsResidual,
    required this.pureModelAccompanimentClaimed,
    required this.crossBackendBitExactClaimed,
    required this.cloudJobStarted,
  });

  final String checkpointPath,
      checkpointSha256,
      version,
      sourceRevision,
      accompanimentDefinition;
  final List<String> sources;
  final Map<String, String> stemPaths;
  final int sampleRate, channels, inputSampleCount, outputSampleCount, shifts;
  final double segmentSeconds,
      segmentCapSeconds,
      overlap,
      residualRelativeRms,
      reconstructionWithResidualRelativeRms;
  final bool residualIsZeroClaimed,
      hasNan,
      hasClip,
      originalOverwritten,
      bagOfModels,
      htdemucsFt,
      accompanimentContainsResidual,
      pureModelAccompanimentClaimed,
      crossBackendBitExactClaimed,
      cloudJobStarted;

  bool get realInferenceClaimed => true;

  factory HtdemucsSeparationResult.fromJson(Map<String, dynamic> json) {
    final twoStem = Map<String, dynamic>.from(
      json['twoStem'] as Map? ?? const {},
    );
    final stemPaths = <String, String>{
      for (final entry in Map<String, dynamic>.from(
        json['stemPaths'] as Map? ?? const {},
      ).entries)
        entry.key: entry.value.toString(),
    };
    return HtdemucsSeparationResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      checkpointSha256: json['checkpointSha256'] as String? ?? '',
      sources: [
        for (final item in json['sources'] as List? ?? officialStemLabels)
          item.toString(),
      ],
      stemPaths: stemPaths,
      sampleRate:
          (json['sampleRate'] as num?)?.round() ?? officialStemSampleRate,
      channels: (json['channels'] as num?)?.round() ?? 2,
      inputSampleCount: (json['inputSampleCount'] as num?)?.round() ?? 0,
      outputSampleCount: (json['outputSampleCount'] as num?)?.round() ?? 0,
      segmentSeconds:
          (json['segmentSeconds'] as num?)?.toDouble() ??
          officialHtdemucsProductSegmentSeconds,
      segmentCapSeconds:
          (json['segmentCapSeconds'] as num?)?.toDouble() ??
          officialHtdemucsSegmentCapSeconds,
      overlap: (json['overlap'] as num?)?.toDouble() ?? officialHtdemucsOverlap,
      shifts: (json['shifts'] as num?)?.round() ?? officialHtdemucsShifts,
      residualRelativeRms:
          (json['residualRelativeRms'] as num?)?.toDouble() ?? 0,
      residualIsZeroClaimed: json['residualIsZeroClaimed'] as bool? ?? false,
      reconstructionWithResidualRelativeRms:
          (json['reconstructionWithResidualRelativeRms'] as num?)?.toDouble() ??
          0,
      hasNan: json['hasNan'] as bool? ?? false,
      hasClip: json['hasClip'] as bool? ?? false,
      originalOverwritten: json['originalOverwritten'] as bool? ?? false,
      version: json['version'] as String? ?? officialDemucsVersion,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialDemucsSourceRevision,
      bagOfModels: json['bagOfModels'] as bool? ?? false,
      htdemucsFt: json['htdemucsFt'] as bool? ?? false,
      accompanimentDefinition:
          twoStem['accompanimentDefinition'] as String? ??
          'original-minus-vocals',
      accompanimentContainsResidual:
          twoStem['containsResidual'] as bool? ?? true,
      pureModelAccompanimentClaimed:
          twoStem['pureModelAccompanimentClaimed'] as bool? ?? false,
      crossBackendBitExactClaimed:
          json['crossBackendBitExactClaimed'] as bool? ?? false,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
    );
  }
}

/// Linux run path that loads the already-installed official
/// demucs-htdemucs@1.0.0 pack through the shared installer module and
/// invokes the official facebookresearch/demucs v4.0.1 runner.
/// Missing pack or runtime does not block manual editing and is not
/// auto-promoted to a paid cloud job.
final class HtdemucsLinuxRuntime {
  HtdemucsLinuxRuntime({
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
    final fromEnv = Platform.environment['STUDIO_DEMUCS_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioDemucsRunPaths,
      _repoRunnerPath(),
    ];
    for (final path in candidates) {
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  String _repoRunnerPath() {
    var dir = Directory.current;
    for (var i = 0; i < 6; i++) {
      final candidate = File(
        '${dir.path}/tools/spikes/demucs/studio-demucs-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/demucs/studio-demucs-run';
  }

  /// Resolves and sha256-verifies the installed official pack.
  /// Re-downloads through the shared module only when
  /// [allowRedownload] is set and the pin is missing or the digest
  /// fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packDemucsHtdemucs);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialDemucsHtdemucsPin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packDemucsHtdemucs);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialDemucsHtdemucsPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packDemucsHtdemucs);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packDemucsHtdemucs);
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
    return size == officialDemucsHtdemucsPin.sizeBytes;
  }

  Future<String> _sha256File(String path) async {
    final bytes = await File(path).readAsBytes();
    return sha256Hex(bytes);
  }

  Future<HtdemucsSeparationResult> separateWav(
    String wavPath, {
    String stems = 'four',
    bool loadOnly = false,
    Directory? outputDir,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'htdemucs');
    }
    final modelPath = await resolveOfficialModelPath();
    final digest = await _sha256File(modelPath);
    final tmp = Directory.systemTemp.createTempSync('studio-demucs-out-');
    final outPath = '${tmp.path}/result.json';
    final stemsDir = outputDir?.path ?? '${tmp.path}/stems';
    try {
      final args = <String>[
        '--checkpoint',
        modelPath,
        '--expect-sha256',
        digest,
        '--output-json',
        outPath,
        '--segment',
        '$officialHtdemucsProductSegmentSeconds',
        '--overlap',
        '$officialHtdemucsOverlap',
        '--shifts',
        '$officialHtdemucsShifts',
        '--stems',
        stems,
      ];
      if (loadOnly) {
        args.add('--load-only');
      } else {
        args.addAll(['--wav', wavPath, '--output-dir', stemsDir]);
      }
      final result = await Process.run(runner, args);
      if (result.exitCode != 0 || !File(outPath).existsSync()) {
        var code = 'MODEL_ABI_UNVERIFIED';
        if (File(outPath).existsSync()) {
          try {
            final failed = jsonDecode(
              File(outPath).readAsStringSync(),
            ) as Map<String, dynamic>;
            final reported = failed['code'] as String?;
            if (reported != null && reported.isNotEmpty && reported != 'OK') {
              code = reported;
            }
          } on Object {
            // Keep MODEL_ABI_UNVERIFIED when the runner JSON is unreadable.
          }
        }
        throw StudioException(code, 'htdemucs exit ${result.exitCode}');
      }
      final json =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (json['cloudJobStarted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudDemucs',
        );
      }
      if (json['originalOverwritten'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'overwriteOriginal',
        );
      }
      return HtdemucsSeparationResult.fromJson(json);
    } finally {
      if (outputDir == null) {
        tmp.deleteSync(recursive: true);
      }
    }
  }

  /// V-010 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v010Met}) {
    if (!v010Met) {
      throw const StudioException('V010_GATE_UNMET', 'autoAccept');
    }
  }
}
