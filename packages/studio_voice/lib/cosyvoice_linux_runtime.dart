import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'dialogue_plan.dart';
import 'voice_codes.dart';
import 'voice_consent.dart';

/// Official pinned FunAudioLLM/CosyVoice used by the Linux run path.
/// This is the same source revision whose Apache-2.0 LICENSE was
/// recorded in Increment 4.54.
const officialCosyvoiceRepo = 'https://github.com/FunAudioLLM/CosyVoice';
const officialCosyvoiceSourceRevision =
    '074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc';

/// Official Matcha-TTS submodule of FunAudioLLM/CosyVoice.
const officialMatchaRepo = 'https://github.com/shivammehta25/Matcha-TTS';
const officialMatchaSourceRevision = 'dd9105b34bf2be2230f4aa1e4769fb586a3c824e';

/// Official pengzhendong/wetext FST snapshot used by wetext 0.0.4.
const officialWetextSourceRevision = '887eec2274a4502b9252185d0e6ee4614687c475';

const officialCosyvoiceSampleRate = speechTargetHz;
const officialCosyvoicePromptSampleRate = 16000;
const officialCosyvoiceWeightsOnly = true;
const officialCosyvoiceTextFrontend = 'wetext';

/// Product initial policy (s8s): 3..15s of net voiced reference audio.
/// This is not an upstream guarantee; a Profile may be stricter.
const officialCosyvoiceReferenceMinSeconds = 3.0;
const officialCosyvoiceReferenceMaxSeconds = 15.0;

/// Default locations for the official Linux runner. The toolchain
/// lives outside production weight storage and is not a second
/// downloader.
const defaultStudioCosyvoiceRunPaths = [
  '/workspace/toolchains/cosyvoice-runtime/bin/studio-cosyvoice-run',
];

/// Result of a real Linux CosyVoice2 zero-shot pass. This is not a
/// V-015 pass claim, not singing, not lip-sync, and does not
/// auto-promote a cloud job.
final class CosyVoiceCloneResult {
  CosyVoiceCloneResult({
    required this.modelDir,
    required this.digestSha256,
    required this.sampleRate,
    required this.channels,
    required this.sampleCount,
    required this.hasNan,
    required this.hasClip,
    required this.peakAbs,
    required this.networkRequestCount,
    required this.sourceRevision,
    required this.matchaSourceRevision,
    required this.packSourceRevision,
    required this.textFrontend,
    required this.weightsOnly,
    required this.yamlEvaluated,
    required this.hyperpyyamlUsed,
    required this.ttsfrdIncluded,
    required this.cudaUsed,
    required this.unofficialQuantizationUsed,
    required this.ttsIsSinging,
    required this.lipSyncClaimed,
    required this.mobileZeroShotReady,
    required this.originalOverwritten,
    required this.cloudJobStarted,
    required this.humanMedianInvented,
    required this.officialChineseGoldInvented,
    this.outputWav,
    this.sentences = const [],
    this.referenceDuration,
    this.loadOnly = false,
  });

  final String modelDir,
      digestSha256,
      sourceRevision,
      matchaSourceRevision,
      packSourceRevision,
      textFrontend;
  final String? outputWav;
  final int sampleRate, channels, sampleCount, networkRequestCount;
  final double peakAbs;
  final bool hasNan,
      hasClip,
      weightsOnly,
      yamlEvaluated,
      hyperpyyamlUsed,
      ttsfrdIncluded,
      cudaUsed,
      unofficialQuantizationUsed,
      ttsIsSinging,
      lipSyncClaimed,
      mobileZeroShotReady,
      originalOverwritten,
      cloudJobStarted,
      humanMedianInvented,
      officialChineseGoldInvented,
      loadOnly;
  final List<Map<String, Object?>> sentences;
  final Map<String, Object?>? referenceDuration;

  bool get realInferenceClaimed => !loadOnly;

