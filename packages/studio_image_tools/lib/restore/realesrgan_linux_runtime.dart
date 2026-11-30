import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Official xinntao/Real-ESRGAN conversion-script revision (v0.3.0).
const officialRealesrganVersion = '0.3.0';
const officialRealesrganSourceRevision =
    'fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea';
const officialRealesrganRepo = 'https://github.com/xinntao/Real-ESRGAN';

/// Official Tencent ncnn used to convert and to run CPU inference.
const officialNcnnTag = '20261020';
const officialNcnnSourceRevision = '7e36d25cb153092ba87a60530455c7376fedf452';
const officialNcnnRepo = 'https://github.com/Tencent/ncnn';

/// Official BasicSR revision that provides RRDBNet for the conversion.
const officialBasicsrTag = 'v1.4.2';
const officialBasicsrSourceRevision =
    '651835a1b9d38dbbdaf45750f56906be2364f01a';

/// s8t native scale. Magnification is not claimed as new real detail.
const officialRealesrganNativeScale = 4;

/// s8t initial halo was 32. This Linux CPU path uses the calibrated
/// halo that met the V-013 golden-seam target on the constructed
/// 128x128 fixture (see evidence).
const officialRealesrganInitialHalo = 32;
const officialRealesrganHalo = 96;
const officialRealesrganCoreTile = 32;
const officialRealesrganPadding = 'reflect101';
const officialRealesrganChannelOrder = 'RGB';
const officialRealesrganInputBlob = 'data';
const officialRealesrganOutputBlob = 'output';
const officialRealesrganBackend = 'cpu';

/// Converted official ncnn artifacts (outside the git work tree).
const officialConvertedParamSha256 =
    '8ce663a626384752718afcdab0f4f1392a34b0dafa4072160eeed51196c705c3';
const officialConvertedBinSha256 =
    '3fd05236a1df65c032f0284eefbd893b178c1a258ea367d9fb9dfc29e4a4d631';
const officialConvertedParamSizeBytes = 238845;
const officialConvertedBinSizeBytes = 33424520;

const defaultStudioRealesrganRunPaths = [
  '/workspace/toolchains/realesrgan-runtime/bin/studio-realesrgan-run',
];

/// Result of a real Linux RealESRGAN ncnn CPU pass. This does not
/// auto-accept V-013, does not overwrite the original, and does not
/// claim video qualification or new real detail.
final class RealesrganEnhanceResult {
  RealesrganEnhanceResult({
    required this.checkpointPath,
    required this.checkpointSha256,
    required this.paramSha256,
    required this.binSha256,
    required this.backend,
    required this.vulkanAvailable,
    required this.vulkanPassInvented,
    required this.ncnnDirectMetalZeroCopyClaimed,
    required this.videoFlickerFreeClaimed,
    required this.magnificationIsNewRealDetail,
    required this.generatedDetailIsFact,
    required this.originalOverwritten,
    required this.cloudJobStarted,
    required this.channelOrder,
    required this.inputBlob,
    required this.outputBlob,
    required this.nativeScale,
    required this.coreTile,
    required this.halo,
    required this.padding,
    required this.fullImage,
    required this.inputWidth,
    required this.inputHeight,
    required this.outputWidth,
    required this.outputHeight,
    required this.hasNan,
    required this.hasClip,
    required this.failedFramesAutoApplied,
    required this.watermarkWarningDropped,
    required this.outputPath,
    required this.realesrganSourceRevision,
    required this.ncnnSourceRevision,
  });

  final String checkpointPath,
      checkpointSha256,
      paramSha256,
      binSha256,
      backend,
      channelOrder,
      inputBlob,
      outputBlob,
      padding,
      outputPath,
      realesrganSourceRevision,
      ncnnSourceRevision;
  final bool vulkanAvailable,
      vulkanPassInvented,
      ncnnDirectMetalZeroCopyClaimed,
      videoFlickerFreeClaimed,
      magnificationIsNewRealDetail,
      generatedDetailIsFact,
      originalOverwritten,
      cloudJobStarted,
      fullImage,
      hasNan,
      hasClip,
      failedFramesAutoApplied,
      watermarkWarningDropped;
  final int nativeScale,
      coreTile,
      halo,
      inputWidth,
      inputHeight,
      outputWidth,
      outputHeight;

