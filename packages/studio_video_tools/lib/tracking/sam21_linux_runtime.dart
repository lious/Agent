import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Official facebookresearch/sam2 source used by the Linux run path.
/// Compatible with the Increment 4.58 official SAM 2.1 Hiera Tiny
/// weight pin. This is not SAM 2.0 and not SAM 3.
const officialSam21Repo = 'https://github.com/facebookresearch/sam2';
const officialSam21SourceRevision = '2b90b9f5ceec907a1c18123530e92e794ad901a4';
const officialSam21PackSourceRevision =
    'aa9b8722d0585b661ded4b3dff1bd103540554ae';
const officialSam21ModelType = 'sam2.1_hiera_tiny';
const officialSam21ModelCfg = 'configs/sam2.1/sam2.1_hiera_t.yaml';
const officialSam21ImageSize = 1024;
const officialSam21WeightsOnly = true;
const officialSam21Backend = 'cpu';
const officialSam21CudaExtensionBuilt = false;

const defaultStudioSam21RunPaths = [
  '/workspace/toolchains/sam2-runtime/bin/studio-sam21-run',
];

/// Result of a real Linux SAM 2.1 Hiera Tiny memory-propagation pass.
/// This is not a V-012 pass claim, not temporal inpaint, not a CUDA,
/// CoreML, or mobile success, and does not auto-promote a cloud job.
final class Sam21PropagateResult {
  Sam21PropagateResult({
    required this.checkpointPath,
    required this.digestSha256,
    required this.backend,
    required this.sourceRevision,
    required this.packSourceRevision,
    required this.modelType,
    required this.modelCfg,
    required this.weightsOnly,
    required this.officialLoadUsedTorchLoadWithoutWeightsOnly,
    required this.officialOnnxUsedAsRunPath,
    required this.officialCoremlUsedAsRunPath,
    required this.sam20CheckpointUsed,
    required this.sam3Used,
    required this.fromPretrainedUsed,
    required this.cudaUsed,
    required this.coremlUsed,
    required this.mobileReadyClaimed,
    required this.bboxTreatedAsStableRepair,
    required this.perFrameLamaTreatedAsStableRepair,
    required this.temporalInpaintOpened,
    required this.advancedInpaintPassed,
    required this.originalOverwritten,
    required this.cloudJobStarted,
    required this.iouMedianInvented,
    required this.identitySwitchFieldMeasurementInvented,
    required this.temporalInpaintReviewMedianInvented,
    required this.networkRequestCount,
    required this.lockedRegionPixelChange,
    required this.lockedRegionChangedPixels,
    required this.cutClearedMemory,
    required this.identityInheritedAcrossCut,
    this.outputDir,
    this.originalWidth,
    this.originalHeight,
    this.imageSize = officialSam21ImageSize,
    this.promptForegroundPixels,
    this.cutFrame,
    this.loadOnly = false,
    this.fillHolesPostprocessSkipped = true,
    this.officialCudaExtensionBuilt = officialSam21CudaExtensionBuilt,
    this.postCutObjectIds = const [],
  });

  final String checkpointPath,
      digestSha256,
      backend,
      sourceRevision,
      packSourceRevision,
      modelType,
      modelCfg;
  final String? outputDir;
  final bool weightsOnly,
      officialLoadUsedTorchLoadWithoutWeightsOnly,
      officialOnnxUsedAsRunPath,
      officialCoremlUsedAsRunPath,
      sam20CheckpointUsed,
      sam3Used,
      fromPretrainedUsed,
      cudaUsed,
      coremlUsed,
      mobileReadyClaimed,
      bboxTreatedAsStableRepair,
      perFrameLamaTreatedAsStableRepair,
      temporalInpaintOpened,
      advancedInpaintPassed,
      originalOverwritten,
      cloudJobStarted,
      iouMedianInvented,
      identitySwitchFieldMeasurementInvented,
      temporalInpaintReviewMedianInvented,
      cutClearedMemory,
      identityInheritedAcrossCut,
      loadOnly,
      fillHolesPostprocessSkipped,
      officialCudaExtensionBuilt;
  final int networkRequestCount,
      lockedRegionPixelChange,
      lockedRegionChangedPixels;
  final int? originalWidth,
      originalHeight,
      imageSize,
      promptForegroundPixels,
      cutFrame;
  final List<int> postCutObjectIds;

