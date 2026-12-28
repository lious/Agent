import 'dart:async';

import 'package:studio_contracts/studio_contracts.dart';

import 'caption_motion.dart';
import 'caption_program_frame_draw.dart';
import 'caption_s1_compose.dart';
import 'program_compositor_contract.dart';
import 'program_frame_pixels.dart';
import 's2_file_lut.dart';
import 'time.dart';

/// Native-CPU program-frame source for S1.
///
/// Production wiring must supply pixels from the native CPU compose path
/// (`native/studio_media` + `TimelineVideoGraph` sampling of real media).
/// May be sync (test doubles) or async (real NativeMedia / sm_preview).
/// Test doubles may inject known buffers for outlet/monitor wiring only —
/// that is not a claim that product preview/export are consistent.
typedef S1NativeProgramFrameSource = FutureOr<ProgramFramePixels> Function(
  ProgramCompositorInput input,
);

/// S1 program compositor: single video track, rate=1.
///
/// Captions: without [coverageForCaption], caption-bearing snapshots still
/// refuse with [S1_CAPTIONS_UNSUPPORTED] (honest — not a silent drop). With
/// [coverageForCaption], native video is composed first, then
/// [drawCaptionsOntoProgramFrame] draws glyphs at full engineering canvas.
/// [TimelineVideoGraph] still refuses caption-bearing ProjectDocuments;
/// video sampling must use [projectDocumentJsonWithoutCaptionsForVideoGraph].
/// Unsupported combinations refuse with [StudioException]. Program-frame
/// pixels require [nativeFrameSource] (native CPU compose of real timeline
/// media). Without it, [composePixels] refuses — it does **not** invent
/// solid-color frames and call them program frames.
final class S1ProgramCompositor implements ProgramCompositor {
  S1ProgramCompositor({
    this.canvasWidth = 1920,
    this.canvasHeight = 1080,
    this.nativeFrameSource,
    this.coverageForCaption,
    this.coverageForEntry,
    this.sequenceFps,
    this.fileLutCubeResolver = defaultS2FileLutCubeResolver,
    this.rgbaToYuv420,
    this.yuv420ToDisplayRgba,
  });

  final int canvasWidth;
  final int canvasHeight;

  /// Injected native (or test-double) frame source. Null ⇒ honest refuse.
  final S1NativeProgramFrameSource? nativeFrameSource;

  /// When non-null, caption entries are drawn after native compose via
  /// [drawCaptionsOntoProgramFrame]. Null + captions ⇒ [S1_CAPTIONS_UNSUPPORTED].
  /// Mutable so product shell can rebind when workbench project fontRefs load
  /// (startup may have bound demo/empty fontRefs only).
  CaptionCoverageForCaption? coverageForCaption;
  CaptionCoverageForEntry? coverageForEntry;

  /// Sequence fps for caption delivery-frame hit testing. When null, read from
  /// [NormalizedTimelineSnapshot.fixedProjectJson] or refuse.
  final FrameRate? sequenceFps;

  /// Resolves `.cube` text for timeline file-LUT effects (design 3.11 item 9).
  /// Default reads inline `parameters.cubeText`. Missing cube →
  /// [S2_LUT_CUBE_UNAVAILABLE].
  final S2FileLutCubeResolver fileLutCubeResolver;

  /// Final program-frame conversion after LUT and captions (revised plan).
  /// Native `SWS_CS_ITU709` full→limited; null ⇒ honest refuse.
  final ProgramRgbaToYuv420? rgbaToYuv420;

  /// Display convert for the final YUV420 program frame (native preview_pixels,
  /// max_long_edge=0). Null ⇒ monitor must refuse rather than show pre-YUV RGBA.
  final ProgramYuv420ToDisplayRgba? yuv420ToDisplayRgba;

  /// Refuse S1-out-of-scope snapshot shapes before compose.
  void admitS1(NormalizedTimelineSnapshot snapshot) {
    if (snapshot.burnCaptions &&
        snapshot.captionEntries.isNotEmpty &&
        coverageForCaption == null &&
        coverageForEntry == null) {
      throw const StudioException('S1_CAPTIONS_UNSUPPORTED');
    }
  }

  FrameRate _fpsFor(NormalizedTimelineSnapshot snapshot) {
    final explicit = sequenceFps;
    if (explicit != null) return explicit;
    final fromSnap = sequenceFpsFromSnapshot(snapshot);
    if (fromSnap != null) return fromSnap;
    throw const StudioException('S4_CAPTION_SEQUENCE_FPS_REQUIRED');
  }


  ProgramFramePixels _applyFileLutsIfAny(
    ProgramFramePixels pixels,
    ProgramCompositorInput input,
  ) {
    final snap = input.snapshot;
    final project = snap.fixedProjectJson ??
        (snap.programEffects == null
            ? null
            : <String, dynamic>{'effects': snap.programEffects});
    return applyFileLutsFromProjectJson(
      pixels,
      project: project,
      cubeResolver: fileLutCubeResolver,
    );
  }

  Future<ProgramFramePixels> _drawCaptionsIfAny(
    ProgramFramePixels pixels,
    ProgramCompositorInput input,
  ) async {
    if (!input.snapshot.burnCaptions || input.snapshot.captionEntries.isEmpty) {
      return pixels;
    }
    final coverage = coverageForCaption;
    final forEntry = coverageForEntry;
    if (coverage == null && forEntry == null) {
      throw const StudioException('S1_CAPTIONS_UNSUPPORTED');
    }
    if (pixels.width != canvasWidth || pixels.height != canvasHeight) {
      // Captions layout at engineering canvas; refuse monitor-sized frames.
      throw const StudioException('S4_CAPTION_LAYOUT_NOT_FULL_CANVAS');
    }
    final entries = captionProgramDrawEntriesFromSnapshot(input.snapshot);
    return drawCaptionsOntoProgramFrame(
      base: pixels,
      sequenceFps: _fpsFor(input.snapshot),
      deliveryFrameIndex: input.deliveryFrameIndex,
      engineeringCanvasWidth: canvasWidth,
      engineeringCanvasHeight: canvasHeight,
      captions: entries,
      coverageForCaption: coverage ??
          ({
            required String captionId,
            required String text,
            required CaptionCanvas canvas,
            required CaptionMotionFrame motion,
          }) =>
              null,
      coverageForEntry: forEntry,
    );
  }

