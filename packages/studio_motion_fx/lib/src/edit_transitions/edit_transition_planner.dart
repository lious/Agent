/// Deterministic FFmpeg xfade / acrossfade graph compiler.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'edit_transition_enums.dart';
import 'edit_transition_exceptions.dart';
import 'edit_transition_json.dart';
import 'edit_transition_plan.dart';
import 'edit_transition_preset.dart';
import 'edit_transition_request.dart';

/// Compiles an [EditTransitionRequest] into deterministic preview and
/// export FFmpeg `-filter_complex` graphs.
///
/// Each clip is trimmed to its in/out window, scaled to the output
/// frame, resampled to the output frame rate and converted to `rgb24`
/// so `xfade` blends in RGB. The export graph then ends in `yuv420p`;
/// the preview graph stays in `rgb24` and may keep a single `select`
/// frame. When audio is requested, a matching `acrossfade` chain (or
/// `concat` when acrossfade is disabled) is appended. Repeated calls
/// with equal input are byte-identical. Web-safe: no `dart:io`.
final class EditTransitionPlanner {
  /// Creates a stateless planner.
  const EditTransitionPlanner();

  /// Delivery pixel format written at the end of the export graph.
  static const exportPixelFormat = 'yuv420p';

  /// Preview / pre-xfade working pixel format.
  static const previewPixelFormat = 'rgb24';

  /// Working audio format applied before `acrossfade` or `concat`.
  static const audioFormat =
      'aformat=sample_fmts=fltp:channel_layouts=stereo:sample_rates=48000';

  /// Compiles [request] into a deterministic [EditTransitionPlan].
  EditTransitionPlan plan(EditTransitionRequest request) {
    final requested = request.requestedDurationSeconds;
    final maxAllowed = _maxAllowedDuration(request.clips);
    if (maxAllowed < editTransitionMinDurationSeconds) {
      throw EditTransitionException(
        EditTransitionErrorCode.insufficientHandle,
        'Clip handles are too short to host a transition of at least '
        '${formatFilterDouble(editTransitionMinDurationSeconds)}s '
        '(max allowed ${formatFilterDouble(maxAllowed)}s)',
      );
    }
    final applied = requested <= maxAllowed ? requested : maxAllowed;
    final warnings = _warnings(request, requested, applied, maxAllowed);
    final seams = _seams(request, applied);
    var outputDuration = 0.0;
    for (final clip in request.clips) {
      outputDuration += clip.durationSeconds;
    }
    outputDuration -= applied * seams.length;
    outputDuration = canonicalDouble(outputDuration, 'outputDurationSeconds');

    final audioGraph = request.includeAudio
        ? _compileAudioGraph(request, applied)
        : '';
    final exportVideo = _compileVideoGraph(
      request: request,
      applied: applied,
      outputFormat: exportPixelFormat,
      previewSelect: false,
    );
    final previewVideo = _compileVideoGraph(
      request: request,
      applied: applied,
      outputFormat: previewPixelFormat,
      previewSelect: request.generatePreviewFrame,
    );
    final exportGraph = _joinGraphs(exportVideo, audioGraph);
    final previewGraph = _joinGraphs(previewVideo, audioGraph);
    final isPreview = request.intent == EditTransitionOutputIntent.preview;
    return EditTransitionPlan(
      request: request,
      filterGraph: isPreview ? previewGraph : exportGraph,
      exportFilterGraph: exportGraph,
      previewFilterGraph: previewGraph,
      audioFilterGraph: audioGraph,
      outputPixelFormat: isPreview ? previewPixelFormat : exportPixelFormat,
      exportPixelFormat: exportPixelFormat,
      previewPixelFormat: previewPixelFormat,
      requestedDurationSeconds: requested,
      appliedDurationSeconds: applied,
      outputDurationSeconds: outputDuration,
      seams: seams,
      warnings: warnings,
    );
  }

  double _maxAllowedDuration(List<EditTransitionClip> clips) {
    var maxAllowed = editTransitionMaxDurationSeconds;
    for (var i = 0; i < clips.length; i++) {
      final duration = clips[i].durationSeconds;
      final share = (i == 0 || i == clips.length - 1)
          ? duration
          : duration / 2.0;
      if (share < maxAllowed) {
        maxAllowed = share;
      }
    }
    return canonicalDouble(maxAllowed, 'maxAllowedDuration');
  }

  List<EditTransitionSeam> _seams(
    EditTransitionRequest request,
    double applied,
  ) {
    final clips = request.clips;
    final seams = <EditTransitionSeam>[];
    var accumulated = 0.0;
    for (var i = 0; i < clips.length - 1; i++) {
      accumulated += clips[i].durationSeconds;
      final offset = canonicalDouble(
        accumulated - applied * (i + 1),
        'offsetSeconds',
      );
      final start = offset;
      final end = canonicalDouble(offset + applied, 'endSeconds');
      final mid = canonicalDouble(offset + applied / 2.0, 'midpointSeconds');
      seams.add(
        EditTransitionSeam(
          index: i,
          outgoingClipId: clips[i].id,
          incomingClipId: clips[i + 1].id,
          transition: request.preset.transition,
          durationSeconds: applied,
          offsetSeconds: offset,
          startSeconds: start,
          endSeconds: end,
          midpointSeconds: mid,
          acrossfadeEnabled: request.effectiveAcrossfadeEnabled,
        ),
      );
    }
    return seams;
  }

