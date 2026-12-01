import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Official pinned ACE-Music/ACE-Step-1.5 used by the Linux run path.
/// This is current official main at Increment 4.67, which contains the
/// 1.5 turbo / 5Hz LM inference. The LICENSE-update commit
/// 910a4dd82aa663925451d0b161a32d21d92ac297 is recorded, not used as
/// the runtime pin, because it is older than the 1.5 inference tree.
const officialAcestepRepo = 'https://github.com/ACE-Music/ACE-Step-1.5';
const officialAcestepSourceRevision =
    'ca1e85fe9430179831e6bc6be790c332190a3866';
const officialAcestepLicenseCommit =
    '910a4dd82aa663925451d0b161a32d21d92ac297';
const officialAcestepLicense = 'MIT';
const officialAcestepBackend = 'cpu';
const officialAcestepSampleRate = 48000;
const officialAcestepCatalogDigest =
    '9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a';
const officialAcestepDitName = 'acestep-v15-turbo';
const officialAcestepLmName = 'acestep-5Hz-lm-1.7B';
const officialAcestepDefaultDurationSeconds = 10.0;
const officialAcestepDefaultInferenceSteps = 8;
const officialAcestepTrustRemoteCode = false;

/// Default locations for the official Linux runner. The toolchain
/// lives outside production weight storage and is not a second
/// downloader.
const defaultStudioAcestepRunPaths = [
  '/workspace/toolchains/acestep-runtime/bin/studio-acestep-run',
];

/// Result of a real Linux ACE-Step 1.5 pass. This is not a V-016
/// pass claim, not a listening-review median, not official
/// promotional speed as an SLA, and does not auto-promote a cloud
/// job.
final class AceStepLinuxResult {
  AceStepLinuxResult({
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
    required this.inferenceSteps,
    required this.wallSeconds,
    required this.rssKb,
    required this.lmPlannerRanOnCpu,
    required this.turboDitRanOnCpu,
    required this.vaeDecodeRanOnCpu,
    required this.qwen3EmbeddingRanOnCpu,
    required this.trustRemoteCodeUsed,
    required this.cloudJobStarted,
    required this.officialPromotionalSpeedClaimedAsSla,
    required this.listeningMedianInvented,
    required this.v016RemainingAcceptanceMet,
    this.outputWav,
    this.bpmRequested,
    this.bpmEstimated,
    this.bpmErrorPercent,
    this.bpmAdvisory = true,
    this.loadOnly = false,
  });

  final String checkpointPath, catalogDigestSha256, backend, sourceRevision;
  final String? outputWav;
  final int sampleRate,
      channels,
      corruptOutputCount,
      networkRequestCount,
      inferenceSteps,
      rssKb;
  final double durationSeconds, rms, peakAbs, wallSeconds, paidApiSpendUsd;
  final double? bpmRequested, bpmEstimated, bpmErrorPercent;
  final bool hasNan,
      hasInf,
      lmPlannerRanOnCpu,
      turboDitRanOnCpu,
      vaeDecodeRanOnCpu,
      qwen3EmbeddingRanOnCpu,
      trustRemoteCodeUsed,
      cloudJobStarted,
      officialPromotionalSpeedClaimedAsSla,
      listeningMedianInvented,
      v016RemainingAcceptanceMet,
      bpmAdvisory,
      loadOnly;

  factory AceStepLinuxResult.fromJson(Map<String, dynamic> json) {
    return AceStepLinuxResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      catalogDigestSha256:
          json['officialSnapshotCatalogDigest'] as String? ??
          officialAcestepCatalogDigest,
      backend: json['backend'] as String? ?? officialAcestepBackend,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialAcestepSourceRevision,
      sampleRate:
          (json['sampleRate'] as num?)?.round() ?? officialAcestepSampleRate,
      channels: (json['channels'] as num?)?.round() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toDouble() ?? 0,
      rms: (json['rms'] as num?)?.toDouble() ?? 0,
      peakAbs: (json['peakAbs'] as num?)?.toDouble() ?? 0,
      hasNan: json['hasNan'] as bool? ?? false,
      hasInf: json['hasInf'] as bool? ?? false,
      corruptOutputCount: (json['corruptOutputCount'] as num?)?.round() ?? 0,
      networkRequestCount: (json['networkRequestCount'] as num?)?.round() ?? 0,
      paidApiSpendUsd: (json['paidApiSpendUsd'] as num?)?.toDouble() ?? 0,
      inferenceSteps:
          (json['inferenceSteps'] as num?)?.round() ??
          officialAcestepDefaultInferenceSteps,
      wallSeconds: (json['wallSeconds'] as num?)?.toDouble() ?? 0,
      rssKb: (json['rssKb'] as num?)?.round() ?? 0,
      lmPlannerRanOnCpu: json['lmPlannerRanOnCpu'] as bool? ?? false,
      turboDitRanOnCpu: json['turboDitRanOnCpu'] as bool? ?? false,
      vaeDecodeRanOnCpu: json['vaeDecodeRanOnCpu'] as bool? ?? false,
      qwen3EmbeddingRanOnCpu: json['qwen3EmbeddingRanOnCpu'] as bool? ?? false,
      trustRemoteCodeUsed: json['trustRemoteCodeUsed'] as bool? ?? false,
      cloudJobStarted: json['paidCloudAutoPromoted'] as bool? ?? false,
      officialPromotionalSpeedClaimedAsSla:
          json['officialPromotionalSpeedClaimedAsSla'] as bool? ?? false,
      listeningMedianInvented: json['listeningMedianInvented'] as bool? ?? false,
      v016RemainingAcceptanceMet:
          json['v016RemainingAcceptanceMet'] as bool? ?? false,
      outputWav: json['outputWav'] as String?,
      bpmRequested: (json['bpmRequested'] as num?)?.toDouble(),
      bpmEstimated: (json['bpmEstimated'] as num?)?.toDouble(),
      bpmErrorPercent: (json['bpmErrorPercent'] as num?)?.toDouble(),
      bpmAdvisory: json['bpmAdvisory'] as bool? ?? true,
      loadOnly: json['loadOnly'] as bool? ?? false,
    );
  }
}

