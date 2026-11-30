import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Official ZhengPeng7/BiRefNet source used by the Linux run path.
/// Compatible with the Increment 4.60 official general weight pin.
const officialBirefnetRepo = 'https://github.com/ZhengPeng7/BiRefNet';
const officialBirefnetSourceRevision =
    '847fd9c325820b8b1649306d9f5afe0daf937f39';
const officialBirefnetPackSourceRevision =
    '6a62b7dcfa18a3829087877fb16c8006831e4220';
const officialBirefnetInputSize = 1024;
const officialBirefnetBackend = 'cpu';
const officialBirefnetWeightsOnly = true;
const officialBirefnetBbPretrained = false;
const officialBirefnetTrustRemoteCode = false;

const defaultStudioBirefnetRunPaths = [
  '/workspace/toolchains/birefnet-runtime/bin/studio-birefnet-run',
];

/// Result of a real Linux BiRefNet general foreground-probability
/// pass. This is not a V-011 pass claim, not background fill, not
/// MobileSAM point/box, and does not auto-promote a cloud job or
/// invent a CoreML/mobile success. A binary mask is not matting.
final class BirefnetMatteResult {
  BirefnetMatteResult({
    required this.checkpointPath,
    required this.digestSha256,
    required this.backend,
    required this.sourceRevision,
    required this.packSourceRevision,
    required this.weightsOnly,
    required this.trustRemoteCodeUsed,
    required this.fromPretrainedUsed,
    required this.bbPretrained,
    required this.officialResizeApplied,
    required this.officialInterpolateBackApplied,
    required this.refineForegroundUsed,
    required this.officialOnnxUsedAsRunPath,
    required this.cudaUsed,
    required this.coremlUsed,
    required this.mobileReadyClaimed,
    required this.binaryMaskTreatedAsMatting,
    required this.backgroundFilled,
    required this.originalOverwritten,
    required this.cloudJobStarted,
    required this.iouMedianInvented,
    required this.fillReviewMedianInvented,
    required this.networkRequestCount,
    required this.lockedRegionPixelChange,
    required this.lockedRegionChangedPixels,
    this.outputMatte,
    this.originalWidth,
    this.originalHeight,
    this.inputSize = const [],
    this.foregroundProbability = true,
    this.loadOnly = false,
  });

  final String checkpointPath,
      digestSha256,
      backend,
      sourceRevision,
      packSourceRevision;
  final String? outputMatte;
  final bool weightsOnly,
      trustRemoteCodeUsed,
      fromPretrainedUsed,
      bbPretrained,
      officialResizeApplied,
      officialInterpolateBackApplied,
      refineForegroundUsed,
      officialOnnxUsedAsRunPath,
      cudaUsed,
      coremlUsed,
      mobileReadyClaimed,
      binaryMaskTreatedAsMatting,
      backgroundFilled,
      originalOverwritten,
      cloudJobStarted,
      iouMedianInvented,
      fillReviewMedianInvented,
      foregroundProbability,
      loadOnly;
  final int networkRequestCount,
      lockedRegionPixelChange,
      lockedRegionChangedPixels;
  final int? originalWidth, originalHeight;
  final List<int> inputSize;

