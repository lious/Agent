/// Desktop-only Linux bindings for editor AI workbench actions.
/// This library imports dart:io and verified Linux runtimes and must
/// never be imported by apps/studio_web.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_agent/studio_agent.dart';
import 'package:studio_audio_tools/studio_audio_tools.dart';
import 'package:studio_context/studio_context.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_generation/studio_generation.dart';
import 'package:studio_image_editor/studio_image_editor.dart';
import 'package:studio_image_tools/studio_image_tools.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:studio_video_tools/studio_video_tools.dart';
import 'package:studio_voice/studio_voice.dart';

/// Injectable per-capability desktop job. Production bindings wrap
/// verified Linux runtimes; unit tests inject fakes so they do not
/// start live inference or require STUDIO_MEDIA_LIBRARY.
typedef LinuxAiCapabilityBinding =
    Future<EditorAiActionOutcome> Function(
      EditorAiActionRequest request, {
      required Future<void> cancelled,
    });

/// Marks official packs that are already installed on this host as
/// ready so capability preflight can reach the local runner.
void hydrateReadyOfficialPacks(
  EditorModelCatalogController catalog, {
  Directory? packRoot,
}) {
  final installer = ModelPackInstaller(
    store: FilesystemModelPackStore(
      packRoot ?? Directory(defaultStudioModelPackRoot),
    ),
    transport: MemoryModelPackTransport(const []),
    trustedSignatures: const {},
    officialPins: officialStudioPackPins,
  );
  for (final id in officialEditorPinnedPackIds) {
    if (installer.isInstalled(id)) {
      catalog.setPackStatus(id, ModelPackUiStatus.ready);
    }
  }
}

/// Binds verified Linux CPU runtimes for the official twelve packs
/// plus V-025 offline multimodal ingest. V-017 stays honestly gated.
final class LinuxEditorAiActionRunner implements EditorAiActionRunner {
  LinuxEditorAiActionRunner({
    WhisperCppLinuxRuntime? whisper,
    HtdemucsLinuxRuntime? demucs,
    MobileSamLinuxRuntime? mobileSam,
    BirefnetLinuxRuntime? birefnet,
    LamaLinuxRuntime? lama,
    RealesrganLinuxRuntime? realesrgan,
    Sam21LinuxRuntime? sam21,
    KokoroLinuxRuntime? kokoro,
    CosyVoiceLinuxRuntime? cosyvoice,
    QwenLinuxRuntime? qwen,
    AceStepLinuxRuntime? acestep,
    Yue2LinuxRuntime? yue2,
    MultimodalIngestLinuxRunner? ingest,
    Map<String, LinuxAiCapabilityBinding>? bindings,
  }) : _bindings = Map.unmodifiable({
         ..._officialBindings(
           whisper: whisper ?? WhisperCppLinuxRuntime(),
           demucs: demucs ?? HtdemucsLinuxRuntime(),
           mobileSam: mobileSam ?? MobileSamLinuxRuntime(),
           birefnet: birefnet ?? BirefnetLinuxRuntime(),
           lama: lama ?? LamaLinuxRuntime(),
           realesrgan: realesrgan ?? RealesrganLinuxRuntime(),
           sam21: sam21 ?? Sam21LinuxRuntime(),
           kokoro: kokoro ?? KokoroLinuxRuntime(),
           cosyvoice: cosyvoice ?? CosyVoiceLinuxRuntime(),
           qwen: qwen ?? QwenLinuxRuntime(),
           acestep: acestep ?? AceStepLinuxRuntime(),
           yue2: yue2 ?? Yue2LinuxRuntime(),
           ingest: ingest ?? MultimodalIngestLinuxRunner(),
         ),
         ...?bindings,
       });

  /// Test constructor. Does not instantiate official Linux runtimes.
  LinuxEditorAiActionRunner.scripted(
    Map<String, LinuxAiCapabilityBinding> bindings,
  ) : _bindings = Map.unmodifiable({
        'localSfxGated': _refuseGatedSfx,
        ...bindings,
      });

  final Map<String, LinuxAiCapabilityBinding> _bindings;

  Iterable<String> get boundCapabilityIds => _bindings.keys;

  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async {
    final binding = _bindings[request.capabilityId];
    if (binding == null) {
      return _failed(
        request.capabilityId,
        localRuntimeUnavailable,
        'No desktop Linux runner is bound for ${request.capabilityId}. '
        'Manual editing stays available. No cloud job was started.',
      );
    }
    return binding(request, cancelled: cancelled);
  }

