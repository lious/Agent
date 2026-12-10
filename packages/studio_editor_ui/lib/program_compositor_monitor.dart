/// Product-shell center surface for ProgramCompositor / RealtimePlaybackOutlet
/// program frames. Schematic LUT/transition canvases are not this path.
library;

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/clip_gain.dart';
import 'package:studio_document/caption_s1_compose.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_document/time.dart';

import 'professional_nle_adapter.dart';
import 'workbench_session.dart';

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

class ProgramCompositorMonitorState extends State<ProgramCompositorMonitor> {
  ProgramFramePixels? _display;
  String? _status;
  ui.Image? _image;
  int _requestId = 0;
  ProductShellProgramAudioPlan? _programAudioPlan;
  ProductShellProgramAudioEvaluation? _lastAudioEvaluation;
  bool _playedProgramAudio = false;
  /// True after a successful play open for the current isPlaying session.
  bool _programAudioTransportActive = false;
  int? _lastProgramAudioSeekSample;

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
    _refresh();
  }

  @override
  void didUpdateWidget(covariant ProgramCompositorMonitor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_onSession);
      widget.session.addListener(_onSession);
    }
    if (oldWidget.compositor != widget.compositor ||
        oldWidget.session != widget.session) {
      _refresh();
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSession);
    widget.session.professional.programAudioEvaluator?.stopProgramAudio();
    _programAudioTransportActive = false;
    _playedProgramAudio = false;
    _lastProgramAudioSeekSample = null;
    _image?.dispose();
    super.dispose();
  }

  void _onSession() {
    _applyProgramAudioTransportEdge();
    // Seek includes picture: always recompose at the new playhead.
    _refresh();
  }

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
    if (!_programAudioTransportActive || evaluator == null) return;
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

  int _deliveryFrameIndex() {
    final fps = widget.session.professional.sequenceFrameRate;
    return deliveryFrameIndexFromPlayheadUs(
      playheadUs: widget.session.playheadUs,
      fpsNumerator: fps.numerator,
      fpsDenominator: fps.denominator,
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
    final captionEntries = captionEntriesFromProjectJson(projectJson);
    final captionFontsRaw = projectJson['captionFonts'];
    final captionFonts = captionFontsRaw is List
        ? [for (final f in captionFontsRaw) f.toString()]
        : const <String>[];
    return NormalizedTimelineSnapshot(
      mediaVersionsByClipId: {
        for (final c in clips)
          if (c.assetId != null) c.id: c.assetId!,
      },
      captionEntries: captionEntries,
      captionFonts: captionFonts,
      clipGainsByClipId: {
        for (final c in clips)
          c.id: OfficialClipGain(staticDb: c.gainDb),
      },
      includeEmbeddedAudioInProgramAudio:
          plan.includeEmbeddedAudioInProgramAudio,
      // Caption hit testing only. Do not set fixedProjectJson: native picture
      // sampling treats a non-null fixed document as the frozen export copy.
      captionSequenceFps: _sequenceFrameRateFromProjectJson(projectJson),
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

    if (!widget.session.isPlaying) {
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
      return;
    }

    if (!plan.previewCanPlayProgramAudio) return;
    if (evaluator == null || dir == null || dir.isEmpty) return;
    // Already open: playhead drag sought in _applyProgramAudioTransportEdge.
    // Do not reopen on every notify / compose.
    if (_programAudioTransportActive) return;

    final project = Map<String, dynamic>.from(
      widget.session.professional.nleDocument.toJson(),
    );
    patchProductShellAssetExternalLocators(
      project,
      uriByAssetId: {
        ...widget.session.originalMediaBinUriByAssetId,
      },
    );
    // Live session clip static gains → officialClipGain on the prepare copy.
    patchProductShellClipStaticGains(
      project,
      staticDbByClipId: {
        for (final c in widget.session.clips) c.id: c.gainDb,
      },
    );
    // Live session clip mutes → prepare-copy marker (not enabled=false).
    // Track mute/solo already come from nleDocument rebuilt from session.
    patchProductShellClipProgramAudioMutes(
      project,
      mutedClipIds: {
        for (final c in widget.session.clips)
          if (c.muted) c.id,
      },
    );
    final evaluation = await evaluator.prepareProgramAudio(
      projectDocument: project,
      includeEmbeddedAudioInProgramAudio:
          plan.includeEmbeddedAudioInProgramAudio,
      limiterChoice: plan.limiterChoice,
      directory: dir,
    );
    if (!mounted || requestId != _requestId || !widget.session.isPlaying) {
      return;
    }
    if (_programAudioTransportActive) return;
    final startSample = _clampedPlayheadSample(
      sampleCount: evaluation.sampleCount,
    );
    // Start play = open + startSample. Never seek-to-start.
    evaluator.playProgramAudio(
      evaluation: evaluation,
      startSample: startSample,
    );
    _lastAudioEvaluation = evaluation;
    _playedProgramAudio = true;
    _programAudioTransportActive = true;
    _lastProgramAudioSeekSample = startSample;
    widget.session.professional.lastProgramAudioEvaluation = evaluation;
  }

  Future<void> _refresh() async {
    final id = ++_requestId;
    final compositor = widget.compositor;
    if (compositor == null || compositor.nativeFrameSource == null) {
      _image?.dispose();
      if (_programAudioTransportActive || _playedProgramAudio) {
        widget.session.professional.programAudioEvaluator?.stopProgramAudio();
      }
      _programAudioTransportActive = false;
      _lastProgramAudioSeekSample = null;
      if (!mounted || id != _requestId) return;
      setState(() {
        _display = null;
        _image = null;
        _programAudioPlan = _planForSession();
        _playedProgramAudio = false;
        _lastAudioEvaluation = null;
        _status =
            '节目合成器未接 native CPU 合成（真实媒体）。不以色块冒充节目帧。';
      });
      return;
    }

    try {
      final plan = _planForSession();
      final input = ProgramCompositorInput(
        snapshot: _snapshotFromSession(plan),
        deliveryFrameIndex: _deliveryFrameIndex(),
        limiterChoice: plan.limiterChoice,
      );
      // RealtimePlaybackOutlet: one composePixels for frames; same plan drives
      // prepareAudio/mix48k play when evaluator + Pulse are bound.
      // User t536u: no 128 bitmap shrink for the product monitor. Display the
      // compositor's own program frame; layout fits it into the panel.
      final full = await compositor.composePixels(input);
      Object? audioError;
      try {
        await _syncProgramAudio(plan, requestId: id);
      } catch (e) {
        audioError = e;
        _playedProgramAudio = false;
        _programAudioTransportActive = false;
        _lastProgramAudioSeekSample = null;
        _lastAudioEvaluation = null;
      }
      if (!mounted || id != _requestId) return;
      setState(() {
        _display = full;
        _programAudioPlan = plan;
        _status = audioError == null
            ? null
            : '节目帧已合成；节目声音求值失败：$audioError';
      });
      final decoded = await _decode(full);
      if (!mounted || id != _requestId) {
        decoded.dispose();
        return;
      }
      _image?.dispose();
      setState(() {
        _image = decoded;
      });
    } on StudioException catch (e) {
      if (!mounted || id != _requestId) return;
      _image?.dispose();
      setState(() {
        _display = null;
        _image = null;
        _programAudioPlan = _planForSession();
        _status = '节目合成拒绝：${e.code}（诚实失败，不是节目帧）';
      });
    } catch (e) {
      if (!mounted || id != _requestId) return;
      _image?.dispose();
      setState(() {
        _display = null;
        _image = null;
        _programAudioPlan = _planForSession();
        _status = '节目合成失败：$e';
      });
    }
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
    return SizedBox(
      key: const Key('program-compositor-frame'),
      height: widget.height,
      width: double.infinity,
      child: ColoredBox(
        color: const Color(0xFF101218),
        child: _display != null
            // Layout fit only: the child keeps the program frame's pixel
            // aspect; FittedBox scales it to the panel, centered.
            ? FittedBox(
                key: const Key('program-compositor-scaled'),
                fit: BoxFit.contain,
                child: SizedBox(
                  width: _display!.width.toDouble(),
                  height: _display!.height.toDouble(),
                  child: _image != null
                      ? RawImage(image: _image, fit: BoxFit.fill)
                      : const ColoredBox(color: Color(0xFF202228)),
                ),
              )
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _status ?? '等待节目帧…',
                    key: const Key('program-compositor-status'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ),
      ),
    );
  }
}