/// Linux run path that loads the already-installed official
/// acestep-1.5@1.0.0 pack through the shared installer module and
/// invokes the official ACE-Music/ACE-Step-1.5 runner.
///
/// Missing pack is `MODEL_NOT_INSTALLED`. Missing wrapper, missing
/// runtime, or digest mismatch is `MODEL_ABI_UNVERIFIED`. Manual
/// editing stays available when the model is missing
/// (`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden). A missing
/// local model is not auto-promoted to a paid cloud job. Paid-API
/// spend stays zero and execution is offline.
final class AceStepLinuxRuntime {
  AceStepLinuxRuntime({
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
  bool get officialPromotionalSpeedClaimedAsSla => false;
  bool get listeningMedianInvented => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_ACESTEP_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioAcestepRunPaths,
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
        '${dir.path}/tools/spikes/ace/studio-acestep-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/ace/studio-acestep-run';
  }

  /// Resolves and size-verifies the installed official snapshot.
  /// Re-downloads through the shared module only when
  /// [allowRedownload] is set and the pin is missing or a recorded
  /// size fails. Production digest verify is done by the official
  /// runner against [officialAcestepCatalogDigest].
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packAcestep15);
    final needFetch = path == null || !_snapshotSizesOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packAcestep15);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialAcestep15Pin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packAcestep15);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packAcestep15);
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
    final artifacts = officialAcestep15Pin.snapshotArtifacts;
    if (artifacts == null || artifacts.isEmpty) return false;
    var total = 0;
    for (final file in artifacts) {
      final payload = File('$path/${file.relativePath}');
      if (!payload.existsSync() || payload.lengthSync() != file.sizeBytes) {
        return false;
      }
      total += file.sizeBytes;
    }
    return total == officialAcestep15Pin.sizeBytes;
  }

  /// Official text-to-music on the Linux CPU run path. Invokes
  /// `/workspace/toolchains/acestep-runtime/bin/studio-acestep-run`.
  Future<AceStepLinuxResult> text2music({
    String caption =
        'instrumental electronic house drum loop, four-on-the-floor kick, 120 BPM, no vocals',
    String lyrics = '[Instrumental]',
    int bpm = 120,
    double durationSeconds = officialAcestepDefaultDurationSeconds,
    int inferenceSteps = officialAcestepDefaultInferenceSteps,
    int seed = 42,
    bool loadOnly = false,
    String? outputWav,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'acestep');
    }
    final modelDir = await resolveOfficialModelPath();
    final tmp = Directory.systemTemp.createTempSync('studio-acestep-out-');
    final outPath = '${tmp.path}/result.json';
    try {
      final args = <String>[
        '--checkpoint',
        modelDir,
        '--expect-catalog-sha256',
        officialAcestepCatalogDigest,
        '--output-json',
        outPath,
        '--caption',
        caption,
        '--lyrics',
        lyrics,
        '--bpm',
        '$bpm',
        '--duration',
        '$durationSeconds',
        '--inference-steps',
        '$inferenceSteps',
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
        throw StudioException(code, 'acestep exit ${result.exitCode}');
      }
      final json =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (json['paidCloudAutoPromoted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudAcestep',
        );
      }
      if ((json['paidApiSpendUsd'] as num?)?.toDouble() != 0) {
        throw const StudioException('BUDGET_EXCEEDED', 'paidApiSpendUsd');
      }
      if (json['v016RemainingAcceptanceMet'] == true) {
        throw const StudioException('V016_GATE_UNMET', 'inventedPass');
      }
      return AceStepLinuxResult.fromJson(json);
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }

  /// V-016 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v016Met}) {
    if (!v016Met) {
      throw const StudioException('V016_GATE_UNMET', 'autoAccept');
    }
  }
}