  factory Sam21PropagateResult.fromJson(Map<String, dynamic> json) {
    return Sam21PropagateResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      digestSha256: json['digestSha256'] as String? ?? '',
      backend: json['backend'] as String? ?? officialSam21Backend,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialSam21SourceRevision,
      packSourceRevision:
          json['packSourceRevision'] as String? ??
          officialSam21PackSourceRevision,
      modelType: json['modelType'] as String? ?? officialSam21ModelType,
      modelCfg: json['modelCfg'] as String? ?? officialSam21ModelCfg,
      weightsOnly: json['weightsOnly'] as bool? ?? officialSam21WeightsOnly,
      officialLoadUsedTorchLoadWithoutWeightsOnly:
          json['officialLoadUsedTorchLoadWithoutWeightsOnly'] as bool? ?? false,
      officialOnnxUsedAsRunPath:
          json['officialOnnxUsedAsRunPath'] as bool? ?? false,
      officialCoremlUsedAsRunPath:
          json['officialCoremlUsedAsRunPath'] as bool? ?? false,
      sam20CheckpointUsed: json['sam20CheckpointUsed'] as bool? ?? false,
      sam3Used: json['sam3Used'] as bool? ?? false,
      fromPretrainedUsed: json['fromPretrainedUsed'] as bool? ?? false,
      cudaUsed: json['cudaUsed'] as bool? ?? false,
      coremlUsed: json['coremlUsed'] as bool? ?? false,
      mobileReadyClaimed: json['mobileReadyClaimed'] as bool? ?? false,
      bboxTreatedAsStableRepair:
          json['bboxTreatedAsStableRepair'] as bool? ?? false,
      perFrameLamaTreatedAsStableRepair:
          json['perFrameLamaTreatedAsStableRepair'] as bool? ?? false,
      temporalInpaintOpened: json['temporalInpaintOpened'] as bool? ?? false,
      advancedInpaintPassed: json['advancedInpaintPassed'] as bool? ?? false,
      originalOverwritten: json['originalOverwritten'] as bool? ?? false,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
      iouMedianInvented: json['iouMedianInvented'] as bool? ?? false,
      identitySwitchFieldMeasurementInvented:
          json['identitySwitchFieldMeasurementInvented'] as bool? ?? false,
      temporalInpaintReviewMedianInvented:
          json['temporalInpaintReviewMedianInvented'] as bool? ?? false,
      networkRequestCount: (json['networkRequestCount'] as num?)?.round() ?? 0,
      lockedRegionPixelChange:
          (json['lockedRegionPixelChange'] as num?)?.round() ?? 0,
      lockedRegionChangedPixels:
          (json['lockedRegionChangedPixels'] as num?)?.round() ?? 0,
      cutClearedMemory: json['cutClearedMemory'] as bool? ?? false,
      identityInheritedAcrossCut:
          json['identityInheritedAcrossCut'] as bool? ?? false,
      outputDir: json['outputDir'] as String?,
      originalWidth: (json['originalWidth'] as num?)?.round(),
      originalHeight: (json['originalHeight'] as num?)?.round(),
      imageSize: (json['imageSize'] as num?)?.round() ?? officialSam21ImageSize,
      promptForegroundPixels: (json['promptForegroundPixels'] as num?)?.round(),
      cutFrame: (json['cutFrame'] as num?)?.round(),
      loadOnly: json['loadOnly'] as bool? ?? false,
      fillHolesPostprocessSkipped:
          json['fillHolesPostprocessSkipped'] as bool? ?? true,
      officialCudaExtensionBuilt:
          json['officialCudaExtensionBuilt'] as bool? ?? false,
      postCutObjectIds: [
        for (final item in json['postCutObjectIds'] as List? ?? const [])
          (item as num).round(),
      ],
    );
  }
}