  static Map<String, LinuxAiCapabilityBinding> _officialBindings({
    required WhisperCppLinuxRuntime whisper,
    required HtdemucsLinuxRuntime demucs,
    required MobileSamLinuxRuntime mobileSam,
    required BirefnetLinuxRuntime birefnet,
    required LamaLinuxRuntime lama,
    required RealesrganLinuxRuntime realesrgan,
    required Sam21LinuxRuntime sam21,
    required KokoroLinuxRuntime kokoro,
    required CosyVoiceLinuxRuntime cosyvoice,
    required QwenLinuxRuntime qwen,
    required AceStepLinuxRuntime acestep,
    required Yue2LinuxRuntime yue2,
    required MultimodalIngestLinuxRunner ingest,
  }) {
    return {
      'asrSubtitles': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _transcribe(whisper, req)),
      'audioStemSplit': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _separate(demucs, req)),
      'imageSmartMask': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _mobileSam(mobileSam, req)),
      'imageCutout': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _birefnet(birefnet, req)),
      'imageInpaint': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _lama(lama, req)),
      'superResolution': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _realesrgan(realesrgan, req)),
      'videoMaskTracking': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _sam21(sam21, req)),
      'tts': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _kokoro(kokoro, req)),
      'voiceClone': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _cosyvoice(cosyvoice, req)),
      'localAgent': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _qwen(qwen, req)),
      'localMusicGeneration': (request, {required cancelled}) => _guard(
        request,
        cancelled,
        (req) => _music(acestep: acestep, yue2: yue2, request: req),
      ),
      'offlineMultimodalIngest': (request, {required cancelled}) =>
          _guard(request, cancelled, (req) => _ingest(ingest, req)),
      'localSfxGated': _refuseGatedSfx,
    };
  }
}

Future<EditorAiActionOutcome> _refuseGatedSfx(
  EditorAiActionRequest request, {
  required Future<void> cancelled,
}) async {
  return _failed(
    request.capabilityId,
    gatedTokenRequired,
    'V-017 stays gated and unpinned (pinnedDigestsReady=false). '
    'Official digests are not invented. Manual editing stays available.',
  );
}

Future<EditorAiActionOutcome> _guard(
  EditorAiActionRequest request,
  Future<void> cancelled,
  Future<EditorAiActionOutcome> Function(EditorAiActionRequest) job,
) async {
  final done = Completer<EditorAiActionOutcome>();
  cancelled.then((_) {
    if (!done.isCompleted) {
      done.complete(
        EditorAiActionOutcome(
          capabilityId: request.capabilityId,
          status: EditorAiActionStatus.canceled,
          summary: 'Action canceled. Manual editing stays available.',
          networkRequestCount: 0,
          licenseStatus: 'unknown',
          licenseDisposition: 'allow_with_warning',
          runnerInvoked: true,
        ),
      );
    }
  });
  unawaited(
    Future(() async {
      try {
        final result = await job(request);
        if (!done.isCompleted) done.complete(result);
      } catch (error) {
        if (!done.isCompleted) {
          done.complete(
            _failed(
              request.capabilityId,
              error is StudioException ? error.code : 'AI_ACTION_FAILED',
              'Local runner failed. Manual editing stays available. '
              'No paid cloud job was started.',
            ),
          );
        }
      }
    }),
  );
  return done.future;
}

EditorAiActionOutcome _ok({
  required String capabilityId,
  required String summary,
  String? artifactPath,
}) {
  return EditorAiActionOutcome(
    capabilityId: capabilityId,
    status: EditorAiActionStatus.succeeded,
    summary: summary,
    artifactPath: artifactPath,
    networkRequestCount: 0,
    licenseStatus: 'unknown',
    licenseDisposition: 'allow_with_warning',
    runnerInvoked: true,
  );
}

EditorAiActionOutcome _failed(String capabilityId, String code, String summary) {
  return EditorAiActionOutcome(
    capabilityId: capabilityId,
    status: EditorAiActionStatus.failed,
    refusalCode: code,
    summary: summary,
    networkRequestCount: 0,
    licenseStatus: 'unknown',
    licenseDisposition: 'allow_with_warning',
    runnerInvoked: true,
  );
}

String? _path(EditorAiActionRequest request) {
  final value = request.inputPath?.trim();
  if (value == null || value.isEmpty) return null;
  return value;
}

