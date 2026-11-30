import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'voice_codes.dart';

/// Official pinned hexgrad/kokoro used by the Linux run path.
const officialKokoroVersion = '0.9.4';
const officialKokoroSourceRevision = 'dfb907a02bba8152ca444717ca5d78747ccb4bec';
const officialKokoroRepo = 'https://github.com/hexgrad/kokoro';

/// Official pinned hexgrad/misaki G2P frontend.
const officialMisakiVersion = '0.9.4';
const officialMisakiSourceRevision = 'fba1236595f2d2bf21d414ba6e57d25256afada3';
const officialMisakiRepo = 'https://github.com/hexgrad/misaki';

/// Official default American English pretrained voice tensor.
const officialKokoroDefaultVoice = 'af_heart';
const officialKokoroDefaultVoiceSha256 =
    '0ab5709b8ffab19bfd849cd11d98f75b60af7733253ad0d67b12382a102cb4ff';
const officialKokoroDefaultVoiceSizeBytes = 523425;

/// Official hexgrad/Kokoro-82M config.json used by KModel.
const officialKokoroConfigSha256 =
    '5abb01e2403b072bf03d04fde160443e209d7a0dad49a423be15196b9b43c17f';
const officialKokoroConfigSizeBytes = 2351;

/// Official graph / output facts from the inspected official config
/// and voice tensors. s8s style is 256; config style_dim is the 128-wide
/// half used inside the official module.
const officialKokoroSampleRate = 24000;
const officialKokoroStyleDim = 256;
const officialKokoroConfigStyleDim = 128;
const officialKokoroContextLength = 512;
const officialKokoroMaxPhonemeChars = 510;

/// System Debian espeak-ng used as official Misaki English OOD fallback.
/// GPL-3 is not covered by Kokoro or Misaki Apache-2.0.
const officialEspeakNgPackage = 'espeak-ng 1.52.0+dfsg-5';
const officialEspeakNgLicense = 'GPL-3';
const officialEspeakNgLibraryPath =
    '/usr/lib/x86_64-linux-gnu/libespeak-ng.so.1';
const officialEspeakNgDataPath = '/usr/lib/x86_64-linux-gnu/espeak-ng-data';

/// Default locations for the official Linux runner. The toolchain
/// lives outside production weight storage and is not a second
/// downloader.
const defaultStudioKokoroRunPaths = [
  '/workspace/toolchains/kokoro-runtime/bin/studio-kokoro-run',
];

/// Official error for language / dictionary / token mismatch (s8s).
const phonemeUnsupported = 'PHONEME_UNSUPPORTED';

/// Result of a real Linux Kokoro pass. This is not a V-014 pass
/// claim, not singing, and does not auto-promote a cloud job.
final class KokoroSynthesisResult {
  KokoroSynthesisResult({
    required this.checkpointPath,
    required this.checkpointSha256,
    required this.voice,
    required this.voicePath,
    required this.sampleRate,
    required this.channels,
    required this.sampleCount,
    required this.hasNan,
    required this.hasClip,
    required this.peakAbs,
    required this.networkRequestCount,
    required this.language,
    required this.version,
    required this.sourceRevision,
    required this.misakiVersion,
    required this.misakiSourceRevision,
    required this.espeakNgDataCopiedIntoPack,
    required this.espeakRelicensedAsApache,
    required this.kokoroApacheCoversEspeak,
    required this.sherpaMultiLangTarballUsed,
    required this.v019Used,
    required this.unofficialQuantizationUsed,
    required this.ttsIsSinging,
    required this.originalOverwritten,
    required this.cloudJobStarted,
    required this.outputWav,
    required this.sentences,
  });