  factory CosyVoiceCloneResult.fromJson(Map<String, dynamic> json) {
    return CosyVoiceCloneResult(
      modelDir: json['modelDir'] as String? ?? '',
      digestSha256: json['digestSha256'] as String? ?? '',
      sampleRate:
          (json['sampleRate'] as num?)?.round() ?? officialCosyvoiceSampleRate,
      channels: (json['channels'] as num?)?.round() ?? 1,
      sampleCount: (json['sampleCount'] as num?)?.round() ?? 0,
      hasNan: json['hasNan'] as bool? ?? false,
      hasClip: json['hasClip'] as bool? ?? false,
      peakAbs: (json['peakAbs'] as num?)?.toDouble() ?? 0,
      networkRequestCount: (json['networkRequestCount'] as num?)?.round() ?? 0,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialCosyvoiceSourceRevision,
      matchaSourceRevision:
          json['matchaSourceRevision'] as String? ??
          officialMatchaSourceRevision,
      packSourceRevision:
          json['packSourceRevision'] as String? ??
          officialCosyvoice20p5bPin.sourceRevisionNote,
      textFrontend:
          json['textFrontend'] as String? ?? officialCosyvoiceTextFrontend,
      weightsOnly: json['weightsOnly'] as bool? ?? officialCosyvoiceWeightsOnly,
      yamlEvaluated: json['yamlEvaluated'] as bool? ?? false,
      hyperpyyamlUsed: json['hyperpyyamlUsed'] as bool? ?? false,
      ttsfrdIncluded: json['ttsfrdIncluded'] as bool? ?? false,
      cudaUsed: json['cudaUsed'] as bool? ?? false,
      unofficialQuantizationUsed:
          json['unofficialQuantizationUsed'] as bool? ?? false,
      ttsIsSinging: json['ttsIsSinging'] as bool? ?? false,
      lipSyncClaimed: json['lipSyncClaimed'] as bool? ?? false,
      mobileZeroShotReady: json['mobileZeroShotReady'] as bool? ?? false,
      originalOverwritten: json['originalOverwritten'] as bool? ?? false,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
      humanMedianInvented: json['humanMedianInvented'] as bool? ?? false,
      officialChineseGoldInvented:
          json['officialChineseGoldInvented'] as bool? ?? false,
      outputWav: json['outputWav'] as String?,
      loadOnly: json['loadOnly'] as bool? ?? false,
      sentences: [
        for (final item in json['sentences'] as List? ?? const [])
          Map<String, Object?>.from(item as Map),
      ],
      referenceDuration: json['referenceDuration'] is Map
          ? Map<String, Object?>.from(json['referenceDuration'] as Map)
          : null,
    );
  }
}

