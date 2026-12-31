/// Desktop-only executor for the five local AI background task kinds.
/// This library imports dart:io and must never be imported by apps/studio_web.
library;

import 'dart:async';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_audio_tools/studio_audio_tools.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/local_ai_background_tasks.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'linux_ai_action_runner.dart';

/// Returns every stem path keyed by stem role.
typedef LocalAiStemSeparator = Future<Map<String, String>> Function(String wavPath);

/// Returns duration in microseconds, or null when probing fails.
typedef LocalAiDurationProbe = Future<int?> Function(String path, String mediaType);

const Map<LocalAiBackgroundKind, String> _capabilityIds = {
  LocalAiBackgroundKind.stemSplit: 'audioStemSplit',
  LocalAiBackgroundKind.inpaint: 'imageInpaint',
  LocalAiBackgroundKind.superResolution: 'superResolution',
  LocalAiBackgroundKind.tts: 'tts',
  LocalAiBackgroundKind.musicGeneration: 'localMusicGeneration',
};

final class LinuxLocalAiBackgroundExecutor implements LocalAiBackgroundExecutor {
  LinuxLocalAiBackgroundExecutor({
    LinuxEditorAiActionRunner? runner,
    this._demucs,
    this._separateStems,
    LocalAiDurationProbe? probeDurationUs,
  }) : _runner = runner ?? LinuxEditorAiActionRunner(),
       _probeDurationUs = probeDurationUs ?? _ffprobeDurationUs;

  final LinuxEditorAiActionRunner _runner;
  final HtdemucsLinuxRuntime? _demucs;
  final LocalAiStemSeparator? _separateStems;
  final LocalAiDurationProbe _probeDurationUs;

  @override
  bool get isAvailable => Platform.isLinux;

  @override
  String get capabilityNote => 'local-linux';

  @override
  Future<LocalAiBackgroundResult> run(LocalAiBackgroundRequest request) async {
    if (!isAvailable) {
      return const LocalAiBackgroundResult.failure(errorCode: 'LOCAL_RUNTIME_UNAVAILABLE');
    }
    var canceled = false;
    unawaited(request.cancelled.then((_) => canceled = true));
    try {
      final produced = request.kind == LocalAiBackgroundKind.stemSplit
          ? await _runStems(request)
          : await _runCapability(request);
      if (canceled) {
        return const LocalAiBackgroundResult.failure(errorCode: 'LOCAL_AI_CANCELED');
      }
      if (produced.failure != null) return produced.failure!;
      final artifacts = <LocalAiArtifact>[];
      for (final item in produced.items) {
        final artifact = await _describe(item.role, item.path, item.mediaType);
        if (artifact == null) {
          return const LocalAiBackgroundResult.failure(errorCode: 'ARTIFACT_PROBE_FAILED');
        }
        artifacts.add(artifact);
      }
      if (canceled) {
        return const LocalAiBackgroundResult.failure(errorCode: 'LOCAL_AI_CANCELED');
      }
      if (artifacts.isEmpty) {
        return LocalAiBackgroundResult.failure(
          errorCode: request.kind == LocalAiBackgroundKind.stemSplit
              ? 'STEM_OUTPUT_EMPTY'
              : 'ARTIFACT_PROBE_FAILED',
        );
      }
      return LocalAiBackgroundResult.ok(List.unmodifiable(artifacts));
    } on StudioException catch (error) {
      if (canceled) {
        return const LocalAiBackgroundResult.failure(errorCode: 'LOCAL_AI_CANCELED');
      }
      return LocalAiBackgroundResult.failure(errorCode: error.code, message: error.path);
    } catch (error) {
      if (canceled) {
        return const LocalAiBackgroundResult.failure(errorCode: 'LOCAL_AI_CANCELED');
      }
      return LocalAiBackgroundResult.failure(errorCode: 'LOCAL_AI_FAILED', message: '$error');
    }
  }

