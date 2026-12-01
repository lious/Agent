import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

/// Official advimman/lama source used by the Linux run path.
/// Compatible with the Increment 4.62 official big-lama zip pin.
const officialLamaRepo = 'https://github.com/advimman/lama';
const officialLamaSourceRevision = '786f5936b27fb3dacd2b1ad799e4de968ea697e7';
const officialLamaArtifactRevision = '05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9';
const officialLamaPadModulo = 8;
const officialLamaBackend = 'cpu';

/// Official best.ckpt is a PyTorch Lightning checkpoint. Current torch
/// defaults `weights_only=True`, which cannot reconstruct Lightning
/// ModelCheckpoint metadata. After official digest verify, the trusted
/// official file is loaded with `weights_only=False`.
const officialLamaWeightsOnly = false;
const officialLamaTrustRemoteCode = false;

const defaultStudioLamaRunPaths = [
  '/workspace/toolchains/lama-runtime/bin/studio-lama-run',
];

/// Result of a real Linux LaMa big ROI-fill pass. This is not a V-011
/// pass claim, not matting, not MobileSAM point/box, not I-045, and
/// does not auto-promote a cloud job or invent a CoreML/mobile
/// success. A binary mask is not matting. Matting is not background
/// fill.
final class LamaInpaintResult {
  LamaInpaintResult({
    required this.checkpointPath,
    required this.digestSha256,
    required this.backend,
    required this.sourceRevision,
    required this.artifactRevision,
    required this.weightsOnly,
    required this.trustRemoteCodeUsed,
    required this.fromPretrainedUsed,
    required this.officialPadApplied,
    required this.officialUnpadApplied,
    required this.bestCkptRenamedToLastCkpt,
    required this.refinePredictUsed,
    required this.onnxOrCoremlConversionOpened,
    required this.cudaUsed,
    required this.coremlUsed,
    required this.mobileReadyClaimed,
    required this.binaryMaskTreatedAsMatting,
    required this.mattingTreatedAsBackgroundFill,
    required this.originalOverwritten,
    required this.cloudJobStarted,
    required this.iouMedianInvented,
    required this.fillReviewMedianInvented,
    required this.i045Started,
    required this.networkRequestCount,
    required this.lockedRegionPixelChange,
    required this.lockedRegionChangedPixels,
    required this.unmaskedPixelChange,
    this.outputImage,
    this.originalWidth,
    this.originalHeight,
    this.inputSize = const [],
    this.paddedSize = const [],
    this.outputSize = const [],
    this.missingKeys = const [],
    this.unexpectedKeys = const [],
    this.maskedDeltaVsHole = 0,
    this.hasNan = false,
    this.lamaIsRoiFill = true,
    this.loadOnly = false,
  });

  final String checkpointPath,
      digestSha256,
      backend,
      sourceRevision,
      artifactRevision;
  final String? outputImage;
  final bool weightsOnly,
      trustRemoteCodeUsed,
      fromPretrainedUsed,
      officialPadApplied,
      officialUnpadApplied,
      bestCkptRenamedToLastCkpt,
      refinePredictUsed,
      onnxOrCoremlConversionOpened,
      cudaUsed,
      coremlUsed,
      mobileReadyClaimed,
      binaryMaskTreatedAsMatting,
      mattingTreatedAsBackgroundFill,
      originalOverwritten,
      cloudJobStarted,
      iouMedianInvented,
      fillReviewMedianInvented,
      i045Started,
      hasNan,
      lamaIsRoiFill,
      loadOnly;
  final int networkRequestCount,
      lockedRegionPixelChange,
      lockedRegionChangedPixels,
      unmaskedPixelChange,
      maskedDeltaVsHole;
  final int? originalWidth, originalHeight;
  final List<int> inputSize, paddedSize, outputSize;
  final List<String> missingKeys, unexpectedKeys;

