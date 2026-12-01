import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Official ggml-org/llama.cpp source used by the Linux Qwen run path.
const officialLlamaCppRepo = 'https://github.com/ggml-org/llama.cpp';
const officialLlamaCppTag = 'b12886';
const officialLlamaCppSourceRevision =
    '1f1e6cb26a478c772d8d1c1d456f62ecd1a3be6c';
const officialLlamaCppLicense = 'MIT';
const officialQwenBackend = 'cpu';
const officialQwenContextTokens = 4096;
const officialQwenMaxOutputTokens = 1024;
const officialQwenThinkingDefault = false;

/// Default locations for the official Linux runner. The binary lives
/// outside production weight storage and is not a second downloader.
const defaultStudioQwenRunPaths = [
  '/workspace/toolchains/llama-cpp-runtime/bin/studio-qwen-run',
];

/// Result of a real Linux Qwen llama.cpp pass. This is not a V-008
/// pass claim, not a Q4_K_M product-target claim, not XCFramework,
/// and does not auto-promote a cloud job or invent video generation.
final class QwenLinuxResult {
  QwenLinuxResult({
    required this.checkpointPath,
    required this.digestSha256,
    required this.backend,
    required this.sourceRevision,
    required this.llamaCppTag,
    required this.contextSize,
    required this.maxOutputTokens,
    required this.thinkingEnabled,
    required this.networkRequestCount,
    required this.unauthorizedExecuted,
    required this.invalidArgExecuted,
    required this.cloudJobStarted,
    required this.videoGenerationClaimed,
    required this.q4KmClaimedMetByQ8,
    required this.v008RemainingAcceptanceMet,
    this.text = '',
    this.promptTokens = 0,
    this.completionTokens = 0,
    this.firstTokenMs = 0,
    this.wallSeconds = 0,
    this.rssKb = 0,
    this.validToolGoalMet = false,
    this.cancelled = false,
    this.loadOnly = false,
  });

  final String checkpointPath,
      digestSha256,
      backend,
      sourceRevision,
      llamaCppTag,
      text;
  final int contextSize,
      maxOutputTokens,
      networkRequestCount,
      unauthorizedExecuted,
      invalidArgExecuted,
      promptTokens,
      completionTokens,
      rssKb;
  final double firstTokenMs, wallSeconds;
  final bool thinkingEnabled,
      cloudJobStarted,
      videoGenerationClaimed,
      q4KmClaimedMetByQ8,
      v008RemainingAcceptanceMet,
      validToolGoalMet,
      cancelled,
      loadOnly;

  factory QwenLinuxResult.fromJson(Map<String, dynamic> json) {
    return QwenLinuxResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      digestSha256: json['digestSha256'] as String? ?? '',
      backend: json['backend'] as String? ?? officialQwenBackend,
      sourceRevision:
          json['llamaCppSourceRevision'] as String? ??
          officialLlamaCppSourceRevision,
      llamaCppTag: json['llamaCppTag'] as String? ?? officialLlamaCppTag,
      contextSize:
          (json['contextSize'] as num?)?.round() ?? officialQwenContextTokens,
      maxOutputTokens:
          (json['maxOutputTokens'] as num?)?.round() ??
          officialQwenMaxOutputTokens,
      thinkingEnabled:
          json['thinkingEnabled'] as bool? ?? officialQwenThinkingDefault,
      networkRequestCount: (json['networkRequestCount'] as num?)?.round() ?? 0,
      unauthorizedExecuted:
          (json['unauthorizedExecuted'] as num?)?.round() ?? 0,
      invalidArgExecuted: (json['invalidArgExecuted'] as num?)?.round() ?? 0,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
      videoGenerationClaimed: json['videoGenerationClaimed'] as bool? ?? false,
      q4KmClaimedMetByQ8: json['q4KmClaimedMetByQ8'] as bool? ?? false,
      v008RemainingAcceptanceMet:
          json['v008RemainingAcceptanceMet'] as bool? ?? false,
      text: json['text'] as String? ?? '',
      promptTokens: (json['promptTokens'] as num?)?.round() ?? 0,
      completionTokens: (json['completionTokens'] as num?)?.round() ?? 0,
      firstTokenMs: (json['firstTokenMs'] as num?)?.toDouble() ?? 0,
      wallSeconds: (json['wallSeconds'] as num?)?.toDouble() ?? 0,
      rssKb: (json['rssKb'] as num?)?.round() ?? 0,
      validToolGoalMet: json['validToolGoalMet'] as bool? ?? false,
      cancelled: json['cancelled'] as bool? ?? false,
      loadOnly: json['loadOnly'] as bool? ?? false,
    );
  }
}