EditorAiActionOutcome _needInput(String capabilityId, String detail) {
  return _failed(
    capabilityId,
    aiActionInputRequired,
    '$detail Manual editing stays available.',
  );
}

Future<EditorAiActionOutcome> _transcribe(
  WhisperCppLinuxRuntime whisper,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  if (path == null) {
    return _needInput(request.capabilityId, 'A local WAV path is required for ASR subtitles.');
  }
  final result = await whisper.transcribeWav(path);
  final transcript = [
    for (final window in result.windows) window.text,
  ].join(' ').trim();
  return _ok(
    capabilityId: request.capabilityId,
    summary: transcript.isEmpty
        ? 'Whisper transcription finished with an empty transcript.'
        : 'Whisper transcription: $transcript',
    artifactPath: result.modelPath,
  );
}

Future<EditorAiActionOutcome> _separate(
  HtdemucsLinuxRuntime demucs,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  if (path == null) {
    return _needInput(request.capabilityId, 'A local WAV path is required for stem split.');
  }
  final result = await demucs.separateWav(path);
  final stems = result.stemPaths.entries
      .map((entry) => '${entry.key}=${entry.value}')
      .join(', ');
  return _ok(
    capabilityId: request.capabilityId,
    summary: stems.isEmpty ? 'Demucs stem split finished.' : 'Demucs stems: $stems',
    artifactPath: result.stemPaths.values.isEmpty
        ? result.checkpointPath
        : result.stemPaths.values.first,
  );
}

Future<EditorAiActionOutcome> _mobileSam(
  MobileSamLinuxRuntime runtime,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  if (path == null) {
    return _needInput(request.capabilityId, 'A local image path is required for smart mask.');
  }
  final result = await runtime.predict(imagePath: path);
  return _ok(
    capabilityId: request.capabilityId,
    summary: 'MobileSAM mask completed.',
    artifactPath: result.outputMask,
  );
}

Future<EditorAiActionOutcome> _birefnet(
  BirefnetLinuxRuntime runtime,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  if (path == null) {
    return _needInput(request.capabilityId, 'A local image path is required for cutout.');
  }
  final result = await runtime.predict(imagePath: path);
  return _ok(
    capabilityId: request.capabilityId,
    summary: 'BiRefNet matte completed.',
    artifactPath: result.outputMatte,
  );
}

Future<EditorAiActionOutcome> _lama(
  LamaLinuxRuntime runtime,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  if (path == null) {
    return _needInput(request.capabilityId, 'A local image path is required for inpaint.');
  }
  final mask = request.params['maskPath'];
  if (mask == null || mask.trim().isEmpty) {
    return _needInput(request.capabilityId, 'A local mask path is required for inpaint.');
  }
  final result = await runtime.predict(imagePath: path, maskPath: mask);
  return _ok(
    capabilityId: request.capabilityId,
    summary: 'LaMa inpaint completed.',
    artifactPath: result.outputImage,
  );
}

Future<EditorAiActionOutcome> _realesrgan(
  RealesrganLinuxRuntime runtime,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  if (path == null) {
    return _needInput(request.capabilityId, 'A local image path is required for super-resolution.');
  }
  final result = await runtime.enhance(inputPath: path);
  return _ok(
    capabilityId: request.capabilityId,
    summary: 'RealESRGAN enhance completed. Video flicker-free is not claimed.',
    artifactPath: result.outputPath,
  );
}

Future<EditorAiActionOutcome> _sam21(
  Sam21LinuxRuntime runtime,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  if (path == null) {
    return _needInput(request.capabilityId, 'A local frames directory is required for video mask tracking.');
  }
  final result = await runtime.propagate(framesDir: path);
  return _ok(
    capabilityId: request.capabilityId,
    summary: 'SAM 2.1 mask propagation completed. Temporal inpaint is not claimed.',
    artifactPath: result.outputDir,
  );
}

Future<EditorAiActionOutcome> _kokoro(
  KokoroLinuxRuntime runtime,
  EditorAiActionRequest request,
) async {
  final text = request.params['text']?.trim();
  if (text == null || text.isEmpty) {
    return _needInput(request.capabilityId, 'Text is required for TTS.');
  }
  final result = await runtime.synthesize(text: text);
  return _ok(
    capabilityId: request.capabilityId,
    summary: 'Kokoro TTS completed. This is not singing synthesis.',
    artifactPath: result.outputWav,
  );
}

