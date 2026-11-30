import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Official ChaoningZhang/MobileSAM source used by the Linux run path.
/// Compatible with the Increment 4.56 official vit_t weight pin.
const officialMobilesamRepo = 'https://github.com/ChaoningZhang/MobileSAM';
const officialMobilesamSourceRevision =
    'f706ad9c4eb7f219c00d9050e46328518ffb65d2';
const officialMobilesamPackSourceRevision =
    'a509aac54fdd7af59f843135f2f7cee307283c88';
const officialMobilesamModelType = 'vit_t';
const officialMobilesamEncoderImgSize = 1024;
const officialMobilesamWeightsOnly = true;
const officialMobilesamBackend = 'cpu';

/// Official export_onnx_model.py exports the prompt encoder + mask
/// decoder with image_embeddings input. The image encoder is not
/// already exported.
const officialMobilesamOnnxExportsImageEncoder = false;

const defaultStudioMobilesamRunPaths = [
  '/workspace/toolchains/mobilesam-runtime/bin/studio-mobilesam-run',
];

/// Result of a real Linux MobileSAM vit_t point/box pass. This is not
/// a V-011 pass claim, not matting, not background fill, and does not
/// auto-promote a cloud job or invent a CoreML/mobile success.
final class MobileSamMaskResult {
  MobileSamMaskResult({
    required this.checkpointPath,
    required this.digestSha256,
    required this.backend,
    required this.sourceRevision,
    required this.packSourceRevision,
    required this.modelType,
    required this.weightsOnly,
    required this.imageEncoder,
    required this.imageEncoderExported,
    required this.officialOnnxExportsImageEncoder,
    required this.officialOnnxUsedAsRunPath,
    required this.paddingInverseApplied,
    required this.cudaUsed,
    required this.coremlUsed,
    required this.mobileReadyClaimed,
    required this.readmeTimingsExtrapolatedToMobile,
    required this.binaryMaskTreatedAsMatting,
    required this.backgroundFilled,
    required this.originalOverwritten,
    required this.cloudJobStarted,
    required this.iouMedianInvented,
    required this.fillReviewMedianInvented,
    required this.networkRequestCount,
    required this.lockedRegionPixelChange,
    required this.lockedRegionChangedPixels,
    this.outputMask,
    this.originalWidth,
    this.originalHeight,
    this.inputSize = const [],
    this.selectedMaskIndex,
    this.modelPredictedIou,
    this.foregroundPixels,
    this.loadOnly = false,
  });

  final String checkpointPath,
      digestSha256,
      backend,
      sourceRevision,
      packSourceRevision,
      modelType,
      imageEncoder;
  final String? outputMask;
  final bool weightsOnly,
      imageEncoderExported,
      officialOnnxExportsImageEncoder,
      officialOnnxUsedAsRunPath,
      paddingInverseApplied,
      cudaUsed,
      coremlUsed,
      mobileReadyClaimed,
      readmeTimingsExtrapolatedToMobile,
      binaryMaskTreatedAsMatting,
      backgroundFilled,
      originalOverwritten,
      cloudJobStarted,
      iouMedianInvented,
      fillReviewMedianInvented,
      loadOnly;
  final int networkRequestCount, lockedRegionPixelChange, lockedRegionChangedPixels;
  final int? originalWidth, originalHeight, selectedMaskIndex, foregroundPixels;
  final List<int> inputSize;
  final double? modelPredictedIou;

  factory MobileSamMaskResult.fromJson(Map<String, dynamic> json) {
    return MobileSamMaskResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      digestSha256: json['digestSha256'] as String? ?? '',
      backend: json['backend'] as String? ?? officialMobilesamBackend,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialMobilesamSourceRevision,
      packSourceRevision:
          json['packSourceRevision'] as String? ??
          officialMobilesamPackSourceRevision,
      modelType: json['modelType'] as String? ?? officialMobilesamModelType,
      weightsOnly:
          json['weightsOnly'] as bool? ?? officialMobilesamWeightsOnly,
      imageEncoder:
          json['imageEncoder'] as String? ?? 'official-tinyvit-pytorch',
      imageEncoderExported: json['imageEncoderExported'] as bool? ?? false,
      officialOnnxExportsImageEncoder:
          json['officialOnnxExportsImageEncoder'] as bool? ?? false,
      officialOnnxUsedAsRunPath:
          json['officialOnnxUsedAsRunPath'] as bool? ?? false,
      paddingInverseApplied: json['paddingInverseApplied'] as bool? ?? false,
      cudaUsed: json['cudaUsed'] as bool? ?? false,
      coremlUsed: json['coremlUsed'] as bool? ?? false,
      mobileReadyClaimed: json['mobileReadyClaimed'] as bool? ?? false,
      readmeTimingsExtrapolatedToMobile:
          json['readmeTimingsExtrapolatedToMobile'] as bool? ?? false,
      binaryMaskTreatedAsMatting:
          json['binaryMaskTreatedAsMatting'] as bool? ?? false,
      backgroundFilled: json['backgroundFilled'] as bool? ?? false,
      originalOverwritten: json['originalOverwritten'] as bool? ?? false,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
      iouMedianInvented: json['iouMedianInvented'] as bool? ?? false,
      fillReviewMedianInvented:
          json['fillReviewMedianInvented'] as bool? ?? false,
      networkRequestCount:
          (json['networkRequestCount'] as num?)?.round() ?? 0,
      lockedRegionPixelChange:
          (json['lockedRegionPixelChange'] as num?)?.round() ?? 0,
      lockedRegionChangedPixels:
          (json['lockedRegionChangedPixels'] as num?)?.round() ?? 0,
      outputMask: json['outputMask'] as String?,
      originalWidth: (json['originalWidth'] as num?)?.round(),
      originalHeight: (json['originalHeight'] as num?)?.round(),
      inputSize: [
        for (final item in json['inputSize'] as List? ?? const [])
          (item as num).round(),
      ],
      selectedMaskIndex: (json['selectedMaskIndex'] as num?)?.round(),
      modelPredictedIou: (json['modelPredictedIou'] as num?)?.toDouble(),
      foregroundPixels: (json['foregroundPixels'] as num?)?.round(),
      loadOnly: json['loadOnly'] as bool? ?? false,
    );
  }
}