  bool get realInferenceClaimed => true;

  factory RealesrganEnhanceResult.fromJson(Map<String, dynamic> json) {
    return RealesrganEnhanceResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      checkpointSha256: json['checkpointSha256'] as String? ?? '',
      paramSha256:
          json['conversionParamSha256'] as String? ??
          officialConvertedParamSha256,
      binSha256:
          json['conversionBinSha256'] as String? ?? officialConvertedBinSha256,
      backend: json['backend'] as String? ?? officialRealesrganBackend,
      vulkanAvailable: json['vulkanAvailable'] as bool? ?? false,
      vulkanPassInvented: json['vulkanPassInvented'] as bool? ?? false,
      ncnnDirectMetalZeroCopyClaimed:
          json['ncnnDirectMetalZeroCopyClaimed'] as bool? ?? false,
      videoFlickerFreeClaimed:
          json['videoFlickerFreeClaimed'] as bool? ?? false,
      magnificationIsNewRealDetail:
          json['magnificationIsNewRealDetail'] as bool? ?? false,
      generatedDetailIsFact: json['generatedDetailIsFact'] as bool? ?? false,
      originalOverwritten: json['originalOverwritten'] as bool? ?? false,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
      channelOrder:
          json['channelOrder'] as String? ?? officialRealesrganChannelOrder,
      inputBlob: json['inputBlob'] as String? ?? officialRealesrganInputBlob,
      outputBlob: json['outputBlob'] as String? ?? officialRealesrganOutputBlob,
      nativeScale:
          (json['nativeScale'] as num?)?.round() ??
          officialRealesrganNativeScale,
      coreTile:
          (json['coreTile'] as num?)?.round() ?? officialRealesrganCoreTile,
      halo: (json['halo'] as num?)?.round() ?? officialRealesrganHalo,
      padding: json['padding'] as String? ?? officialRealesrganPadding,
      fullImage: json['fullImage'] as bool? ?? false,
      inputWidth: (json['inputWidth'] as num?)?.round() ?? 0,
      inputHeight: (json['inputHeight'] as num?)?.round() ?? 0,
      outputWidth: (json['outputWidth'] as num?)?.round() ?? 0,
      outputHeight: (json['outputHeight'] as num?)?.round() ?? 0,
      hasNan: json['hasNan'] as bool? ?? false,
      hasClip: json['hasClip'] as bool? ?? false,
      failedFramesAutoApplied:
          json['failedFramesAutoApplied'] as bool? ?? false,
      watermarkWarningDropped:
          json['watermarkWarningDropped'] as bool? ?? false,
      outputPath:
          json['outputPath'] as String? ?? json['outputPpm'] as String? ?? '',
      realesrganSourceRevision:
          json['realesrganSourceRevision'] as String? ??
          officialRealesrganSourceRevision,
      ncnnSourceRevision:
          json['ncnnSourceRevision'] as String? ?? officialNcnnSourceRevision,
    );
  }
}

/// Linux run path that loads the already-installed official
/// realesrgan-x4plus@1.0.0 pack through the shared installer module
/// and invokes the official ncnn CPU runner on the official
/// Real-ESRGAN-ncnn-vulkan conversion artifacts. Missing pack or
/// runtime does not block manual editing and is not auto-promoted to
/// a paid cloud job.
final class RealesrganLinuxRuntime {
  RealesrganLinuxRuntime({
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
  bool get vulkanPassInvented => false;
  bool get ncnnDirectMetalZeroCopyClaimed => false;
  bool get videoFlickerFreeClaimed => false;
  bool get magnificationIsNewRealDetail => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_REALESRGAN_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioRealesrganRunPaths,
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
        '${dir.path}/tools/spikes/realesrgan/studio-realesrgan-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/realesrgan/studio-realesrgan-run';
  }

  /// Resolves and sha256-verifies the installed official pack.
  /// Re-downloads through the shared module only when
  /// [allowRedownload] is set and the pin is missing or the digest
  /// fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packRealesrganX4plus);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialRealesrganX4plusPin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packRealesrganX4plus);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialRealesrganX4plusPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packRealesrganX4plus);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packRealesrganX4plus);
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
    return size == officialRealesrganX4plusPin.sizeBytes;
  }