/// Linux run path that loads the already-installed official
/// sam2.1-hiera-tiny@1.0.0 checkpoint through the shared installer
/// module and invokes the official facebookresearch/sam2 CPU video
/// predictor. Missing pack or runtime does not block manual editing
/// and is not auto-promoted to a paid cloud job. Frozen
/// MaskTrackService contracts, including propagateMemory, are not
/// rewritten.
final class Sam21LinuxRuntime {
  Sam21LinuxRuntime({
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
  bool get bboxTreatedAsStableRepair => false;
  bool get perFrameLamaTreatedAsStableRepair => false;
  bool get temporalInpaintOpened => false;
  bool get mobileReadyClaimed => false;
  bool get sam20CheckpointUsed => false;
  bool get sam3Used => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_SAM21_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioSam21RunPaths,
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
      final candidate = File('${dir.path}/tools/spikes/sam2/studio-sam21-run');
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/sam2/studio-sam21-run';
  }

  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packSam21HieraTiny);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialSam21HieraTinyPin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packSam21HieraTiny);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialSam21HieraTinyPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packSam21HieraTiny);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packSam21HieraTiny);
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
    return File(path).lengthSync() == officialSam21HieraTinyPin.sizeBytes;
  }

  Future<String> _sha256File(String path) async {
    final bytes = await File(path).readAsBytes();
    return sha256.convert(bytes).toString();
  }

  Future<Sam21PropagateResult> propagate({
    String? framesDir,
    List<double>? point,
    int pointLabel = 1,
    List<double>? box,
    int promptFrame = 0,
    int? cutFrame,
    int objectId = 1,
    String? lockMask,
    String? baseMask,
    String? outputDir,
    bool loadOnly = false,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'sam21');
    }
    final checkpoint = await resolveOfficialModelPath();
    if (!loadOnly && (framesDir == null || framesDir.isEmpty)) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'frames');
    }
    if (!loadOnly && point == null && box == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'prompt');
    }
    final tmp = Directory.systemTemp.createTempSync('studio-sam21-out-');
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
        args.addAll([
          '--frames-dir',
          framesDir!,
          '--prompt-frame',
          '$promptFrame',
          '--object-id',
          '$objectId',
        ]);
        if (point != null) {
          if (point.length != 2) {
            throw const StudioException('INVALID_ID', 'point');
          }
          args.addAll([
            '--point',
            '${point[0]},${point[1]}',
            '--point-label',
            '$pointLabel',
          ]);
        }
        if (box != null) {
          if (box.length != 4) {
            throw const StudioException('INVALID_ID', 'box');
          }
          args.addAll(['--box', '${box[0]},${box[1]},${box[2]},${box[3]}']);
        }
        if (cutFrame != null) {
          args.addAll(['--cut-frame', '$cutFrame']);
        }
        if (lockMask != null) {
          args.addAll(['--lock-mask', lockMask]);
        }
        if (baseMask != null) {
          args.addAll(['--base-mask', baseMask]);
        }
        if (outputDir != null) {
          args.addAll(['--output-dir', outputDir]);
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
        throw StudioException(code, 'sam21 exit ${result.exitCode}');
      }
      final jsonMap =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (jsonMap['cloudJobStarted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudSam21',
        );
      }
      if (jsonMap['originalOverwritten'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'overwriteOriginal',
        );
      }
      if (jsonMap['identityInheritedAcrossCut'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'identityAcrossCut',
        );
      }
      if (jsonMap['bboxTreatedAsStableRepair'] == true ||
          jsonMap['perFrameLamaTreatedAsStableRepair'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'stableRepair',
        );
      }
      if (jsonMap['sam20CheckpointUsed'] == true ||
          jsonMap['sam3Used'] == true ||
          jsonMap['fromPretrainedUsed'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'wrongCheckpoint');
      }
      if (jsonMap['coremlUsed'] == true ||
          jsonMap['mobileReadyClaimed'] == true ||
          jsonMap['cudaUsed'] == true) {
        throw const StudioException(
          'MODEL_ABI_UNVERIFIED',
          'mobileOrCudaClaim',
        );
      }
      if (jsonMap['iouMedianInvented'] == true ||
          jsonMap['identitySwitchFieldMeasurementInvented'] == true ||
          jsonMap['temporalInpaintReviewMedianInvented'] == true) {
        throw const StudioException('V012_GATE_UNMET', 'inventedMedian');
      }
      return Sam21PropagateResult.fromJson(jsonMap);
    } finally {
      tmp.deleteSync(recursive: true);
    }
  }

  /// V-012 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v012Met}) {
    if (!v012Met) {
      throw const StudioException('V012_GATE_UNMET', 'autoAccept');
    }
  }
}
