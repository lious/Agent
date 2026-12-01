import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Official pinned multimodal-art-projection/YuE used by the Linux
/// run path. This is official main / yue2-infer 0.1.6 observed at
/// Increment 4.68 and used as the Increment 4.69 runtime pin.
const officialYue2Repo = 'https://github.com/multimodal-art-projection/YuE';
const officialYue2SourceRevision =
    '1116bea76032bee5668e5f097294d082fa0b84f0';
const officialYue2InferVersion = '0.1.6';
const officialYue2Backend = 'cpu';
const officialYue2SampleRate = 48000;
const officialYue2CatalogDigest =
    '4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0';
const officialYue2ModelName = 'YuE2-3B';
const officialYue2VaeName = 'YuE2-Vae';
const officialYue2ModelDtype = 'bfloat16';
const officialYue2VaeDtype = 'float32';
const officialYue2DefaultOdeSteps = 32;

/// Default locations for the official Linux runner. The toolchain
/// lives outside production weight storage and is not a second
/// downloader.
const defaultStudioYue2RunPaths = [
  '/workspace/toolchains/yue2-runtime/bin/studio-yue2-run',
];

/// Result of a real Linux YuE2 pass. This is not a V-018 pass claim,
/// not a listening-review median, and does not auto-promote a cloud
/// job. Official YuE2-Vae output is a 48 kHz stereo mix; vocal and
/// instrumental audio stems are not an official decode API.
final class Yue2LinuxResult {
  Yue2LinuxResult({
    required this.checkpointPath,
    required this.catalogDigestSha256,
    required this.backend,
    required this.sourceRevision,
    required this.sampleRate,
    required this.channels,
    required this.durationSeconds,
    required this.rms,
    required this.peakAbs,
    required this.hasNan,
    required this.hasInf,
    required this.corruptOutputCount,
    required this.networkRequestCount,
    required this.paidApiSpendUsd,
    required this.odeSteps,
    required this.wallSeconds,
    required this.rssKb,
    required this.planRoundtripCount,
    required this.planRoundtripFieldLoss,
    required this.yue23bRanOnCpu,
    required this.yue2VaeRanOnCpu,
    required this.trustRemoteCodeUsed,
    required this.cloudJobStarted,
    required this.allowWithWarning,
    required this.commercialHardBlock,
    required this.listeningMedianInvented,
    required this.v018RemainingAcceptanceMet,
    required this.vocalInstrumentalAudioStemsOfficiallySupported,
    required this.dualTrackDecodeOfficiallySupported,
    required this.stemSampleRateAligned,
    required this.stemTimecodeAligned,
    required this.dtypeIsOfficialPreset,
    this.outputWav,
    this.dtype = officialYue2ModelDtype,
    this.loadOnly = false,
  });

  final String checkpointPath, catalogDigestSha256, backend, sourceRevision;
  final String? outputWav;
  final String dtype;
  final int sampleRate,
      channels,
      corruptOutputCount,
      networkRequestCount,
      odeSteps,
      rssKb,
      planRoundtripCount,
      planRoundtripFieldLoss;
  final double durationSeconds, rms, peakAbs, wallSeconds, paidApiSpendUsd;
  final bool hasNan,
      hasInf,
      yue23bRanOnCpu,
      yue2VaeRanOnCpu,
      trustRemoteCodeUsed,
      cloudJobStarted,
      allowWithWarning,
      commercialHardBlock,
      listeningMedianInvented,
      v018RemainingAcceptanceMet,
      vocalInstrumentalAudioStemsOfficiallySupported,
      dualTrackDecodeOfficiallySupported,
      stemSampleRateAligned,
      stemTimecodeAligned,
      dtypeIsOfficialPreset,
      loadOnly;

  factory Yue2LinuxResult.fromJson(Map<String, dynamic> json) {
    return Yue2LinuxResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      catalogDigestSha256:
          json['officialSnapshotCatalogDigest'] as String? ??
          officialYue2CatalogDigest,
      backend: json['backend'] as String? ?? officialYue2Backend,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialYue2SourceRevision,
      sampleRate:
          (json['sampleRate'] as num?)?.round() ?? officialYue2SampleRate,
      channels: (json['channels'] as num?)?.round() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble() ?? 0,
      rms: (json['rms'] as num?)?.toDouble() ?? 0,
      peakAbs: (json['peakAbs'] as num?)?.toDouble() ?? 0,
      hasNan: json['hasNan'] as bool? ?? false,
      hasInf: json['hasInf'] as bool? ?? false,
      corruptOutputCount: (json['corruptOutputCount'] as num?)?.round() ?? 0,
      networkRequestCount: (json['networkRequestCount'] as num?)?.round() ?? 0,
      paidApiSpendUsd: (json['paidApiSpendUsd'] as num?)?.toDouble() ?? 0,
      odeSteps:
          (json['odeSteps'] as num?)?.round() ?? officialYue2DefaultOdeSteps,
      wallSeconds: (json['wallSeconds'] as num?)?.toDouble() ?? 0,
      rssKb: (json['rssKb'] as num?)?.round() ?? 0,
      planRoundtripCount: (json['planRoundtripCount'] as num?)?.round() ?? 0,
      planRoundtripFieldLoss:
          (json['planRoundtripFieldLoss'] as num?)?.round() ?? 0,
      yue23bRanOnCpu: json['yue23bRanOnCpu'] as bool? ?? false,
      yue2VaeRanOnCpu: json['yue2VaeRanOnCpu'] as bool? ?? false,
      trustRemoteCodeUsed: json['trustRemoteCodeUsed'] as bool? ?? false,
      cloudJobStarted: json['paidCloudAutoPromoted'] as bool? ?? false,
      allowWithWarning: json['allowWithWarning'] as bool? ?? true,
      commercialHardBlock: json['commercialHardBlock'] as bool? ?? false,
      listeningMedianInvented: json['listeningMedianInvented'] as bool? ?? false,
      v018RemainingAcceptanceMet:
          json['v018RemainingAcceptanceMet'] as bool? ?? false,
      vocalInstrumentalAudioStemsOfficiallySupported:
          json['vocalInstrumentalAudioStemsOfficiallySupported'] as bool? ??
          false,
      dualTrackDecodeOfficiallySupported:
          json['dualTrackDecodeOfficiallySupported'] as bool? ?? false,
      stemSampleRateAligned: json['stemSampleRateAligned'] as bool? ?? false,
      stemTimecodeAligned: json['stemTimecodeAligned'] as bool? ?? false,
      dtypeIsOfficialPreset: json['dtypeIsOfficialPreset'] as bool? ?? true,
      outputWav: json['outputWav'] as String?,
      dtype: json['dtype'] as String? ?? officialYue2ModelDtype,
      loadOnly: json['loadOnly'] as bool? ?? false,
    );
  }
}