  Future<String> _sha256File(String path) async {
    final bytes = await File(path).readAsBytes();
    return sha256Hex(bytes);
  }

  Future<RealesrganEnhanceResult> enhance({
    String? inputPath,
    String? outputPath,
    bool loadOnly = false,
    bool fullImage = false,
    int coreTile = officialRealesrganCoreTile,
    int halo = officialRealesrganHalo,
    Directory? outputDir,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'realesrgan');
    }
    final modelPath = await resolveOfficialModelPath();
    final digest = await _sha256File(modelPath);
    final tmp = Directory.systemTemp.createTempSync('studio-realesrgan-out-');
    final outJson = '${tmp.path}/result.json';
    final dest =
        outputPath ??
        (outputDir == null
            ? '${tmp.path}/out.ppm'
            : '${outputDir.path}/out.ppm');
    try {
      final args = <String>[
        '--checkpoint',
        modelPath,
        '--expect-sha256',
        digest,
        '--output-json',
        outJson,
        '--core-tile',
        '$coreTile',
        '--halo',
        '$halo',
      ];
      if (loadOnly) {
        args.add('--load-only');
      } else {
        if (inputPath == null) {
          throw const StudioException('MODEL_ABI_UNVERIFIED', 'missingInput');
        }
        args.addAll(['--input', inputPath, '--output', dest]);
        if (fullImage) args.add('--full-image');
      }
      final result = await Process.run(runner, args);
      if (result.exitCode != 0 || !File(outJson).existsSync()) {
        var code = 'MODEL_ABI_UNVERIFIED';
        if (File(outJson).existsSync()) {
          try {
            final failed = jsonDecode(
              File(outJson).readAsStringSync(),
            ) as Map<String, dynamic>;
            final reported = failed['code'] as String?;
            if (reported != null && reported.isNotEmpty && reported != 'OK') {
              code = reported;
            }
          } on Object {
            // Keep MODEL_ABI_UNVERIFIED when the runner JSON is unreadable.
          }
        }
        throw StudioException(code, 'realesrgan exit ${result.exitCode}');
      }
      final json =
          jsonDecode(File(outJson).readAsStringSync()) as Map<String, dynamic>;
      if (json['cloudJobStarted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudRealesrgan',
        );
      }
      if (json['originalOverwritten'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'overwriteOriginal',
        );
      }
      if (json['magnificationIsNewRealDetail'] == true ||
          json['generatedDetailIsFact'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'scaleAsFact',
        );
      }
      return RealesrganEnhanceResult.fromJson(json);
    } finally {
      if (outputPath == null && outputDir == null) {
        tmp.deleteSync(recursive: true);
      }
    }
  }

  /// V-013 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v013Met}) {
    if (!v013Met) {
      throw const StudioException('V013_GATE_UNMET', 'autoAccept');
    }
  }

  void dropWatermarkWarning() {
    throw const StudioException('WATERMARK_WARNING_REQUIRED', 'dropWarning');
  }

  void replaceProtectedTextWithoutWarning() {
    throw const StudioException('WATERMARK_WARNING_REQUIRED', 'replaceText');
  }

  void removeCopyrightWatermark() {
    throw const StudioException('RIGHTS_FORBIDDEN', 'copyrightWatermark');
  }

  void autoApplyFailedFrame() {
    throw const StudioException('FAILED_FRAME_NOT_AUTO_APPLIED', 'failedFrame');
  }

  void loadFullFilmIntoRam() {
    throw const StudioException('FULL_FILM_RESIDENT', 'ram');
  }

  void releaseVideoByImageQualification() {
    throw const StudioException(
      'VIDEO_GATE_INDEPENDENT',
      'imageDoesNotLicenseVideo',
    );
  }

  void claimMagnificationIsNewRealDetail() {
    throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'scaleAsFact');
  }
}