  List<EditTransitionWarning> _warnings(
    EditTransitionRequest request,
    double requested,
    double applied,
    double maxAllowed,
  ) {
    final warnings = <EditTransitionWarning>[];
    if (applied < requested) {
      warnings.add(
        EditTransitionWarning(
          code: EditTransitionWarningCode.transitionShortened,
          message:
              'Transition shortened from ${formatFilterDouble(requested)}s '
              'to ${formatFilterDouble(applied)}s to fit clip handles '
              '(max allowed ${formatFilterDouble(maxAllowed)}s).',
        ),
      );
    }
    final clips = request.clips;
    for (var i = 0; i < clips.length; i++) {
      final duration = clips[i].durationSeconds;
      final share = (i == 0 || i == clips.length - 1)
          ? duration
          : duration / 2.0;
      if (applied >= share) {
        warnings.add(
          EditTransitionWarning(
            code: EditTransitionWarningCode.transitionConsumesEntireClip,
            message:
                'Applied duration ${formatFilterDouble(applied)}s consumes '
                'the full transition handle of clip `${clips[i].id}`.',
          ),
        );
      }
    }
    return unmodifiableList(warnings);
  }

  String _compileVideoGraph({
    required EditTransitionRequest request,
    required double applied,
    required String outputFormat,
    required bool previewSelect,
  }) {
    final clips = request.clips;
    final chunks = <String>[];
    for (var i = 0; i < clips.length; i++) {
      chunks.add(_prepareVideo(request, i, clips[i]));
    }
    var current = 'v0';
    var accumulated = 0.0;
    for (var i = 0; i < clips.length - 1; i++) {
      accumulated += clips[i].durationSeconds;
      final offset = canonicalDouble(
        accumulated - applied * (i + 1),
        'offsetSeconds',
      );
      final isLast = i == clips.length - 2;
      final outLabel = isLast ? 'vout' : 'vx${i + 1}';
      final suffix = StringBuffer();
      suffix.write(',format=$outputFormat');
      if (isLast && previewSelect) {
        suffix.write(",select='eq(n,${request.previewFrameIndex})'");
      }
      chunks.add(
        '[$current][v${i + 1}]xfade=transition='
        '${request.preset.transition.id}:duration='
        '${formatFilterDouble(applied)}:offset='
        '${formatFilterDouble(offset)}$suffix[$outLabel]',
      );
      current = outLabel;
    }
    return chunks.join(';');
  }

  String _prepareVideo(
    EditTransitionRequest request,
    int index,
    EditTransitionClip clip,
  ) {
    return '[$index:v]trim=start=${formatFilterDouble(clip.inPoint)}:'
        'end=${formatFilterDouble(clip.outPoint)},setpts=PTS-STARTPTS,'
        'scale=${request.width}:${request.height}:flags=bicubic,'
        'fps=${formatFilterDouble(request.frameRate)},'
        'format=$previewPixelFormat[v$index]';
  }

  String _compileAudioGraph(EditTransitionRequest request, double applied) {
    final clips = request.clips;
    final chunks = <String>[];
    for (var i = 0; i < clips.length; i++) {
      chunks.add(_prepareAudio(i, clips[i]));
    }
    if (!request.effectiveAcrossfadeEnabled) {
      final labels = [for (var i = 0; i < clips.length; i++) '[a$i]'].join();
      chunks.add('$labels concat=n=${clips.length}:v=0:a=1[aout]');
      return chunks.join(';');
    }
    var current = 'a0';
    for (var i = 0; i < clips.length - 1; i++) {
      final isLast = i == clips.length - 2;
      final outLabel = isLast ? 'aout' : 'ax${i + 1}';
      chunks.add(
        '[$current][a${i + 1}]acrossfade=duration='
        '${formatFilterDouble(applied)}:overlap=1:curve1='
        '${request.preset.curve1.id}:curve2='
        '${request.preset.curve2.id}[$outLabel]',
      );
      current = outLabel;
    }
    return chunks.join(';');
  }

  String _prepareAudio(int index, EditTransitionClip clip) {
    return '[$index:a]atrim=start=${formatFilterDouble(clip.inPoint)}:'
        'end=${formatFilterDouble(clip.outPoint)},asetpts=PTS-STARTPTS,'
        '$audioFormat[a$index]';
  }

  String _joinGraphs(String video, String audio) {
    if (audio.isEmpty) {
      return video;
    }
    return '$video;$audio';
  }
}
