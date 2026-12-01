/// Desktop-only Linux bindings for editor AI workbench actions.
/// This library imports dart:io and studio_audio_tools and must never
/// be imported by apps/studio_web.
library;

import 'dart:async';
import 'dart:io';

import 'package:studio_audio_tools/studio_audio_tools.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_model_install/studio_model_install.dart';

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

/// Binds verified Linux CPU runtimes for Whisper ASR and Demucs stem
/// split. Other capabilities fail closed with
/// [localRuntimeUnavailable] and do not start a paid cloud job.
final class LinuxEditorAiActionRunner implements EditorAiActionRunner {
  LinuxEditorAiActionRunner({
    WhisperCppLinuxRuntime? whisper,
    HtdemucsLinuxRuntime? demucs,
  }) : whisper = whisper ?? WhisperCppLinuxRuntime(),
       demucs = demucs ?? HtdemucsLinuxRuntime();

  final WhisperCppLinuxRuntime whisper;
  final HtdemucsLinuxRuntime demucs;

  @override
  Future<EditorAiActionOutcome> run(
    EditorAiActionRequest request, {
    required Future<void> cancelled,
  }) async {
    switch (request.capabilityId) {
      case 'asrSubtitles':
        return _runJob(request, cancelled, _transcribe);
      case 'audioStemSplit':
        return _runJob(request, cancelled, _separate);
      default:
        return EditorAiActionOutcome(
          capabilityId: request.capabilityId,
          status: EditorAiActionStatus.failed,
          refusalCode: localRuntimeUnavailable,
          summary:
              'No desktop Linux runner is bound for '
              '${request.capabilityId}. Manual editing stays available. '
              'No cloud job was started.',
          runnerInvoked: true,
        );
    }
  }

  Future<EditorAiActionOutcome> _runJob(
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
              EditorAiActionOutcome(
                capabilityId: request.capabilityId,
                status: EditorAiActionStatus.failed,
                refusalCode: error is StudioException
                    ? error.code
                    : 'AI_ACTION_FAILED',
                summary:
                    'Local runner failed. Manual editing stays available. '
                    'No paid cloud job was started.',
                networkRequestCount: 0,
                runnerInvoked: true,
              ),
            );
          }
        }
      }),
    );
    return done.future;
  }

  Future<EditorAiActionOutcome> _transcribe(EditorAiActionRequest request) async {
    final path = request.inputPath?.trim() ?? '';
    if (path.isEmpty) {
      return EditorAiActionOutcome(
        capabilityId: request.capabilityId,
        status: EditorAiActionStatus.failed,
        refusalCode: aiActionInputRequired,
        summary:
            'A local WAV path is required for ASR subtitles. '
            'Manual editing stays available.',
        runnerInvoked: true,
      );
    }
    final result = await whisper.transcribeWav(path);
    final transcript = [
      for (final window in result.windows) window.text,
    ].join(' ').trim();
    return EditorAiActionOutcome(
      capabilityId: request.capabilityId,
      status: EditorAiActionStatus.succeeded,
      summary: transcript.isEmpty
          ? 'Whisper transcription finished with an empty transcript.'
          : 'Whisper transcription: $transcript',
      artifactPath: result.modelPath,
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );
  }

  Future<EditorAiActionOutcome> _separate(EditorAiActionRequest request) async {
    final path = request.inputPath?.trim() ?? '';
    if (path.isEmpty) {
      return EditorAiActionOutcome(
        capabilityId: request.capabilityId,
        status: EditorAiActionStatus.failed,
        refusalCode: aiActionInputRequired,
        summary:
            'A local WAV path is required for stem split. '
            'Manual editing stays available.',
        runnerInvoked: true,
      );
    }
    final result = await demucs.separateWav(path);
    final stems = result.stemPaths.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join(', ');
    return EditorAiActionOutcome(
      capabilityId: request.capabilityId,
      status: EditorAiActionStatus.succeeded,
      summary: stems.isEmpty
          ? 'Demucs stem split finished.'
          : 'Demucs stems: $stems',
      artifactPath: result.stemPaths.values.isEmpty
          ? result.checkpointPath
          : result.stemPaths.values.first,
      networkRequestCount: 0,
      licenseStatus: 'unknown',
      licenseDisposition: 'allow_with_warning',
      runnerInvoked: true,
    );
  }
}