/// Linux run path that loads the already-installed official
/// cosyvoice2-0.5b@1.0.0 snapshot through the shared installer module
/// and invokes the official FunAudioLLM/CosyVoice CPU runner. Missing
/// pack or runtime does not block manual editing and is not
/// auto-promoted to a paid cloud job. Consent / revoke, when a ledger
/// is provided, are required before inference and are not bypassed.
final class CosyVoiceLinuxRuntime {
  CosyVoiceLinuxRuntime({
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
  bool get ttsIsSinging => false;
  bool get lipSyncClaimed => false;
  bool get mobileZeroShotReady => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_COSYVOICE_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioCosyvoiceRunPaths,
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
        '${dir.path}/tools/spikes/cosyvoice/studio-cosyvoice-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/cosyvoice/studio-cosyvoice-run';
  }

  /// Resolves the installed official snapshot directory and checks
  /// official file sizes against the pin. Full sha256 verify is done
  /// by the official runner. Re-downloads through the shared module
  /// only when [allowRedownload] is set and the pin is missing or
  /// the catalog fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packCosyvoice20p5b);
    final needFetch = path == null || !_snapshotSizesOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packCosyvoice20p5b);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialCosyvoice20p5bPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packCosyvoice20p5b);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packCosyvoice20p5b);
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
    final artifacts = officialCosyvoice20p5bPin.snapshotArtifacts;
    if (artifacts == null || artifacts.isEmpty) return false;
    var total = 0;
    for (final file in artifacts) {
      final payload = File('$path/${file.relativePath}');
      if (!payload.existsSync() || payload.lengthSync() != file.sizeBytes) {
        return false;
      }
      total += file.sizeBytes;
    }
    return total == officialCosyvoice20p5bPin.sizeBytes;
  }

  /// Zero-shot clone: prompt_speech + accurate prompt_text + target
  /// text. When [ledger] is provided, consent is required first and
  /// revoke blocks new generation. Embeddings are not returned or
  /// logged by this API.
  Future<CosyVoiceCloneResult> zeroShot({
    required String text,
    required String promptText,
    required String promptWav,
    VoiceConsentLedger? ledger,
    String? voiceProfileId,
    String? traceId,
    double speed = 1,
    bool loadOnly = false,
    bool strictReferenceDuration = false,
    String? outputWav,
    String? sourceWav,
  }) async {
    if (ledger != null) {
      if (voiceProfileId == null || voiceProfileId.isEmpty) {
        throw const StudioException(consentRequired, 'voiceProfileId');
      }
      ledger.require(voiceProfileId, 'voiceClone');
    }
    if (speed <= 0) {
      throw const StudioException(sentenceInvalid, 'speed');
    }
    if (!loadOnly && promptText.trim().isEmpty) {
      throw const StudioException('PROMPT_TEXT_REQUIRED', 'prompt_text');
    }
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'cosyvoice');
    }
    final modelDir = await resolveOfficialModelPath();
    final tmp = Directory.systemTemp.createTempSync('studio-cosyvoice-out-');
    final outPath = '${tmp.path}/result.json';
    try {
      final args = <String>[
        '--model-dir',
        modelDir,
        '--output-json',
        outPath,
        '--speed',
        '$speed',
      ];
      if (loadOnly) {
        args.add('--load-only');
      } else {
        args.addAll([
          '--text',
          text,
          '--prompt-text',
          promptText,
          '--prompt-wav',
          promptWav,
        ]);
        if (strictReferenceDuration) {
          args.add('--strict-reference-duration');
        }
        if (outputWav != null) {
          args.addAll(['--output-wav', outputWav]);
        }
        if (sourceWav != null) {
          args.addAll(['--source-wav', sourceWav]);
        }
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
        throw StudioException(code, 'cosyvoice exit ${result.exitCode}');
      }
      final jsonMap =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (jsonMap['cloudJobStarted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudCosyvoice',
        );
      }
      if (jsonMap['originalOverwritten'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'overwriteOriginal',
        );
      }
      if (jsonMap['ttsIsSinging'] == true) {
        throw const StudioException(ttsIsNotSinging, 'cosyvoice');
      }
      if (jsonMap['lipSyncClaimed'] == true) {
        throw const StudioException('LIP_SYNC_UNSUPPORTED', 'cosyvoice');
      }
      if (jsonMap['ttsfrdIncluded'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'ttsfrd');
      }
      if (jsonMap['yamlEvaluated'] == true ||
          jsonMap['hyperpyyamlUsed'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'yamlEval');
      }
      // Do not log embeddings. Reject a runner that put one in the result.
      for (final key in jsonMap.keys) {
        final lower = key.toLowerCase();
        if (lower.contains('embedding') && lower != 'embeddinglogforbidden') {
          throw const StudioException('EMBEDDING_LOG_FORBIDDEN', 'result');
        }
      }
      return CosyVoiceCloneResult.fromJson(jsonMap);
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }

  /// V-015 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v015Met}) {
    if (!v015Met) {
      throw const StudioException('V015_GATE_UNMET', 'autoAccept');
    }
  }
}