  Future<_Produced> _runStems(LocalAiBackgroundRequest request) async {
    final input = request.inputPath;
    if (input == null || input.isEmpty) {
      return _Produced.fail('LOCAL_AI_INPUT_REQUIRED');
    }
    final separator = _separateStems ?? _separateWithDemucs;
    final stems = await separator(input);
    final items = <_Item>[];
    for (final entry in stems.entries) {
      if (entry.value.isEmpty) continue;
      items.add(_Item(entry.key, entry.value, 'audio'));
    }
    if (items.isEmpty) return _Produced.fail('STEM_OUTPUT_EMPTY');
    return _Produced(items);
  }

  Future<Map<String, String>> _separateWithDemucs(String wavPath) async {
    final runtime = _demucs ?? HtdemucsLinuxRuntime();
    final result = await runtime.separateWav(wavPath);
    return Map<String, String>.from(result.stemPaths);
  }

  Future<_Produced> _runCapability(LocalAiBackgroundRequest request) async {
    final capabilityId = _capabilityIds[request.kind]!;
    final outcome = await _runner.run(
      EditorAiActionRequest(
        capabilityId: capabilityId,
        inputPath: request.inputPath,
        params: Map<String, String>.from(request.params),
      ),
      cancelled: request.cancelled,
    );
    if (outcome.status == EditorAiActionStatus.canceled) {
      return _Produced.fail('LOCAL_AI_CANCELED');
    }
    if (outcome.status != EditorAiActionStatus.succeeded) {
      return _Produced.fail(outcome.refusalCode ?? 'LOCAL_AI_FAILED', outcome.summary);
    }
    final path = outcome.artifactPath;
    if (path == null || path.isEmpty) {
      return _Produced.fail('ARTIFACT_PROBE_FAILED');
    }
    final mediaType = request.kind.isVisual ? 'image' : 'audio';
    final role = switch (request.kind) {
      LocalAiBackgroundKind.inpaint || LocalAiBackgroundKind.superResolution => 'image',
      LocalAiBackgroundKind.tts => 'speech',
      LocalAiBackgroundKind.musicGeneration => 'music',
      LocalAiBackgroundKind.stemSplit => 'stem',
    };
    return _Produced([_Item(role, path, mediaType)]);
  }

  Future<LocalAiArtifact?> _describe(String role, String path, String mediaType) async {
    final file = File(path);
    if (!await file.exists()) return null;
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) return null;
    final duration = await _probeDurationUs(path, mediaType);
    if (duration == null || duration < 0) return null;
    if (mediaType == 'audio' && duration == 0) return null;
    return LocalAiArtifact(
      role: role,
      path: path,
      sha256Hex: sha256Hex(bytes),
      durationUs: duration,
      mediaType: mediaType,
    );
  }
}

Future<int?> _ffprobeDurationUs(String path, String mediaType) async {
  try {
    final result = await Process.run('ffprobe', [
      '-v',
      'error',
      '-show_entries',
      'format=duration',
      '-of',
      'default=noprint_wrappers=1:nokey=1',
      path,
    ]);
    if (result.exitCode != 0) return null;
    final raw = '${result.stdout}'.trim();
    final seconds = double.tryParse(raw);
    if (seconds == null || seconds.isNaN || seconds < 0) {
      // Still images have no container duration. Report zero rather than inventing one.
      if (mediaType == 'image') return 0;
      return null;
    }
    return (seconds * 1000000).round();
  } catch (_) {
    return null;
  }
}

final class _Item {
  const _Item(this.role, this.path, this.mediaType);
  final String role;
  final String path;
  final String mediaType;
}

final class _Produced {
  const _Produced(this.items) : failure = null;
  _Produced.fail(String code, [String? message])
    : items = const [],
      failure = LocalAiBackgroundResult.failure(errorCode: code, message: message);
  final List<_Item> items;
  final LocalAiBackgroundResult? failure;
}