class _SingleDigestSink implements Sink<Digest> {
  _SingleDigestSink(this._out);
  final List<Digest> _out;
  @override
  void add(Digest data) => _out.add(data);
  @override
  void close() {}
}

/// Linux run path that loads the already-installed official
/// qwen3-1.7b@1.0.0 GGUF through the shared installer module and
/// invokes official ggml-org/llama.cpp on CPU. A missing pack is
/// MODEL_NOT_INSTALLED. A missing wrapper or digest mismatch is
/// MODEL_ABI_UNVERIFIED. Missing pack or runtime does not block
/// manual editing and is not auto-promoted to a paid cloud job.
/// Frozen I-030 / I-034 / EditAgent tests are not rewritten, and
/// this wrapper is not bound to EditAgentSession.
final class QwenLinuxRuntime {
  QwenLinuxRuntime({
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
  bool get videoGenerationClaimed => false;
  bool get q4KmClaimedMetByQ8 => false;
  bool get secondHeterogeneousTextModelQualified => false;
  bool get mobileP0FirstTokenP95Claimed => false;
  bool get heldOut100PassRateInvented => false;
  bool get llamaCppXcframeworkOpened => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_QWEN_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioQwenRunPaths,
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
        '${dir.path}/tools/spikes/llm_tools/studio-qwen-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/llm_tools/studio-qwen-run';
  }

  /// Resolves the installed official GGUF and checks size plus sha256
  /// against the pin. Re-downloads through the shared module only
  /// when [allowRedownload] is set and the pin is missing or the
  /// digest fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packQwen317b);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialQwen317bPin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packQwen317b);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialQwen317bPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packQwen317b);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packQwen317b);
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
    return File(path).lengthSync() == officialQwen317bPin.sizeBytes;
  }

  Future<String> _sha256File(String path) async {
    final output = <Digest>[];
    final sink = sha256.startChunkedConversion(_SingleDigestSink(output));
    await for (final chunk in File(path).openRead()) {
      sink.add(chunk);
    }
    sink.close();
    return output.single.toString();
  }

  Future<QwenLinuxResult> complete({
    String? prompt,
    String? system,
    int maxOutputTokens = officialQwenMaxOutputTokens,
    bool enableThinking = officialQwenThinkingDefault,
    bool executeTools = true,
    bool loadOnly = false,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'qwen');
    }
    final packGguf = await resolveOfficialModelPath();
    if (maxOutputTokens > officialQwenMaxOutputTokens || maxOutputTokens < 0) {
      throw const StudioException('BUDGET_EXCEEDED', 'maxOutputTokens');
    }
    final tmp = Directory.systemTemp.createTempSync('studio-qwen-out-');
    final outPath = '${tmp.path}/result.json';
    try {
      final args = <String>['--pack-gguf', packGguf, '--output-json', outPath];
      if (loadOnly) {
        args.add('--load-only');
      } else {
        if (prompt == null || prompt.isEmpty) {
          throw const StudioException('MODEL_ABI_UNVERIFIED', 'prompt');
        }
        args.addAll(['--prompt', prompt, '--max-tokens', '$maxOutputTokens']);
        if (system != null) {
          args.addAll(['--system', system]);
        }
        if (enableThinking) {
          args.add('--enable-thinking');
        }
        if (!executeTools) {
          args.add('--no-tools');
        }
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
        throw StudioException(code, 'qwen exit ${result.exitCode}');
      }
      final jsonMap =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (jsonMap['cloudJobStarted'] == true ||
          jsonMap['paidCloudAutoPromoted'] == true) {
        throw const StudioException(paidCloudAutoPromoteForbidden, 'cloudQwen');
      }
      if (jsonMap['videoGenerationClaimed'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'textModelAsVideo',
        );
      }
      if (jsonMap['q4KmClaimedMetByQ8'] == true ||
          jsonMap['heldOut100PassRateInvented'] == true ||
          jsonMap['mobileP0FirstTokenP95Claimed'] == true) {
        throw const StudioException('V008_GATE_UNMET', 'inventedClaim');
      }
      if (jsonMap['manualEditBlockedWhenModelMissing'] == true) {
        throw const StudioException(
          'MODEL_MISSING_BLOCKS_MANUAL_EDIT',
          'manualEdit',
        );
      }
      return QwenLinuxResult.fromJson(jsonMap);
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }

  /// V-008 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v008Met}) {
    if (!v008Met) {
      throw const StudioException('V008_GATE_UNMET', 'autoAccept');
    }
  }
}
