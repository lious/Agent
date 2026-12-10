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
import 'package:studio_document/s1_program_compositor.dart';

import 'professional_nle_adapter.dart';
import 'workbench_session.dart';

/// Center host keyed `program-compositor-frame`.
///
/// Displays post-compose proportionally scaled pixels when [compositor] has a
/// native frame source. Without one, shows an honest unavailable note — never
/// a solid-color fake claimed as a program frame.
///
/// Program audio: when [DesktopWorkbenchSession.professional] has a
/// [ProductShellProgramAudioEvaluator] with Pulse available, this monitor runs
/// the same prepareAudio / mix48k evaluation S1 export muxes, then plays it.
class ProgramCompositorMonitor extends StatefulWidget {
  const ProgramCompositorMonitor({
    super.key,
    required this.session,
    this.compositor,
    this.maxLongEdge = 128,
    this.height = 220,
    this.includeEmbeddedAudioInProgramAudio = false,
    this.limiterChoice = const ProgramLimiterChoice(enabled: false),
  });

  final DesktopWorkbenchSession session;
  final S1ProgramCompositor? compositor;
  final int maxLongEdge;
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
        oldWidget.session != widget.session ||
        oldWidget.maxLongEdge != widget.maxLongEdge) {
      _refresh();
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_onSession);
    widget.session.professional.programAudioEvaluator?.stopProgramAudio();
    _image?.dispose();
    super.dispose();
  }

  void _onSession() => _refresh();

  int _deliveryFrameIndex() {
    final fps = widget.session.professional.sequenceFrameRate;
    final frameUs = (1000000 * fps.denominator) ~/ fps.numerator;
    final us = widget.session.playheadUs;
    if (us <= 0) return 0;
    return us ~/ frameUs;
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
    return NormalizedTimelineSnapshot(
      mediaVersionsByClipId: {
        for (final c in clips)
          if (c.assetId != null) c.id: c.assetId!,
      },
      captionEntries: const [],
      captionFonts: const [],
      clipGainsByClipId: const {},
      includeEmbeddedAudioInProgramAudio:
          plan.includeEmbeddedAudioInProgramAudio,
    );
  }

  Future<void> _playProgramAudioIfPossible(
    ProductShellProgramAudioPlan plan,
  ) async {
    _playedProgramAudio = false;
    _lastAudioEvaluation = null;
    if (!plan.previewCanPlayProgramAudio) return;
    final evaluator = widget.session.professional.programAudioEvaluator;
    final dir = widget.session.professional.programAudioScratchDirectory;
    if (evaluator == null || dir == null || dir.isEmpty) return;
    final project = Map<String, dynamic>.from(
      widget.session.professional.nleDocument.toJson(),
    );
    patchProductShellAssetExternalLocators(
      project,
      uriByAssetId: {
        for (final e in widget.session.mediaSources.entries) e.key: e.value.uri,
      },
    );
    final evaluation = await evaluator.prepareProgramAudio(
      projectDocument: project,
      includeEmbeddedAudioInProgramAudio:
          plan.includeEmbeddedAudioInProgramAudio,
      limiterChoice: plan.limiterChoice,
      directory: dir,
    );
    evaluator.playProgramAudio(evaluation: evaluation);
    _lastAudioEvaluation = evaluation;
    _playedProgramAudio = true;
    widget.session.professional.lastProgramAudioEvaluation = evaluation;
  }

  Future<void> _refresh() async {
    final id = ++_requestId;
    final compositor = widget.compositor;
    if (compositor == null || compositor.nativeFrameSource == null) {
      _image?.dispose();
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
      final full = await compositor.composePixels(input);
      final scaled = scaleProgramFrameProportionally(
        full,
        maxLongEdge: widget.maxLongEdge,
      );
      Object? audioError;
      try {
        await _playProgramAudioIfPossible(plan);
      } catch (e) {
        audioError = e;
        _playedProgramAudio = false;
        _lastAudioEvaluation = null;
      }
      if (!mounted || id != _requestId) return;
      setState(() {
        _display = scaled;
        _programAudioPlan = plan;
        _status = audioError == null
            ? null
            : '节目帧已合成；节目声音求值失败：$audioError';
      });
      final decoded = await _decode(scaled);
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
        child: Center(
          child: _display != null
              ? SizedBox(
                  key: const Key('program-compositor-scaled'),
                  width: _display!.width.toDouble(),
                  height: _display!.height.toDouble(),
                  child: _image != null
                      ? RawImage(image: _image, fit: BoxFit.contain)
                      : const ColoredBox(color: Color(0xFF202228)),
                )
              : Padding(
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
