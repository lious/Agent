/// Product-shell center surface for ProgramCompositor / RealtimePlaybackOutlet
/// program frames. Schematic LUT/transition canvases are not this path.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import 'workbench_editing_bay_theme.dart';
import 'package:studio_color_hdr/studio_color_hdr.dart'
    show extractClipColorGradesByClipId;
import 'package:studio_motion_fx/studio_motion_fx.dart'
    show
        extractClipAdjustmentLayersByClipId,
        extractClipMotionMasksByClipId,
        extractClipRetimeByClipId;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart'
    show ProgramFramePixels, scaleProgramFrameProportionally;
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/clip_gain.dart';
import 'package:studio_document/caption_s1_compose.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_document/s5_video_track_stack.dart';
import 'package:studio_document/time.dart';

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'reachable_document_clip_ids.dart';
import 'workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'workbench_locale.dart';
import 'workbench_mediabin_keymaps_monitor_3panels_i18n.dart';
import 'workbench_playback_clock.dart';

/// Center host keyed `program-compositor-frame`.
///
/// Displays the compositor's own post-compose program frame when [compositor]
/// has a native frame source. The bitmap is not shrunk to long edge 128; the
/// widget layout fits it proportionally (contain) into the monitor panel.
/// Without one, shows an honest unavailable note — never
/// a solid-color fake claimed as a program frame.
///
/// Program audio / seek: playhead drag is seek (recompose the delivery frame at
/// the new playhead; if Pulse playback is already open, native `seek` with
/// `sample`). Seek does not start play. Starting play requires transport
/// [DesktopWorkbenchSession.isPlaying] and uses `open` + `startSample`.
/// Explicit pause (`isPlaying` false) stops, unless the pause came from a
/// playhead drag that was playing: then native pause, then seek.

/// Design 3.5: convert product-shell playhead microseconds to a delivery frame
/// index with rational [Rounding.floor] — same rule as
/// [TimelineVideoGraph.sampleFrame] / Foundation multi-track preview.
///
/// Playhead is stored as integer microseconds; convert to rational seconds
/// `playheadUs / 1_000_000` and take `frameIndex(..., Rounding.floor)`.
/// Do not use truncated `us ~/ frameUs`, which advances early near the end of
/// a frame interval (e.g. fps 30, us=66666 → 2 instead of 1).
int deliveryFrameIndexFromPlayheadUs({
  required int playheadUs,
  required int fpsNumerator,
  required int fpsDenominator,
}) {
  if (playheadUs <= 0) return 0;
  final fps = FrameRate(fpsNumerator, fpsDenominator);
  final time = Q(BigInt.from(playheadUs), BigInt.from(1000000));
  final idx = fps.frameIndex(time, Rounding.floor).toInt();
  return idx < 0 ? 0 : idx;
}

/// Design 3.11 item 1: monitor delivery index after sequence duration.
///
/// When [frameCount] is 0, returns null — caller shows an opaque-black program
/// frame at project canvas size (no delivery index, no caption sample).
/// When playhead is at or past [sequenceDurationUs] and [frameCount] > 0,
/// clamps to `frameCount - 1` so the monitor never asks for
/// `S1_DELIVERY_FRAME_OUT_OF_RANGE` as the after-end picture.
/// Captions for that clamped frame sample [captionSampleTimeForMonitorDelivery]
/// at `frameTime(frameCount - 1)`, not the playhead past the sequence.
int? monitorDeliveryFrameIndex({
  required int playheadUs,
  required int fpsNumerator,
  required int fpsDenominator,
  required int sequenceDurationUs,
  required int frameCount,
}) {
  if (frameCount <= 0) return null;
  if (playheadUs >= sequenceDurationUs) return frameCount - 1;
  final idx = deliveryFrameIndexFromPlayheadUs(
    playheadUs: playheadUs,
    fpsNumerator: fpsNumerator,
    fpsDenominator: fpsDenominator,
  );
  if (idx >= frameCount) return frameCount - 1;
  return idx < 0 ? 0 : idx;
}

/// Caption sample time for a monitor delivery frame (design 3.11 item 1 / 3.5).
Q captionSampleTimeForMonitorDelivery({
  required int deliveryFrameIndex,
  required int fpsNumerator,
  required int fpsDenominator,
}) {
  final fps = FrameRate(fpsNumerator, fpsDenominator);
  return fps.frameTime(BigInt.from(deliveryFrameIndex < 0 ? 0 : deliveryFrameIndex));
}