/// Linux run path that loads the already-installed official
/// yue2-3b@1.0.0 pack through the shared installer module and
/// invokes the official YuE runner.
///
/// Missing pack is `MODEL_NOT_INSTALLED`. Missing wrapper, missing
/// runtime, or digest mismatch is `MODEL_ABI_UNVERIFIED`. Manual
/// editing stays available when the model is missing
/// (`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden). A missing
/// local model is not auto-promoted to a paid cloud job. Missing
/// commercial-grant evidence stays `allow_with_warning` and is not a
/// commercial hard block.
final class Yue2LinuxRuntime {
  Yue2LinuxRuntime({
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
  bool get listeningMedianInvented => false;
  bool get coverGenericInterfaceInvented => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_YUE2_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioYue2RunPaths,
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
        '${dir.path}/tools/spikes/yue2/studio-yue2-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/yue2/studio-yue2-run';
  }

  /// Resolves and size-verifies the installed official snapshot.
  /// Re-downloads through the shared module only when
  /// [allowRedownload] is set and the pin is missing or a recorded
  /// size fails. Production digest verify is done by the official
  /// runner against [officialYue2CatalogDigest].
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packYue23b);
    final needFetch = path == null || !_snapshotSizesOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packYue23b);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialYue23bPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packYue23b);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packYue23b);
      }
      if (!_snapshotSizesOk(path)) {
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

  bool _snapshotSizesOk(String path) {
    final artifacts = officialYue23bPin.snapshotArtifacts;
    if (artifacts == null || artifacts.isEmpty) return false;
    var total = 0;
    for (final file in artifacts) {
      final payload = File('$path/${file.relativePath}');
      if (!payload.existsSync() || payload.lengthSync() != file.sizeBytes) {
        return false;
      }
      total += file.sizeBytes;
    }
    return total == officialYue23bPin.sizeBytes;
  }

  /// Official plan + generate path on Linux CPU. Invokes
  /// `/workspace/toolchains/yue2-runtime/bin/studio-yue2-run`.
  Future<Yue2LinuxResult> text2music({
    String style =
        'lo-fi piano, soft drums, gentle vocal, 80 BPM',
    String lyrics =
        '[verse]\nQuiet morning light on the window\n[chorus]\nStay a little while',
    String cot = 'full',
    int seed = 831001,
    bool loadOnly = false,
    String? outputWav,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'yue2');
    }
    final modelDir = await resolveOfficialModelPath();
    final tmp = Directory.systemTemp.createTempSync('studio-yue2-out-');
    final outPath = '${tmp.path}/result.json';
    try {
      final args = <String>[
        '--checkpoint',
        modelDir,
        '--expect-catalog-sha256',
        officialYue2CatalogDigest,
        '--output-json',
        outPath,
        '--style',
        style,
        '--lyrics',
        lyrics,
        '--cot',
        cot,
        '--seed',
        '$seed',
      ];
      if (outputWav != null) {
        args.addAll(['--output-wav', outputWav]);
      }
      if (loadOnly) {
        args.add('--load-only');
      }
      final result = await Process.run(runner, args);
      if (result.exitCode != 0 || !File(outPath).existsSync()) {
        var code = 'MODEL_ABI_UNVERIFIED';
        if (File(outPath).existsSync()) {
          try {
            final failed =
                jsonDecode(File(outPath).readAsStringSync())
                    as Map<String, dynamic>;
            final reported = failed['code'] as String?;
            if (reported != null && reported.isNotEmpty && reported != 'OK') {
              code = reported;
            }
          } on Object {
            // Keep MODEL_ABI_UNVERIFIED when the runner JSON is unreadable.
          }
        }
        throw StudioException(code, 'yue2 exit ${result.exitCode}');
      }
      final json =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (json['paidCloudAutoPromoted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudYue2',
        );
      }
      if ((json['paidApiSpendUsd'] as num?)?.toDouble() != 0) {
        throw const StudioException('BUDGET_EXCEEDED', 'paidApiSpendUsd');
      }
      if (json['v018RemainingAcceptanceMet'] == true) {
        throw const StudioException('V018_GATE_UNMET', 'inventedPass');
      }
      if (json['commercialHardBlock'] == true) {
        throw const StudioException('LICENSE_POLICY', 'commercialHardBlock');
      }
      return Yue2LinuxResult.fromJson(json);
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }

  /// V-018 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v018Met}) {
    if (!v018Met) {
      throw const StudioException('V018_GATE_UNMET', 'autoAccept');
    }
  }
}