  final String checkpointPath,
      checkpointSha256,
      voice,
      voicePath,
      language,
      version,
      sourceRevision,
      misakiVersion,
      misakiSourceRevision;
  final String? outputWav;
  final int sampleRate, channels, sampleCount, networkRequestCount;
  final double peakAbs;
  final bool hasNan,
      hasClip,
      espeakNgDataCopiedIntoPack,
      espeakRelicensedAsApache,
      kokoroApacheCoversEspeak,
      sherpaMultiLangTarballUsed,
      v019Used,
      unofficialQuantizationUsed,
      ttsIsSinging,
      originalOverwritten,
      cloudJobStarted;
  final List<Map<String, Object?>> sentences;

  bool get realInferenceClaimed => true;

  factory KokoroSynthesisResult.fromJson(Map<String, dynamic> json) {
    return KokoroSynthesisResult(
      checkpointPath: json['checkpointPath'] as String? ?? '',
      checkpointSha256: json['checkpointSha256'] as String? ?? '',
      voice: json['voice'] as String? ?? officialKokoroDefaultVoice,
      voicePath: json['voicePath'] as String? ?? '',
      sampleRate:
          (json['sampleRate'] as num?)?.round() ?? officialKokoroSampleRate,
      channels: (json['channels'] as num?)?.round() ?? 1,
      sampleCount: (json['sampleCount'] as num?)?.round() ?? 0,
      hasNan: json['hasNan'] as bool? ?? false,
      hasClip: json['hasClip'] as bool? ?? false,
      peakAbs: (json['peakAbs'] as num?)?.toDouble() ?? 0,
      networkRequestCount: (json['networkRequestCount'] as num?)?.round() ?? 0,
      language: json['language'] as String? ?? 'a',
      version: json['version'] as String? ?? officialKokoroVersion,
      sourceRevision:
          json['sourceRevision'] as String? ?? officialKokoroSourceRevision,
      misakiVersion: json['misakiVersion'] as String? ?? officialMisakiVersion,
      misakiSourceRevision:
          json['misakiSourceRevision'] as String? ??
          officialMisakiSourceRevision,
      espeakNgDataCopiedIntoPack:
          json['espeakNgDataCopiedIntoPack'] as bool? ?? false,
      espeakRelicensedAsApache:
          json['espeakRelicensedAsApache'] as bool? ?? false,
      kokoroApacheCoversEspeak:
          json['kokoroApacheCoversEspeak'] as bool? ?? false,
      sherpaMultiLangTarballUsed:
          json['sherpaMultiLangTarballUsed'] as bool? ?? false,
      v019Used: json['v019Used'] as bool? ?? false,
      unofficialQuantizationUsed:
          json['unofficialQuantizationUsed'] as bool? ?? false,
      ttsIsSinging: json['ttsIsSinging'] as bool? ?? false,
      originalOverwritten: json['originalOverwritten'] as bool? ?? false,
      cloudJobStarted: json['cloudJobStarted'] as bool? ?? false,
      outputWav: json['outputWav'] as String?,
      sentences: [
        for (final item in json['sentences'] as List? ?? const [])
          Map<String, Object?>.from(item as Map),
      ],
    );
  }
}