/// Sequence duration (µs) and delivery frameCount from a project JSON sequence.
({int durationUs, int frameCount, int canvasWidth, int canvasHeight})
    sequenceDeliveryBoundsFromProjectJson(
  Map<String, dynamic> projectJson, {
  required int fpsNumerator,
  required int fpsDenominator,
}) {
  final sequences = projectJson['sequences'];
  if (sequences is! List || sequences.isEmpty) {
    return (durationUs: 0, frameCount: 0, canvasWidth: 16, canvasHeight: 9);
  }
  final rootId = projectJson['rootSequenceId'];
  Map? seq;
  for (final item in sequences) {
    if (item is Map && (rootId == null || item['id'] == rootId)) {
      seq = item;
      break;
    }
  }
  seq ??= sequences.first is Map ? sequences.first as Map : null;
  if (seq == null) {
    return (durationUs: 0, frameCount: 0, canvasWidth: 16, canvasHeight: 9);
  }
  final durRaw = seq['duration'];
  var durationUs = 0;
  var frameCount = 0;
  final fps = FrameRate(fpsNumerator, fpsDenominator);
  if (durRaw is Map) {
    final dur = Q.fromJson(Map<String, dynamic>.from(durRaw));
    // tiesToEven µs for job results; frameCount uses same grid as S1 export.
    durationUs = sampleIndex(dur, 1000000, Rounding.tiesToEven).toInt();
    final n = fps.frameIndex(dur, Rounding.tiesToEven).toInt();
    frameCount = n < 0 ? 0 : n;
  }
  final canvas = seq['canvas'];
  var w = 16;
  var h = 9;
  if (canvas is Map) {
    final cw = canvas['width'];
    final ch = canvas['height'];
    if (cw is int && cw > 0) w = cw;
    if (ch is int && ch > 0) h = ch;
  }
  return (
    durationUs: durationUs,
    frameCount: frameCount,
    canvasWidth: w,
    canvasHeight: h,
  );
}




/// Design 3.11 item 7: fingerprint of program-audio inputs that require
/// re-prepare while transport is open. [track.visible] is excluded.
String programAudioPrepareFingerprint({
  required Map<String, double> clipGainsByClipId,
  required Set<String> mutedClipIds,
  required Map<String, bool> trackMutedById,
  required Map<String, bool> trackSoloById,
  required Map<String, double> trackGainsById,
  String mixerConfigFingerprint = '',
  String audioBusGraphFingerprint = '',
  String clipAudioGainCurvesFingerprint = '',
  String clipRetimeFingerprint = '',
}) {
  final clipGainKeys = clipGainsByClipId.keys.toList()..sort();
  final muted = mutedClipIds.toList()..sort();
  final trackMuteKeys = trackMutedById.keys.toList()..sort();
  final trackSoloKeys = trackSoloById.keys.toList()..sort();
  final trackGainKeys = trackGainsById.keys.toList()..sort();
  return [
    for (final k in clipGainKeys) 'cg:$k=${clipGainsByClipId[k]}',
    for (final k in muted) 'cm:$k',
    for (final k in trackMuteKeys) 'tm:$k=${trackMutedById[k]}',
    for (final k in trackSoloKeys) 'ts:$k=${trackSoloById[k]}',
    for (final k in trackGainKeys) 'tg:$k=${trackGainsById[k]}',
    if (mixerConfigFingerprint.isNotEmpty) 'mx:$mixerConfigFingerprint',
    if (audioBusGraphFingerprint.isNotEmpty) 'bg:$audioBusGraphFingerprint',
    if (clipAudioGainCurvesFingerprint.isNotEmpty)
      'ac:$clipAudioGainCurvesFingerprint',
    if (clipRetimeFingerprint.isNotEmpty) 'rt:$clipRetimeFingerprint',
  ].join('|');
}

FrameRate? _sequenceFrameRateFromProjectJson(Map<String, dynamic> projectJson) {
  final sequences = projectJson['sequences'];
  if (sequences is! List || sequences.isEmpty) return null;
  final rootId = projectJson['rootSequenceId'];
  Map? seq;
  for (final item in sequences) {
    if (item is Map && (rootId == null || item['id'] == rootId)) {
      seq = item;
      break;
    }
  }
  seq ??= sequences.first is Map ? sequences.first as Map : null;
  if (seq == null) return null;
  final fr = seq['frameRate'];
  if (fr is! Map) return null;
  final n = fr['n'];
  final d = fr['d'];
  if (n is! int || d is! int || n < 1 || d < 1) return null;
  return FrameRate(n, d);
}


class ProgramCompositorMonitor extends StatefulWidget {
  const ProgramCompositorMonitor({
    super.key,
    required this.session,
    this.compositor,
    this.height = 220,
    this.includeEmbeddedAudioInProgramAudio = false,
    this.limiterChoice = const ProgramLimiterChoice(enabled: false),
  });

  final DesktopWorkbenchSession session;
  final S1ProgramCompositor? compositor;
  final double height;

  /// Same flag export uses — not a second product-shell-only path.
  final bool includeEmbeddedAudioInProgramAudio;
  final ProgramLimiterChoice limiterChoice;

  @override
  State<ProgramCompositorMonitor> createState() =>
      ProgramCompositorMonitorState();
}