/// Linux run path that loads the already-installed official
/// mobilesam-vit-t@1.0.0 checkpoint through the shared installer
/// module and invokes the official ChaoningZhang/MobileSAM CPU
/// runner (complete TinyViT encoder + prompt encoder + mask decoder).
/// Missing pack or runtime does not block manual editing and is not
/// auto-promoted to a paid cloud job. Frozen EraseLayerSession
/// contracts are not rewritten.
final class MobileSamLinuxRuntime {
  MobileSamLinuxRuntime({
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
  bool get officialOnnxExportsImageEncoder => false;
  bool get imageEncoderExported => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_MOBILESAM_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioMobilesamRunPaths,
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
        '${dir.path}/tools/spikes/mobilesam/studio-mobilesam-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/mobilesam/studio-mobilesam-run';
  }

  /// Resolves the installed official checkpoint and checks size plus
  /// sha256 against the pin. Re-downloads through the shared module
  /// only when [allowRedownload] is set and the pin is missing or
  /// the digest fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packMobilesamVitT);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialMobilesamVitTPin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packMobilesamVitT);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialMobilesamVitTPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packMobilesamVitT);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packMobilesamVitT);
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
    return File(path).lengthSync() == officialMobilesamVitTPin.sizeBytes;
  }

  Future<String> _sha256File(String path) async {
    final bytes = await File(path).readAsBytes();
    return sha256.convert(bytes).toString();
  }

  Future<MobileSamMaskResult> predict({
    String? imagePath,
    List<double>? point,
    int pointLabel = 1,
    List<double>? box,
    String? lockMask,
    String? baseMask,
    String? outputMask,
    bool loadOnly = false,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'mobilesam');
    }
    final checkpoint = await resolveOfficialModelPath();
    if (!loadOnly && (imagePath == null || imagePath.isEmpty)) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'image');
    }
    if (!loadOnly && point == null && box == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'prompt');
    }
    final tmp = Directory.systemTemp.createTempSync('studio-mobilesam-out-');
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
        if (point != null) {
          if (point.length != 2) {
            throw const StudioException('INVALID_ID', 'point');
          }
          args.addAll(['--point', '${point[0]},${point[1]}', '--point-label', '$pointLabel']);
        }
        if (box != null) {
          if (box.length != 4) {
            throw const StudioException('INVALID_ID', 'box');
          }
          args.addAll(['--box', '${box[0]},${box[1]},${box[2]},${box[3]}']);
        }
        if (lockMask != null) {
          args.addAll(['--lock-mask', lockMask]);
        }
        if (baseMask != null) {
          args.addAll(['--base-mask', baseMask]);
        }
        if (outputMask != null) {
          args.addAll(['--output-mask', outputMask]);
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
        throw StudioException(code, 'mobilesam exit ${result.exitCode}');
      }
      final jsonMap =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (jsonMap['cloudJobStarted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudMobilesam',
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
      if (jsonMap['imageEncoderExported'] == true ||
          jsonMap['officialOnnxUsedAsRunPath'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'encoderExport');
      }
      if (jsonMap['coremlUsed'] == true ||
          jsonMap['mobileReadyClaimed'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'mobileClaim');
      }
      if (jsonMap['iouMedianInvented'] == true ||
          jsonMap['fillReviewMedianInvented'] == true) {
        throw const StudioException('V011_GATE_UNMET', 'inventedMedian');
      }
      return MobileSamMaskResult.fromJson(jsonMap);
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