/// Linux run path that loads the already-installed official
/// kokoro-82m@1.0.0 pack through the shared installer module and
/// invokes the official hexgrad/kokoro 0.9.4 runner with official
/// Misaki G2P. Missing pack or runtime does not block manual
/// editing and is not auto-promoted to a paid cloud job.
final class KokoroLinuxRuntime {
  KokoroLinuxRuntime({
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

  String? resolveRunnerPath() {
    if (runnerPath != null) {
      return File(runnerPath!).existsSync() ? runnerPath : null;
    }
    final fromEnv = Platform.environment['STUDIO_KOKORO_RUN'];
    final candidates = <String>[
      if (fromEnv != null && fromEnv.isNotEmpty) fromEnv,
      ...defaultStudioKokoroRunPaths,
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
        '${dir.path}/tools/spikes/kokoro/studio-kokoro-run',
      );
      if (candidate.existsSync()) return candidate.path;
      final parent = dir.parent;
      if (parent.path == dir.path) break;
      dir = parent;
    }
    return 'tools/spikes/kokoro/studio-kokoro-run';
  }

  /// Resolves and sha256-verifies the installed official pack.
  /// Re-downloads through the shared module only when
  /// [allowRedownload] is set and the pin is missing or the digest
  /// fails.
  Future<String> resolveOfficialModelPath() async {
    var path = modelInstall.installedPath(packKokoro82m);
    var digest = path == null ? null : await _sha256File(path);
    final expected = officialKokoro82mPin.digestSha256;
    final needFetch =
        path == null || digest != expected || !_payloadSizeOk(path);
    if (needFetch) {
      if (!allowRedownload) {
        if (path == null) {
          throw const StudioException(modelNotInstalled, packKokoro82m);
        }
        throw const StudioException(modelPackBadSignature, 'digest');
      }
      await installOfficialPack(
        pin: officialKokoro82mPin,
        packRoot: _packRootOrDefault(),
      );
      path = modelInstall.installedPath(packKokoro82m);
      digest = path == null ? null : await _sha256File(path);
      if (path == null) {
        throw const StudioException(modelNotInstalled, packKokoro82m);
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
    return size == officialKokoro82mPin.sizeBytes;
  }

  Future<String> _sha256File(String path) async {
    final bytes = await File(path).readAsBytes();
    return sha256Hex(bytes);
  }

  Future<KokoroSynthesisResult> synthesize({
    String? text,
    String? phonemes,
    List<String>? texts,
    String language = 'a',
    String voice = officialKokoroDefaultVoice,
    double speed = 1,
    bool loadOnly = false,
    String? outputWav,
    Directory? outputDir,
  }) async {
    if (speed <= 0) {
      throw const StudioException(sentenceInvalid, 'speed');
    }
    final runner = resolveRunnerPath();
    if (runner == null) {
      throw const StudioException('MODEL_ABI_UNVERIFIED', 'kokoro');
    }
    final modelPath = await resolveOfficialModelPath();
    final digest = await _sha256File(modelPath);
    final tmp = Directory.systemTemp.createTempSync('studio-kokoro-out-');
    final outPath = '${tmp.path}/result.json';
    try {
      final args = <String>[
        '--checkpoint',
        modelPath,
        '--expect-sha256',
        digest,
        '--output-json',
        outPath,
        '--voice',
        voice,
        '--language',
        language,
        '--speed',
        '$speed',
      ];
      if (loadOnly) {
        args.add('--load-only');
      } else if (phonemes != null) {
        args.addAll(['--phonemes', phonemes]);
      } else if (texts != null) {
        final textsFile = File('${tmp.path}/texts.json');
        textsFile.writeAsStringSync(jsonEncode(texts));
        args.addAll(['--texts-json', textsFile.path]);
      } else if (text != null) {
        args.addAll(['--text', text]);
      } else {
        throw const StudioException(sentenceInvalid, 'text');
      }
      if (outputWav != null) {
        args.addAll(['--output-wav', outputWav]);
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
        throw StudioException(code, 'kokoro exit ${result.exitCode}');
      }
      final jsonMap =
          jsonDecode(File(outPath).readAsStringSync()) as Map<String, dynamic>;
      if (jsonMap['cloudJobStarted'] == true) {
        throw const StudioException(
          paidCloudAutoPromoteForbidden,
          'cloudKokoro',
        );
      }
      if (jsonMap['originalOverwritten'] == true) {
        throw const StudioException(
          'UNSUPPORTED_EDIT_TECHNIQUE',
          'overwriteOriginal',
        );
      }
      if (jsonMap['ttsIsSinging'] == true) {
        throw const StudioException(ttsIsNotSinging, 'kokoro');
      }
      return KokoroSynthesisResult.fromJson(jsonMap);
    } finally {
      if (outputDir == null) {
        tmp.deleteSync(recursive: true);
      }
    }
  }

  /// V-014 must not auto-accept. This does not invent a pass.
  void autoAccept({required bool v014Met}) {
    if (!v014Met) {
      throw const StudioException('V014_GATE_UNMET', 'autoAccept');
    }
  }
}