/// Formats an isolated scratch subdirectory under [rootDirectory] for a single
/// monitor `prepareProgramAudio` call so leftover `mix.f32` files never trigger
/// `PCM_OUTPUT_MUST_BE_NEW`.
String formatMonitorProgramAudioScratchDirectory(
  String rootDirectory, {
  required int runEpochUs,
  required int sequence,
}) {
  final name = 'monitor-r$runEpochUs-p$sequence';
  var end = rootDirectory.length;
  while (end > 0 &&
      (rootDirectory[end - 1] == '/' ||
          rootDirectory[end - 1] == '\\')) {
    end--;
  }
  final trimmed = rootDirectory.substring(0, end);
  if (trimmed.isEmpty && rootDirectory.isNotEmpty) {
    if (rootDirectory.replaceAll('/', '').isEmpty) return '/$name';
    return '${rootDirectory[0]}$name';
  }
  // Always joining one '/' keeps Windows drive roots absolute (C:/...).
  return '$trimmed/$name';
}

class ProgramCompositorMonitorState extends State<ProgramCompositorMonitor> {
  static final int _monitorProgramAudioRunEpochUs =
      DateTime.now().microsecondsSinceEpoch;
  static int _monitorProgramAudioPrepSeq = 0;

  ProgramFramePixels? _display;
  A52ProgramMonitorStatusKind? _statusKind;
  String? _statusDetail;
  ui.Image? _image;
  final SingleFlightLatestCoalescer _refreshCoalescer =
      SingleFlightLatestCoalescer();
  ProductShellProgramAudioPlan? _programAudioPlan;
  ProductShellProgramAudioEvaluation? _lastAudioEvaluation;
  bool _playedProgramAudio = false;
  /// True after a successful play open for the current isPlaying session.
  bool _programAudioTransportActive = false;
  String? _lastProgramAudioPrepareFingerprint;
  int? _lastProgramAudioSeekSample;
  Timer? _playbackPollTimer;
  int? _lastDeliveredFrameIndex;
  ProgramFramePixels? _fullProgram;
  int _droppedDeliveryFrames = 0;
  final Stopwatch _compositeStopwatch = Stopwatch();
  bool _lastAudioPrepareFailed = false;

  /// Last delivery frame index composed and displayed (for L1/G54 & L2/G55 tests).
  int? get debugLastDeliveredFrameIndex => _lastDeliveredFrameIndex;

  /// Number of superseded refresh requests coalesced while a compose was in flight (L2/G55).
  int get debugCoalescedRefreshCount => _refreshCoalescer.coalescedCount;

  /// Number of single-flight compose runs actually started (L2/G55).
  int get debugStartedRefreshCount => _refreshCoalescer.startedCount;

  /// L3/G56: delivery frames skipped because compositing fell behind the clock.
  int get debugDroppedDeliveryFrameCount => _droppedDeliveryFrames;

  /// L3/G56: full-resolution post-compose program frame before any
  /// proportional display downscale (proxy / adaptive quality).
  ProgramFramePixels? get debugLastFullProgramPixels => _fullProgram;

  /// Last post-compose display buffer (for wiring tests).
  ProgramFramePixels? get debugLastDisplayPixels => _display;

  /// Shared program-audio plan with S1 encode (for wiring tests).
  ProductShellProgramAudioPlan? get debugLastProgramAudioPlan =>
      _programAudioPlan;

  /// Last prepareAudio evaluation played (for wiring tests).
  ProductShellProgramAudioEvaluation? get debugLastProgramAudioEvaluation =>
      _lastAudioEvaluation;