  factory LamaInpaintResult.fromJson(Map<String, dynamic> json) {
    List<int> ints(String key) => [
      for (final item in json[key] as List? ?? const []) (item as num).round(),
    ];
    List<String> strings(String key) => [
      for (final item in json[key] as List? ?? const []) item.toString(),
    ];
    final original = ints('originalSize');
    return LamaInpaintResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      digestSha256: json['digestSha256'] as String? ?? '',
      backend: json['backend'] as String? ?? officialLamaBackend,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialLamaSourceRevision,
      artifactRevision:
          json['artifactRevision'] as String? ?? officialLamaArtifactRevision,
      weightsOnly: json['weightsOnly'] as bool? ?? officialLamaWeightsOnly,
      trustRemoteCodeUsed: json['trustRemoteCodeUsed'] as bool? ?? false,
      fromPretrainedUsed: json['fromPretrainedUsed'] as bool? ?? false,
      officialPadApplied: json['officialPadApplied'] as bool? ?? false,
      officialUnpadApplied: json['officialUnpadApplied'] as bool? ?? false,
      bestCkptRenamedToLastCkpt:
          json['bestCkptRenamedToLastCkpt'] as bool? ?? false,
      refinePredictUsed: json['refinePredictUsed'] as bool? ?? false,
      onnxOrCoremlConversionOpened:
          json['onnxOrCoremlConversionOpened'] as bool? ?? false,
      cudaUsed: json['cudaUsed'] as bool? ?? false,
      coremlUsed: json['coremlUsed'] as bool? ?? false,
      mobileReadyClaimed: json['mobileReadyClaimed'] as bool? ?? false,
      binaryMaskTreatedAsMatting:
          json['binaryMaskTreatedAsMatting'] as bool? ?? false,
      mattingTreatedAsBackgroundFill:
          json['mattingTreatedAsBackgroundFill'] as bool? ?? false,
      originalOverwritten: json['originalOverwritten'] as bool? ?? false,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
      iouMedianInvented: json['iouMedianInvented'] as bool? ?? false,
      fillReviewMedianInvented:
          json['fillReviewMedianInvented'] as bool? ?? false,
      i045Started: json['i045Started'] as bool? ?? false,
      networkRequestCount: (json['networkRequestCount'] as num?)?.round() ?? 0,
      lockedRegionPixelChange:
          (json['lockedRegionPixelChange'] as num?)?.round() ?? 0,
      lockedRegionChangedPixels:
          (json['lockedRegionChangedPixels'] as num?)?.round() ?? 0,
      unmaskedPixelChange: (json['unmaskedPixelChange'] as num?)?.round() ?? 0,
      outputImage: json['outputImage'] as String?,
      originalWidth: original.isNotEmpty
          ? original[0]
          : (json['originalWidth'] as num?)?.round(),
      originalHeight: original.length > 1
          ? original[1]
          : (json['originalHeight'] as num?)?.round(),
      inputSize: ints('inputSize'),
      paddedSize: ints('paddedSize'),
      outputSize: ints('outputSize'),
      missingKeys: strings('missingKeys'),
      unexpectedKeys: strings('unexpectedKeys'),
      maskedDeltaVsHole: (json['maskedDeltaVsHole'] as num?)?.round() ?? 0,
      hasNan: json['hasNan'] as bool? ?? false,
      lamaIsRoiFill: json['lamaIsRoiFill'] as bool? ?? true,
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
/// lama-big@1.0.0 zip through the shared installer module and
/// invokes the official advimman/lama CPU runner. Missing pack or
/// runtime does not block manual editing and is not auto-promoted to
/// a paid cloud job. Frozen EraseLayerSession contracts are not
/// rewritten.
final class LamaLinuxRuntime {
  LamaLinuxRuntime({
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
  bool get mattingTreatedAsBackgroundFill => false;
  bool get mobileReadyClaimed => false;
  bool get trustRemoteCodeUsed => false;
  bool get fromPretrainedUsed => false;
  bool get i045Started => false;
  bool get bestCkptRenamedToLastCkpt => false;

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_LAMA_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioLamaRunPaths,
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
      final candidate = File('${dir.path}/tools/spikes/lama/studio-lama-run');
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/lama/studio-lama-run';
  }

  /// Resolves the installed official zip and checks size plus sha256
  /// against the pin. Re-downloads through the shared module only
  /// when [allowRedownload] is set and the pin is missing or the
  /// digest fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packLamaBig);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialLamaBigPin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packLamaBig);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialLamaBigPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packLamaBig);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packLamaBig);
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
    return File(path).lengthSync() == officialLamaBigPin.sizeBytes;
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

  Future<LamaInpaintResult> predict({
    String? imagePath,
    String? maskPath,
    String? lockMask,
    String? outputImage,
    bool loadOnly = false,
  }) async {
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'lama');
    }
    final packZip = await resolveOfficialModelPath();
    if (!loadOnly && (imagePath == null || imagePath.isEmpty)) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'image');
    }
    if (!loadOnly && (maskPath == null || maskPath.isEmpty)) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'mask');
    }
    final tmp = Directory.systemTemp.createTempSync('studio-lama-out-');
    final outPath = '${tmp.path}/result.json';
    try {
      final args = <String>['--pack-zip', packZip, '--output-json', outPath];
      if (loadOnly) {
        args.add('--load-only');
      } else {
        args.addAll(['--image', imagePath!, '--mask', maskPath!]);
        if (lockMask != null) {
          args.addAll(['--lock-mask', lockMask]);
        }
        if (outputImage != null) {
          args.addAll(['--output-image', outputImage]);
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
        throw StudioException(code, 'lama exit ${result.exitCode}');
      }
      final jsonMap =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (jsonMap['cloudJobStarted'] == true) {
        throw const StudioException(paidCloudAutoPromoteForbidden, 'cloudLama');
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
      if (jsonMap['mattingTreatedAsBackgroundFill'] == true) {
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
          jsonMap['mobileReadyClaimed'] == true ||
          jsonMap['onnxOrCoremlConversionOpened'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'mobileClaim');
      }
      if (jsonMap['i045Started'] == true) {
        throw const StudioException('UNSUPPORTED_EDIT_TECHNIQUE', 'i045');
      }
      if (jsonMap['bestCkptRenamedToLastCkpt'] == true) {
        throw const StudioException('MODEL_ABI_UNVERIFIED', 'renamedCkpt');
      }
      if (jsonMap['iouMedianInvented'] == true ||
          jsonMap['fillReviewMedianInvented'] == true) {
        throw const StudioException('V011_GATE_UNMET', 'inventedMedian');
      }
      return LamaInpaintResult.fromJson(jsonMap);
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