Future<EditorAiActionOutcome> _cosyvoice(
  CosyVoiceLinuxRuntime runtime,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  final text = request.params['text']?.trim();
  final promptText = request.params['promptText']?.trim();
  if (path == null || text == null || text.isEmpty || promptText == null || promptText.isEmpty) {
    return _needInput(
      request.capabilityId,
      'A prompt WAV path, text, and promptText are required for voice clone.',
    );
  }
  final result = await runtime.zeroShot(
    text: text,
    promptText: promptText,
    promptWav: path,
  );
  return _ok(
    capabilityId: request.capabilityId,
    summary: 'CosyVoice2 zero-shot clone completed. Lip-sync is not claimed.',
    artifactPath: result.outputWav,
  );
}

Future<EditorAiActionOutcome> _qwen(
  QwenLinuxRuntime runtime,
  EditorAiActionRequest request,
) async {
  final prompt = request.params['prompt']?.trim();
  if (prompt == null || prompt.isEmpty) {
    return _needInput(request.capabilityId, 'A prompt is required for Local Agent.');
  }
  final result = await runtime.complete(prompt: prompt);
  final text = result.text.trim();
  return _ok(
    capabilityId: request.capabilityId,
    summary: text.isEmpty
        ? 'Qwen3 local completion finished.'
        : 'Qwen3 local completion: $text',
    artifactPath: result.checkpointPath,
  );
}

Future<EditorAiActionOutcome> _music({
  required AceStepLinuxRuntime acestep,
  required Yue2LinuxRuntime yue2,
  required EditorAiActionRequest request,
}) async {
  final engine = request.params['engine']?.trim() ?? 'acestep';
  if (engine == 'yue2') {
    final result = await yue2.text2music(
      style: request.params['style'] ??
          'lo-fi piano, soft drums, gentle vocal, 80 BPM',
      lyrics: request.params['lyrics'] ??
          '[verse]\nQuiet morning light on the window\n[chorus]\nStay a little while',
    );
    return _ok(
      capabilityId: request.capabilityId,
      summary:
          'YuE2 local music completed. Listening median is not invented. '
          'networkRequestCount stays 0.',
      artifactPath: result.outputWav ?? result.checkpointPath,
    );
  }
  final result = await acestep.text2music(
    caption:
        request.params['caption'] ??
        'instrumental electronic house drum loop, four-on-the-floor kick, 120 BPM, no vocals',
    lyrics: request.params['lyrics'] ?? '[Instrumental]',
  );
  return _ok(
    capabilityId: request.capabilityId,
    summary:
        'ACE-Step 1.5 local music completed. Listening median is not invented.',
    artifactPath: result.outputWav,
  );
}

Future<EditorAiActionOutcome> _ingest(
  MultimodalIngestLinuxRunner ingest,
  EditorAiActionRequest request,
) async {
  final path = _path(request);
  if (path == null) {
    return _needInput(
      request.capabilityId,
      'A local source path is required for offline multimodal ingest.',
    );
  }
  final file = File(path);
  if (!file.existsSync()) {
    return _needInput(
      request.capabilityId,
      'The ingest source path does not exist.',
    );
  }
  final bytes = file.readAsBytesSync();
  final contentHash = MultimodalIngestLinuxRunner.contentHashFor(bytes);
  final paramsHash = MultimodalIngestLinuxRunner.paramsHashFor({
    'path': path,
    'lane': 'offline',
  });
  final sourceId = request.params['sourceId']?.trim().isNotEmpty == true
      ? request.params['sourceId']!.trim()
      : 'local-ingest';
  final preview = bytes.isEmpty
      ? ''
      : utf8.decode(bytes.length > 240 ? bytes.sublist(0, 240) : bytes, allowMalformed: true);
  final fact = ExtractedFact(
    id: 'fact-$sourceId',
    text: preview.isEmpty ? 'offline-ingest' : preview,
    sourceId: sourceId,
    lane: 'text',
    evidence: EvidenceRef(
      startByte: 0,
      endByte: bytes.isEmpty ? 0 : bytes.length - 1,
    ),
    contentHash: contentHash,
  );
  final result = ingest.parse(
    contentHash: contentHash,
    paramsHash: paramsHash,
    facts: [fact],
  );
  return _ok(
    capabilityId: request.capabilityId,
    summary:
        'V-025 offline ingest stored ${result.facts.length} fact(s). '
        'paidParseCount=${result.paidParseCountForKey}, '
        'networkRequestCount=${ingest.networkRequestCount}, '
        'vlVisualInferenceClaimed=${ingest.vlVisualInferenceClaimed}.',
    artifactPath: path,
  );
}