  bool get debugPlayedProgramAudio => _playedProgramAudio;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_onSession);
    _syncPlaybackPollTimer();
    _refresh();
  }

  @override
  void didUpdateWidget(covariant ProgramCompositorMonitor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_onSession);
      widget.session.addListener(_onSession);
    }
    _syncPlaybackPollTimer();
    if (oldWidget.compositor != widget.compositor ||
        oldWidget.session != widget.session) {
      _refresh();
    }
  }

  @override
  void dispose() {
    _playbackPollTimer?.cancel();
    _playbackPollTimer = null;
    widget.session.removeListener(_onSession);
    widget.session.professional.programAudioEvaluator?.stopProgramAudio();
    _programAudioTransportActive = false;
    _playedProgramAudio = false;
    _lastProgramAudioSeekSample = null;
    _image?.dispose();
    super.dispose();
  }

  void _syncPlaybackPollTimer() {
    if (widget.session.isPlaying) {
      _playbackPollTimer ??= Timer.periodic(
        const Duration(milliseconds: 16),
        (_) {
          // L3/G56: the clock keeps advancing while a composite is in
          // flight (audio never waits for video). The single-flight
          // coalescer then settles on the delivery frame the clock points
          // at now, skipping intermediate delivery frames.
          pollPlaybackClock();
        },
      );
    } else {
      _playbackPollTimer?.cancel();
      _playbackPollTimer = null;
      _lastAudioPrepareFailed = false;
    }
  }

  /// Poll the active playback clock once and advance [DesktopWorkbenchSession]
  /// playhead / delivery frame if needed.
  PlaybackClockTick? pollPlaybackClock({PlaybackAudioStatus? audioStatus}) {
    if (!mounted || !widget.session.isPlaying) {
      _playbackPollTimer?.cancel();
      _playbackPollTimer = null;
      return null;
    }
    final plan = _programAudioPlan ?? _planForSession();
    // L3b: during non-1x shuttle the program audio is paused, so the picture
    // clock advances on the monotonic clock at the shuttle rate.
    final allowFallback =
        !plan.previewCanPlayProgramAudio ||
        _lastAudioPrepareFailed ||
        widget.session.shuttleSilencesProgramAudio;
    final bounds = _sequenceBounds();
    final durationUs = bounds.durationUs > 0
        ? bounds.durationUs
        : widget.session.timelineDurationUs;
    return widget.session.tickPlaybackClock(
      audioStatus: audioStatus,
      durationUs: durationUs,
      allowMonotonicFallback: allowFallback,
    );
  }

  void _onSession() {
    if (widget.session.budgetOnlyNotification) {
      // L3/G56: HUD budget update only; picture inputs unchanged.
      return;
    }
    _syncPlaybackPollTimer();
    _applyProgramAudioTransportEdge();
    // Seek includes picture: always recompose at the new playhead.
    _refresh();
  }

  /// L3b: program audio was paused because the shuttle rate is not 1x.
  bool _programAudioPausedByShuttle = false;

  /// True after a scrub that paused because it started while playing.
  /// Keeps the native playback open and paused, so a later explicit stop is
  /// not issued by the `!isPlaying` path, and a later play can reopen.
  bool _programAudioHeldPausedByScrub = false;

  /// Transport edges that must not wait on compose.
  ///
  /// - Scrub that started while playing: pause, then seek. Do not stop.
  /// - Later scrub while that pause is held: seek only.
  /// - Explicit pause (`isPlaying` false, not that scrub): stop.
  /// - Playing and already open: seek if the playhead moved.
  void _applyProgramAudioTransportEdge() {
    final evaluator = widget.session.professional.programAudioEvaluator;
    if (widget.session.pauseProgramAudioBeforeSeek) {
      widget.session.pauseProgramAudioBeforeSeek = false;
      final sample = _clampedPlayheadSample(
        sampleCount: _lastAudioEvaluation?.sampleCount,
      );
      if (evaluator != null &&
          (_programAudioTransportActive || _playedProgramAudio)) {
        // Pause first, then seek. Native seek keeps the paused flag.
        evaluator.pauseProgramAudio();
        evaluator.seekProgramAudio(sample: sample);
        _lastProgramAudioSeekSample = sample;
      }
      _programAudioHeldPausedByScrub = true;
      return;
    }
    if (!widget.session.isPlaying) {
      if (_programAudioHeldPausedByScrub) {
        if (evaluator != null &&
            (_programAudioTransportActive || _playedProgramAudio)) {
          final sample = _clampedPlayheadSample(
            sampleCount: _lastAudioEvaluation?.sampleCount,
          );
          if (_lastProgramAudioSeekSample != sample) {
            evaluator.seekProgramAudio(sample: sample);
            _lastProgramAudioSeekSample = sample;
          }
        }
        return;
      }
      if (_programAudioTransportActive || _playedProgramAudio) {
        evaluator?.stopProgramAudio();
      }
      _programAudioTransportActive = false;
      _playedProgramAudio = false;
      _lastAudioEvaluation = null;
      _lastProgramAudioSeekSample = null;
      return;
    }
    if (_programAudioHeldPausedByScrub) {
      // User started play again after a scrub pause. Reopen at the playhead.
      _programAudioHeldPausedByScrub = false;
      _programAudioTransportActive = false;
    }
    if (widget.session.shuttleSilencesProgramAudio) {
      // L3b: non-1x shuttle (reverse / fast-forward). Pause program audio
      // (native pause, not stop) so 1x audio does not play over the
      // reversed / sped-up picture. The picture clock keeps running.
      if (evaluator != null &&
          _programAudioTransportActive &&
          !_programAudioPausedByShuttle) {
        evaluator.pauseProgramAudio();
      }
      if (_programAudioTransportActive) _programAudioPausedByShuttle = true;
      return;
    }
    if (_programAudioPausedByShuttle) {
      // L3b: back to 1x while still playing. Reopen at the current playhead
      // through the normal prepare/play path (user clip/track mutes kept).
      _programAudioPausedByShuttle = false;
      if (_programAudioTransportActive || _playedProgramAudio) {
        evaluator?.stopProgramAudio();
      }
      _programAudioTransportActive = false;
      _playedProgramAudio = false;
      _lastProgramAudioSeekSample = null;
      _lastProgramAudioPrepareFingerprint = null;
      return;
    }
    if (!_programAudioTransportActive || evaluator == null) return;
    if (widget.session.isAdvancingPlayheadFromClock) return;
    final sample = _clampedPlayheadSample(
      sampleCount: _lastAudioEvaluation?.sampleCount,
    );
    if (_lastProgramAudioSeekSample == sample) return;
    evaluator.seekProgramAudio(sample: sample);
    _lastProgramAudioSeekSample = sample;
  }

  int _clampedPlayheadSample({int? sampleCount}) {
    final raw = _playheadStartSample();
    if (sampleCount == null || sampleCount <= 0) return raw;
    return raw.clamp(0, sampleCount - 1);
  }

  ({int durationUs, int frameCount, int canvasWidth, int canvasHeight})
      _sequenceBounds() {
    final fps = widget.session.professional.sequenceFrameRate;
    final projectJson = Map<String, dynamic>.from(
      widget.session.professional.nleDocument.toJson(),
    );
    return sequenceDeliveryBoundsFromProjectJson(
      projectJson,
      fpsNumerator: fps.numerator,
      fpsDenominator: fps.denominator,
    );
  }

  int? _deliveryFrameIndex() {
    final fps = widget.session.professional.sequenceFrameRate;
    final bounds = _sequenceBounds();
    return monitorDeliveryFrameIndex(
      playheadUs: widget.session.playheadUs,
      fpsNumerator: fps.numerator,
      fpsDenominator: fps.denominator,
      sequenceDurationUs: bounds.durationUs,
      frameCount: bounds.frameCount,
    );
  }

  ProgramFramePixels _opaqueBlackProgramFrame({
    required int canvasWidth,
    required int canvasHeight,
  }) {
    return ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 'monitor-empty-sequence-opaque-black',
      ),
      width: canvasWidth,
      height: canvasHeight,
      rgba: opaqueBlackProgramRgba(canvasWidth, canvasHeight),
    );
  }

  ProductShellProgramAudioPlan _planForSession() {
    final professional = widget.session.professional;
    final embedded = professional.includeEmbeddedAudioInProgramAudio ||
        widget.includeEmbeddedAudioInProgramAudio;
    final limiter = professional.limiterChoice.enabled
        ? professional.limiterChoice
        : widget.limiterChoice;
    return planProductShellProgramAudio(
      includeEmbeddedAudioInProgramAudio: embedded,
      limiterChoice: limiter,
      previewCanPlayProgramAudio: previewCanPlayProgramAudioFromEvaluator(
        professional.programAudioEvaluator,
      ),
    );
  }

  NormalizedTimelineSnapshot _snapshotFromSession(
    ProductShellProgramAudioPlan plan,
  ) {
    final clips = widget.session.clips;
    // Pull captions from workbench ProjectDocument so coverageForCaption can
    // draw glyphs. Empty project captions → empty entries (honest).
    final projectJson = Map<String, dynamic>.from(
      widget.session.professional.nleDocument.toJson(),
    );
    final captionEntries = captionEntriesFromProjectJson(
      projectJson,
      visibleOnly: true,
    );
    final captionFontsRaw = projectJson['captionFonts'];
    final captionFonts = captionFontsRaw is List
        ? [for (final f in captionFontsRaw) f.toString()]
        : const <String>[];
    final effectsRaw = projectJson['effects'];
    final programEffects = effectsRaw is List
        ? [
            for (final e in effectsRaw)
              if (e is Map) Map<String, dynamic>.from(e),
          ]
        : null;
    final captionMotion = captionMotionByCaptionIdFromProjectJson(projectJson);
    final captionStyles = captionStylesByCaptionIdFromProjectJson(projectJson);
    final captionWords = captionWordsByCaptionIdFromProjectJson(projectJson);
    final effectClipIds = collectReachableDocumentClipIds(
      projectJson,
      clips.map((c) => c.id),
    );
    widget.session.professional.syncExportCaptionsHaveMotion();
    return NormalizedTimelineSnapshot(
      mediaVersionsByClipId: {
        for (final c in clips)
          if (c.assetId != null) c.id: c.assetId!,
      },
      captionEntries: captionEntries,
      captionFonts: captionFonts,
      burnCaptions: true,
      captionMotionByCaptionId: captionMotion,
      captionStylesByCaptionId: captionStyles,
      captionWordsByCaptionId: captionWords,
      clipGainsByClipId: {
        for (final c in clips)
          c.id: OfficialClipGain(staticDb: c.gainDb),
      },
      includeEmbeddedAudioInProgramAudio:
          plan.includeEmbeddedAudioInProgramAudio,
      // Caption hit testing only. Do not set fixedProjectJson: native picture
      // sampling treats a non-null fixed document as the frozen export copy.
      captionSequenceFps: _sequenceFrameRateFromProjectJson(projectJson),
      // Design 3.11 item 9: timeline file LUT on the same compositor (monitor).
      programEffects: programEffects,
      clipColorGradesByClipId: extractClipColorGradesByClipId(
        widget.session.professionalPanelPreview['clips'],
        clipIds: effectClipIds,
      ),
      clipMotionMasksByClipId: extractClipMotionMasksByClipId(
        widget.session.professionalPanelPreview['clips'],
        clipIds: effectClipIds,
      ),
      clipAdjustmentLayersByClipId: extractClipAdjustmentLayersByClipId(
        widget.session.professionalPanelPreview['clips'],
        clipIds: effectClipIds,
      ),
      clipRetimeByClipId: extractClipRetimeByClipId(
        widget.session.professionalPanelPreview['clips'],
        clipIds: effectClipIds,
      ),
    );
  }

  /// 48 kHz timeline sample index for the current playhead (existing rate).
  int _playheadStartSample() {
    final us = widget.session.playheadUs;
    if (us <= 0) return 0;
    return (us * 48000) ~/ 1000000;
  }

  Future<void> _syncProgramAudio(
    ProductShellProgramAudioPlan plan, {
    required int requestId,
  }) async {
    final evaluator = widget.session.professional.programAudioEvaluator;
    final dir = widget.session.professional.programAudioScratchDirectory;

    if (widget.session.isPlaying &&
        widget.session.shuttleSilencesProgramAudio) {
      // L3b: never open/start program audio during non-1x shuttle. If audio
      // was already open (shuttle entered from 1x play), pause it once.
      if (evaluator != null &&
          _programAudioTransportActive &&
          !_programAudioPausedByShuttle) {
        evaluator.pauseProgramAudio();
        _programAudioPausedByShuttle = true;
      }
      return;
    }

    if (!widget.session.isPlaying) {
      _programAudioPausedByShuttle = false;
      if (_programAudioHeldPausedByScrub ||
          widget.session.pauseProgramAudioBeforeSeek) {
        return;
      }
      // Explicit pause path.
      if (_programAudioTransportActive || _playedProgramAudio) {
        evaluator?.stopProgramAudio();
      }
      _programAudioTransportActive = false;
      _playedProgramAudio = false;
      _lastAudioEvaluation = null;
      _lastProgramAudioSeekSample = null;
      _lastProgramAudioPrepareFingerprint = null;
      return;
    }

    if (!plan.previewCanPlayProgramAudio) return;
    if (evaluator == null || dir == null || dir.isEmpty) return;

    final clipGains = {
      for (final c in widget.session.clips) c.id: c.gainDb,
    };
    final mutedClipIds = {
      for (final c in widget.session.clips)
        if (c.muted) c.id,
    };
    final trackMuted = {
      for (final t in widget.session.tracks) t.id: t.muted,
    };
    final trackSolo = {
      for (final t in widget.session.tracks) t.id: t.solo,
    };
    final trackGains = {
      for (final t in widget.session.tracks) t.id: t.gainDb,
    };
    final project = Map<String, dynamic>.from(
      widget.session.professional.nleDocument.toJson(),
    );
    final profPreview = widget.session.professionalPanelPreview;
    final audioTrackGains = {
      for (final t in widget.session.tracks)
        if (widget.session.professional.isAudioTrack(t.id)) t.id: t.gainDb,
    };
    final mixerSpec = widget.session.professional.buildProgramAudioMixerSpec(
      professionalData: profPreview,
      trackGainDbByTrackId: audioTrackGains,
    );
    final clipIds = {for (final c in widget.session.clips) c.id};
    final clipAudioGainCurves = extractMappedClipAudioGainCurvesByClipId(
      profPreview['clips'],
      clipIds: clipIds,
    );
    final clipRetime = extractClipRetimeByClipId(
      profPreview['clips'],
      clipIds: collectReachableDocumentClipIds(project, clipIds),
    );
    final fingerprint = programAudioPrepareFingerprint(
      clipGainsByClipId: clipGains,
      mutedClipIds: mutedClipIds,
      trackMutedById: trackMuted,
      trackSoloById: trackSolo,
      trackGainsById: trackGains,
      mixerConfigFingerprint: mixerSpec.canonicalFingerprint(),
      audioBusGraphFingerprint: programAudioBusGraphFingerprint(project),
      clipAudioGainCurvesFingerprint:
          programClipAudioGainCurvesFingerprint(clipAudioGainCurves),
      clipRetimeFingerprint: programClipRetimeFingerprint(clipRetime),
    );

    // Design 3.11 item 7 + Group B audio PEC: while playing, clip gain/mute,
    // track mute/solo/gainDb, mixer DSP/two-pass LUFS, bus topology, or
    // audio.gainDb curve changes require re-prepare from the current playhead.
    final needsReprepare = _programAudioTransportActive &&
        _lastProgramAudioPrepareFingerprint != null &&
        _lastProgramAudioPrepareFingerprint != fingerprint;
    if (_programAudioTransportActive && !needsReprepare) {
      // Already open with the same program-audio inputs; playhead drag sought
      // in _applyProgramAudioTransportEdge. Do not reopen on every notify.
      return;
    }
    if (needsReprepare) {
      evaluator.stopProgramAudio();
      _programAudioTransportActive = false;
      _lastProgramAudioSeekSample = null;
    }

    patchProductShellAssetExternalLocators(
      project,
      uriByAssetId: {
        ...widget.session.originalMediaBinUriByAssetId,
      },
    );
    // Clip static gains only — track fader/gainDb is applied once at the track
    // strip via _programAudioMixerConfig (no double application).
    patchProductShellClipStaticGains(
      project,
      staticDbByClipId: clipGains,
    );
    // Live session clip mutes → prepare-copy marker (not enabled=false).
    // Track mute/solo already come from nleDocument rebuilt from session.
    patchProductShellClipProgramAudioMutes(
      project,
      mutedClipIds: mutedClipIds,
    );
    patchProductShellProgramAudioMixerConfig(
      project,
      mixerConfig: mixerSpec.toJson(),
    );
    patchProductShellClipAudioGainCurves(
      project,
      audioGainCurvesByClipId: clipAudioGainCurves,
    );
    patchProductShellClipRetime(
      project,
      clipRetimeByClipId: clipRetime,
    );
    final startPlayheadUs = widget.session.playheadUs;
    final prepDir = formatMonitorProgramAudioScratchDirectory(
      dir,
      runEpochUs: _monitorProgramAudioRunEpochUs,
      sequence: ++_monitorProgramAudioPrepSeq,
    );
    final evaluation = await evaluator.prepareProgramAudio(
      projectDocument: project,
      includeEmbeddedAudioInProgramAudio:
          plan.includeEmbeddedAudioInProgramAudio,
      limiterChoice: plan.limiterChoice,
      directory: prepDir,
    );
    if (!mounted ||
        !_refreshCoalescer.isCurrent(requestId) ||
        !widget.session.isPlaying ||
        widget.session.shuttleSilencesProgramAudio) {
      // L3b: the transport left 1x while prepare was in flight; do not start
      // normal-speed program audio under a reverse / fast-forward picture.
      return;
    }
    if (_programAudioTransportActive) return;
    final rawStartSample =
        startPlayheadUs <= 0 ? 0 : (startPlayheadUs * 48000) ~/ 1000000;
    final startSample = evaluation.sampleCount <= 0
        ? rawStartSample
        : rawStartSample.clamp(0, evaluation.sampleCount - 1);
    // Start play = open + startSample. Never seek-to-start.
    evaluator.playProgramAudio(
      evaluation: evaluation,
      startSample: startSample,
    );
    _lastAudioEvaluation = evaluation;
    _playedProgramAudio = true;
    _programAudioTransportActive = true;
    _lastProgramAudioSeekSample = startSample;
    _lastProgramAudioPrepareFingerprint = fingerprint;
    widget.session.professional.lastProgramAudioEvaluation = evaluation;
  }

  void _refresh() {
    _refreshCoalescer.request(
      _refreshBody,
      canContinue: () => mounted,
    );
  }

  Future<void> _refreshBody(int id) async {
    final compositor = widget.compositor;
    if (compositor == null || compositor.nativeFrameSource == null) {
      _image?.dispose();
      if (_programAudioTransportActive || _playedProgramAudio) {
        widget.session.professional.programAudioEvaluator?.stopProgramAudio();
      }
      _programAudioTransportActive = false;
      _lastProgramAudioSeekSample = null;
      if (!mounted || !_refreshCoalescer.isCurrent(id)) return;
      setState(() {
        _display = null;
        _image = null;
        _programAudioPlan = _planForSession();
        _playedProgramAudio = false;
        _lastAudioEvaluation = null;
        _statusKind = A52ProgramMonitorStatusKind.noNativeCompositor;
        _statusDetail = null;
      });
      return;
    }

    try {
      _compositeStopwatch
        ..reset()
        ..start();
      final plan = _planForSession();
      final bounds = _sequenceBounds();
      final delivery = _deliveryFrameIndex();
      final ProgramFramePixels full;
      if (delivery == null) {
        // Design 3.11 item 1: frameCount == 0 → opaque black, no captions.
        full = _opaqueBlackProgramFrame(
          canvasWidth: bounds.canvasWidth,
          canvasHeight: bounds.canvasHeight,
        );
      } else {
        final input = ProgramCompositorInput(
          snapshot: _snapshotFromSession(plan),
          deliveryFrameIndex: delivery,
          limiterChoice: plan.limiterChoice,
        );
        // RealtimePlaybackOutlet: final program frame is YUV420 after LUT/captions.
        // Display via injected native preview_pixels (max_long_edge=0) — no Dart
        // convert, no 128 shrink. Same plan still drives prepareAudio/mix48k.
        // Chroma-subsampled edges differ from pre-YUV RGBA; that is intentional.
        final displayConvert = compositor.yuv420ToDisplayRgba;
        if (compositor.rgbaToYuv420 == null || displayConvert == null) {
          throw const StudioException('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE');
        }
        final yuv = await compositor.composeProgramYuv420(input);
        if (!mounted || !_refreshCoalescer.isCurrent(id)) return;
        full = displayConvert(yuv, maxLongEdge: 0);
      }
      _compositeStopwatch.stop();
      final compositeUs = _compositeStopwatch.elapsedMicroseconds;
      Object? audioError;
      try {
        await _syncProgramAudio(plan, requestId: id);
        _lastAudioPrepareFailed = false;
      } catch (e) {
        audioError = e;
        _lastAudioPrepareFailed = true;
        _playedProgramAudio = false;
        _programAudioTransportActive = false;
        _lastProgramAudioSeekSample = null;
        _lastAudioEvaluation = null;
      }
      if (!mounted || !_refreshCoalescer.isCurrent(id)) return;
      // L3/G56 rules 2/3: quality / proxy downgrade is ONLY a post-composite
      // proportional downscale of the already-composed program frame.
      final longest = full.width > full.height ? full.width : full.height;
      final maxEdge =
          widget.session.monitorDisplayMaxLongEdge(fullLongEdge: longest);
      final shown = maxEdge > 0
          ? scaleProgramFrameProportionally(full, maxLongEdge: maxEdge)
          : full;
      // Real dropped-frame accounting: delivery frames between the previous
      // displayed frame and this one that were never displayed.
      var dropped = 0;
      final prev = _lastDeliveredFrameIndex;
      if (widget.session.isPlaying &&
          delivery != null &&
          prev != null &&
          (delivery - prev).abs() > 1) {
        dropped = (delivery - prev).abs() - 1;
        _droppedDeliveryFrames += dropped;
      }
      widget.session.recordCompositeDurationSample(
        frameIndex: delivery ?? 0,
        durationUs: compositeUs,
        droppedDeliveryFrames: dropped,
      );
      setState(() {
        _fullProgram = full;
        _display = shown;
        _lastDeliveredFrameIndex = delivery;
        _programAudioPlan = plan;
        _statusKind = audioError == null
            ? null
            : A52ProgramMonitorStatusKind.audioEvalFailed;
        _statusDetail = audioError?.toString();
      });
      unawaited(_decodeAndApply(shown, id));
    } on StudioException catch (e) {
      if (!mounted || !_refreshCoalescer.isCurrent(id)) return;
      _image?.dispose();
      setState(() {
        _display = null;
        _image = null;
        _programAudioPlan = _planForSession();
        _statusKind = A52ProgramMonitorStatusKind.rejected;
        _statusDetail = e.code;
      });
    } catch (e) {
      if (!mounted || !_refreshCoalescer.isCurrent(id)) return;
      _image?.dispose();
      setState(() {
        _display = null;
        _image = null;
        _programAudioPlan = _planForSession();
        _statusKind = A52ProgramMonitorStatusKind.failed;
        _statusDetail = '$e';
      });
    }
  }

  Future<void> _decodeAndApply(ProgramFramePixels full, int id) async {
    final decoded = await _decode(full);
    if (!mounted || !_refreshCoalescer.isCurrent(id)) {
      decoded.dispose();
      return;
    }
    _image?.dispose();
    setState(() {
      _image = decoded;
    });
  }

  Future<ui.Image> _decode(ProgramFramePixels pixels) async {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      Uint8List.fromList(pixels.rgba),
      pixels.width,
      pixels.height,
      ui.PixelFormat.rgba8888,
      done.complete,
    );
    return done.future;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = EditingBayPalette.of(context);
    final locale =
        WorkbenchLocaleScope.maybeOf(context)?.locale ?? StudioUiLocale.zhHans;
    final strings = A52ProgramMonitorStrings(locale);
    final bounds = _sequenceBounds();
    return SizedBox(
      key: const Key('program-compositor-frame'),
      height: widget.height,
      width: double.infinity,
      child: ColoredBox(
        color: Color(palette.canvas),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_display != null)
              // Layout fit only: the child keeps the program frame's pixel
              // aspect; FittedBox scales it to the panel, centered.
              FittedBox(
                key: const Key('program-compositor-scaled'),
                fit: BoxFit.contain,
                child: SizedBox(
                  width: _display!.width.toDouble(),
                  height: _display!.height.toDouble(),
                  child: _image != null
                      ? RawImage(image: _image, fit: BoxFit.fill)
                      : ColoredBox(color: Color(palette.surface)),
                ),
              )
            else
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    strings.statusText(_statusKind, detail: _statusDetail),
                    key: const Key('program-compositor-status'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
            Positioned(
              bottom: 6,
              left: 6,
              child: Directionality(
                key: const Key('a52_program_monitor_technical_ltr'),
                textDirection: TextDirection.ltr,
                child: Text(
                  '${bounds.canvasWidth}x${bounds.canvasHeight} · ${_statusKind?.code ?? (_display != null ? 'LIVE' : 'WAIT')}',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(palette.textSecondary),
                  ),
                ),
              ),
            ),
            if (widget.session.isPlaying &&
                (!(_programAudioPlan?.previewCanPlayProgramAudio ?? false) ||
                    _lastAudioPrepareFailed) &&
                widget.session.playbackClockStatusLabel != null)
              Positioned(
                top: 8,
                right: 8,
                child: DecoratedBox(
                  key: const Key('program-compositor-clock-source-badge'),
                  decoration: BoxDecoration(
                    color: Color(palette.surface),
                    border: Border.all(
                      color: Color(palette.statusWarn),
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      widget.session.playbackClockStatusLabel!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Color(palette.statusWarn),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