  factory BirefnetMatteResult.fromJson(Map<String, dynamic> json) {
    return BirefnetMatteResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      digestSha256: json['digestSha256'] as String? ?? '',
      backend: json['backend'] as String? ?? officialBirefnetBackend,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialBirefnetSourceRevision,
      packSourceRevision:
          json['packSourceRevision'] as String? ??
          officialBirefnetPackSourceRevision,
      weightsOnly: json['weightsOnly'] as bool? ?? officialBirefnetWeightsOnly,
      trustRemoteCodeUsed: json['trustRemoteCodeUsed'] as bool? ?? false,
      fromPretrainedUsed: json['fromPretrainedUsed'] as bool? ?? false,
      bbPretrained: json['bbPretrained'] as bool? ?? false,
      officialResizeApplied: json['officialResizeApplied'] as bool? ?? false,
      officialInterpolateBackApplied:
          json['officialInterpolateBackApplied'] as bool? ?? false,
      refineForegroundUsed: json['refineForegroundUsed'] as bool? ?? false,
      officialOnnxUsedAsRunPath:
          json['officialOnnxUsedAsRunPath'] as bool? ?? false,
      cudaUsed: json['cudaUsed'] as bool? ?? false,
      coremlUsed: json['coremlUsed'] as bool? ?? false,
      mobileReadyClaimed: json['mobileReadyClaimed'] as bool? ?? false,
      binaryMaskTreatedAsMatting:
          json['binaryMaskTreatedAsMatting'] as bool? ?? false,
      backgroundFilled: json['backgroundFilled'] as bool? ?? false,
      originalOverwritten: json['originalOverwritten'] as bool? ?? false,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
      iouMedianInvented: json['iouMedianInvented'] as bool? ?? false,
      fillReviewMedianInvented:
          json['fillReviewMedianInvented'] as bool? ?? false,
      networkRequestCount: (json['networkRequestCount'] as num?)?.round() ?? 0,
      lockedRegionPixelChange:
          (json['lockedRegionPixelChange'] as num?)?.round() ?? 0,
      lockedRegionChangedPixels:
          (json['lockedRegionChangedPixels'] as num?)?.round() ?? 0,
      outputMatte: json['outputMatte'] as String?,
      originalWidth: (json['originalWidth'] as num?)?.round(),
      originalHeight: (json['originalHeight'] as num?)?.round(),
      inputSize: [
        for (final item in json['inputSize'] as List? ?? const [])
          (item as num).round(),
      ],
      foregroundProbability: json['foregroundProbability'] as bool? ?? true,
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
/// birefnet-general@1.0.0 checkpoint through the shared installer
/// module and invokes the official ZhengPeng7/BiRefNet CPU runner.
/// Missing pack or runtime does not block manual editing and is not
/// auto-promoted to a paid cloud job. Frozen EraseLayerSession
/// contracts are not rewritten.
final class BirefnetLinuxRuntime {
  BirefnetLinuxRuntime({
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
  bool get binaryMaskTreatedAsMatting => false;
  bool get backgroundFilled => false;
  bool get mobileReadyClaimed => false;
  bool get trustRemoteCodeUsed => false;
  bool get fromPretrainedUsed => false;
  bool get refineForegroundUsed => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_BIREFNET_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioBirefnetRunPaths,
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
        '${dir.path}/tools/spikes/birefnet/studio-birefnet-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/birefnet/studio-birefnet-run';
  }

  /// Resolves the installed official checkpoint and checks size plus
  /// sha256 against the pin. Re-downloads through the shared module
  /// only when [allowRedownload] is set and the pin is missing or
  /// the digest fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packBirefnetGeneral);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialBirefnetGeneralPin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packBirefnetGeneral);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialBirefnetGeneralPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packBirefnetGeneral);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packBirefnetGeneral);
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
    return File(path).lengthSync() == officialBirefnetGeneralPin.sizeBytes;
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

  Future<BirefnetMatteResult> predict({
    String? imagePath,
    String? lockMask,
    String? baseMatte,
    String? outputMatte,
    bool loadOnly = false,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'birefnet');
    }
    final checkpoint = await resolveOfficialModelPath();
    if (!loadOnly && (imagePath == null || imagePath.isEmpty)) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'image');
    }
    final tmp = Directory.systemTemp.createTempSync('studio-birefnet-out-');
    final outPath = '${tmp.path}/result.json';
    try {
      final args = <String>[
        '--checkpoint',
        checkpoint,
        '--output-json',
        outPath,
      ];
      if (loadOnly) {
        args.add('--load-only');
      } else {
        args.addAll(['--image', imagePath!]);
        if (lockMask != null) {
          args.addAll(['--lock-mask', lockMask]);
        }
        if (baseMatte != null) {
          args.addAll(['--base-matte', baseMatte]);
        }
        if (outputMatte != null) {
          args.addAll(['--output-matte', outputMatte]);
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
        throw StudioException(code, 'birefnet exit ${result.exitCode}');
      }
      final jsonMap =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (jsonMap['cloudJobStarted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudBirefnet',
        );
      }
      if (jsonMap['originalOverwritten'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'overwriteOriginal',
        );
      }
      if (jsonMap['binaryMaskTreatedAsMatting'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'binaryMaskAsMatting',
        );
      }
      if (jsonMap['backgroundFilled'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'mattingAsFill',
        );
      }
      if (jsonMap['trustRemoteCodeUsed'] == true ||
          jsonMap['fromPretrainedUsed'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'trustRemoteCode');
      }
      if (jsonMap['coremlUsed'] == true ||
          jsonMap['mobileReadyClaimed'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'mobileClaim');
      }
      if (jsonMap['iouMedianInvented'] == true ||
          jsonMap['fillReviewMedianInvented'] == true) {
        throw const StudioException('V011_GATE_UNMET', 'inventedMedian');
      }
      return BirefnetMatteResult.fromJson(jsonMap);
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }

  /// V-011 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v011Met}) {
    if (!v011Met) {
      throw const StudioException('V011_GATE_UNMET', 'autoAccept');
    }
  }
}