  Future<ProgramFramePixels> composePixels(ProgramCompositorInput input) async {
    admitS1(input.snapshot);
    final source = nativeFrameSource;
    if (source == null) {
      throw const StudioException('S1_NATIVE_COMPOSE_UNAVAILABLE');
    }
    var pixels = await source(input);
    if (pixels.frame.deliveryFrameIndex != input.deliveryFrameIndex) {
      throw const StudioException('S1_NATIVE_FRAME_INDEX_MISMATCH');
    }
    // Design 3.11 item 9 / 3.5 item 4: file LUT before captions.
    pixels = _applyFileLutsIfAny(pixels, input);
    return _drawCaptionsIfAny(pixels, input);
  }

  /// Final program frame: LUT and captions, then SDR YUV420 BT.709 limited.
  /// Odd width/height refuse with [PROGRAM_FRAME_ODD_DIMENSION] (new code).
  Future<ProgramYuv420Pixels> composeProgramYuv420(
    ProgramCompositorInput input,
  ) async {
    if (rgbaToYuv420 == null) {
      throw const StudioException('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE');
    }
    final rgba = await composePixels(input);
    return programYuv420FromComposedRgba(rgba);
  }

  /// Converts an RGBA buffer that [composePixels] already produced (after LUT
  /// and captions) into the final YUV420 program frame, without composing
  /// again. Lets export keep its diagnostic RGBA and the final YUV420 from the
  /// same composition. Same refusals as [composeProgramYuv420]: missing
  /// conversion → [S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE]; odd width/height
  /// → [PROGRAM_FRAME_ODD_DIMENSION] before conversion.
  ProgramYuv420Pixels programYuv420FromComposedRgba(ProgramFramePixels rgba) {
    final convert = rgbaToYuv420;
    if (convert == null) {
      throw const StudioException('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE');
    }
    if ((rgba.width & 1) != 0 || (rgba.height & 1) != 0) {
      throw const StudioException('PROGRAM_FRAME_ODD_DIMENSION');
    }
    return convert(rgba);
  }

  /// Async compose for real native sources (sm_preview / TimelineVideoGraph).
  Future<ProgramCompositorOutput> composeAsync(
    ProgramCompositorInput input,
  ) async {
    final pixels = await composePixels(input);
    return ProgramCompositorOutput(
      frame: pixels.frame,
      audio: ProgramAudio(
        effectEvaluationId: pixels.frame.effectEvaluationId,
        includesEmbeddedAudio:
            input.snapshot.includeEmbeddedAudioInProgramAudio,
        appliedLimiter: input.limiterChoice.enabled,
      ),
    );
  }

  @override
  ProgramCompositorOutput compose(ProgramCompositorInput input) {
    admitS1(input.snapshot);
    final source = nativeFrameSource;
    if (source == null) {
      throw const StudioException('S1_NATIVE_COMPOSE_UNAVAILABLE');
    }
    final result = source(input);
    if (result is Future<ProgramFramePixels>) {
      // Invoking an async source already scheduled work. Discard it so the
      // refuse path cannot race a closed workspace (orphan Future after
      // OfflineRenderOutlet.encode / tearDown). Prefer composeAsync.
      unawaited(result.then<void>((_) {}, onError: (_, __) {}));
      throw const StudioException('S1_USE_COMPOSE_ASYNC');
    }
    var pixels = result;
    if (pixels.frame.deliveryFrameIndex != input.deliveryFrameIndex) {
      throw const StudioException('S1_NATIVE_FRAME_INDEX_MISMATCH');
    }
    pixels = _applyFileLutsIfAny(pixels, input);
    if (input.snapshot.burnCaptions && input.snapshot.captionEntries.isNotEmpty) {
      // Sync compose cannot await; caption draw is sync once coverage is sync.
      final coverage = coverageForCaption;
      final forEntry = coverageForEntry;
      if (coverage == null && forEntry == null) {
        throw const StudioException('S1_CAPTIONS_UNSUPPORTED');
      }
      if (pixels.width != canvasWidth || pixels.height != canvasHeight) {
        throw const StudioException('S4_CAPTION_LAYOUT_NOT_FULL_CANVAS');
      }
      pixels = drawCaptionsOntoProgramFrame(
        base: pixels,
        sequenceFps: _fpsFor(input.snapshot),
        deliveryFrameIndex: input.deliveryFrameIndex,
        engineeringCanvasWidth: canvasWidth,
        engineeringCanvasHeight: canvasHeight,
        captions: captionProgramDrawEntriesFromSnapshot(input.snapshot),
        coverageForCaption: coverage ??
            ({
              required String captionId,
              required String text,
              required CaptionCanvas canvas,
              required CaptionMotionFrame motion,
            }) =>
                null,
        coverageForEntry: forEntry,
      );
    }
    return ProgramCompositorOutput(
      frame: pixels.frame,
      audio: ProgramAudio(
        effectEvaluationId: pixels.frame.effectEvaluationId,
        includesEmbeddedAudio:
            input.snapshot.includeEmbeddedAudioInProgramAudio,
        appliedLimiter: input.limiterChoice.enabled,
      ),
    );
  }
}
