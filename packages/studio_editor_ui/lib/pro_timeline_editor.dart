/// Web-safe timeline. PCM peaks are measured, not invented from clip names.
library;

import 'dart:async';

import 'package:studio_media_cache/studio_media_cache.dart';

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'workbench_session.dart';
import 'caption_batch_pro_timeline_i18n.dart';
import 'registered_keyframe_rows.dart';
import 'workbench_motion_language.dart';
import 'workbench_editing_bay_theme.dart';
import 'professional_nle_adapter.dart';
import 'timeline_touch_gesture_coordinator.dart';

final class AudioWaveformPeaks {
  AudioWaveformPeaks(List<double> values) : values = List.unmodifiable(values);
  final List<double> values;
  factory AudioWaveformPeaks.fromPcm(List<double> pcm, {int bucketSize = 128}) {
    if (bucketSize <= 0) throw ArgumentError.value(bucketSize);
    final result = <double>[];
    for (var i = 0; i < pcm.length; i += bucketSize) {
      var peak = 0.0;
      for (var j = i; j < math.min(i + bucketSize, pcm.length); j++) {
        if (!pcm[j].isFinite) throw ArgumentError('Non-finite PCM');
        peak = math.max(peak, pcm[j].abs());
      }
      result.add(peak);
    }
    return AudioWaveformPeaks(result);
  }
}


List<double> _sliceInjected(
  List<double> values,
  int sourceDurationUs,
  int sourceInUs,
  int sourceSpanUs,
) {
  if (values.isEmpty || sourceDurationUs <= 0) return values;
  final start = (sourceInUs / sourceDurationUs * values.length).floor().clamp(
    0,
    values.length,
  );
  final end = ((sourceInUs + sourceSpanUs) / sourceDurationUs * values.length)
      .ceil()
      .clamp(0, values.length);
  if (end <= start) return const [];
  return values.sublist(start, end);
}

class FilmstripPainter extends CustomPainter {
  const FilmstripPainter({
    required this.pixelsPerSecond,
    required this.durationSeconds,
    this.palette,
  });
  final double pixelsPerSecond, durationSeconds;
  final EditingBayPalette? palette;
  int get frameCount =>
      (durationSeconds * pixelsPerSecond / 48).ceil().clamp(1, 512);
  @override
  void paint(Canvas canvas, Size size) {
    final resolvedPalette = palette ?? EditingBayPalette.resolve(skinMode: EditingBaySkinMode.darkPro, accentPreset: EditingBayAccentPreset.iceBlue);
    final n = frameCount;
    for (var i = 0; i < n; i++) {
      final x = i * size.width / n;
      final rect = Rect.fromLTWH(x + 1, 0, size.width / n - 2, size.height);
      canvas.drawRect(
        rect,
        Paint()
          ..color = Color.lerp(
            Color(resolvedPalette.surface),
            Color(resolvedPalette.surfaceRaised),
            (i % 7) / 6,
          )!,
      );
      final path = Path()
        ..moveTo(x + 2, size.height * .8)
        ..lineTo(x + size.width / n * .4, size.height * .3)
        ..lineTo(x + size.width / n * .7, size.height * .7)
        ..lineTo(x + size.width / n - 2, size.height * .2);
      canvas.drawPath(
        path,
        Paint()
          ..color = Color(resolvedPalette.hairline)
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant FilmstripPainter old) =>
      old.pixelsPerSecond != pixelsPerSecond ||
      old.durationSeconds != durationSeconds ||
      old.palette != palette;
}

class AudioWaveformPainter extends CustomPainter {
  const AudioWaveformPainter({
    required this.peaks,
    this.muted = false,
    this.gainDb = 0,
    this.palette,
  });
  final AudioWaveformPeaks peaks;
  final bool muted;
  final double gainDb;
  final EditingBayPalette? palette;
  @override
  void paint(Canvas canvas, Size size) {
    final resolvedPalette = palette ?? EditingBayPalette.resolve(skinMode: EditingBaySkinMode.darkPro, accentPreset: EditingBayAccentPreset.iceBlue);
    final count = peaks.values.length;
    if (count == 0) return;
    final bars = math.max(1, (size.width / 3).floor());
    final gain = math.pow(10, gainDb / 20);
    for (var i = 0; i < bars; i++) {
      var peak = 0.0;
      final start = (i * count / bars).floor();
      final end = math
          .max(start + 1, ((i + 1) * count / bars).ceil())
          .clamp(0, count);
      for (var j = start; j < end; j++) {
        peak = math.max(peak, peaks.values[j] * gain);
      }
      if (peak < 0) continue; // unfinished segment: blank placeholder, not a fake waveform
      final h = peak.clamp(0, 1) * size.height;
      canvas.drawLine(
        Offset(i * size.width / bars, (size.height - h) / 2),
        Offset(i * size.width / bars, (size.height + h) / 2),
        Paint()
          ..strokeWidth = 2
          ..color = muted
              ? Color(resolvedPalette.disabled)
              : peak >= .98
              ? Color(resolvedPalette.statusError)
              : Color(resolvedPalette.statusOk),
      );
    }
  }

  @override
  bool shouldRepaint(covariant AudioWaveformPainter old) =>
      old.peaks != peaks ||
      old.muted != muted ||
      old.gainDb != gainDb ||
      old.palette != palette;
}

class ProTimelineEditor extends StatefulWidget {
  const ProTimelineEditor({
    super.key,
    required this.session,
    this.audioPeaks = const {},
    this.mediaSources = const {},
    this.filmstripCache,
    this.waveformCache,
    this.touchGestureCoordinator,
  });
  final DesktopWorkbenchSession session;

  /// Inject PCM-derived peaks by source asset/clip id. No fake media decoding.
  final Map<String, AudioWaveformPeaks> audioPeaks;
  final Map<String, MediaCacheSource> mediaSources;
  final FilmstripCachePort? filmstripCache;
  final WaveformPeakCachePort? waveformCache;
  final TimelineTouchGestureCoordinator? touchGestureCoordinator;
  @override
  State<ProTimelineEditor> createState() => _ProTimelineEditorState();
}

class _ProTimelineEditorState extends State<ProTimelineEditor> {
  EditingBayPalette get _palette => EditingBayPalette.of(context);
  DesktopWorkbenchSession get s => widget.session;
  double? guide;
  String dragSide = "move";
  int? dragTarget;
  double delta = 0;
  String? active;
  bool edgeDragCanceled = false;
  final Set<int> _edgePointers = <int>{};
  final Map<int, String> _edgePointerClipIds = <int, String>{};
  final Map<int, Offset> _canvasPointers = <int, Offset>{};
  bool _pinchActive = false;
  bool _pinchLockedUntilAllUp = false;
  double _pinchStartDistance = 0.0;
  double _pinchBaseZoom = 1.0;
  double _pinchAnchorTimeSec = 0.0;
  String? _lastCompoundTapClipId;
  Duration? _lastCompoundTapTime;
  Offset? _lastCompoundTapPos;
  PointerDeviceKind? _lastCompoundTapKind;
  final Map<int, Offset> _compoundDownPos = <int, Offset>{};

  void _clearCompoundTap() {
    _lastCompoundTapClipId = null;
    _lastCompoundTapTime = null;
    _lastCompoundTapPos = null;
    _lastCompoundTapKind = null;
    _compoundDownPos.clear();
  }

  bool get isPinchZooming => _pinchActive;

  bool get _isTimelineGestureActive =>
      active != null ||
      _pinchActive ||
      _pinchLockedUntilAllUp ||
      _canvasPointers.isNotEmpty;

  bool _isTwoFingerSameClipEdge() {
    if (_canvasPointers.length != 2) return false;
    final ids = _canvasPointers.keys.toList(growable: false);
    final c0 = _edgePointerClipIds[ids[0]];
    final c1 = _edgePointerClipIds[ids[1]];
    return c0 != null && c1 != null && c0 == c1;
  }

  void _applyAnchoredZoom({
    required double nextZoom,
    required double anchorCanvasX,
    required double canvasWidth,
    required double anchorTimeSec,
  }) {
    final clampedZoom = nextZoom.clamp(minZoom, maxZoom).toDouble();
    final durationSec = math.max(0.001, s.timelineDurationUs / 1e6);
    final newPps = canvasWidth / durationSec * clampedZoom;
    final nextScroll = math.max(0.0, anchorTimeSec * newPps - anchorCanvasX);
    s.scrollOffset = nextScroll;
    s.zoomTimeline(clampedZoom);
  }
  final _loads = <String, Future<(List<Uint8List>?, WaveformPeaks?)>>{};
  final _gate = FilmstripGenerationGate();
  final _slotIdentity = <String, String>{};
  final _slotGeneration = <String, int>{};
  final _acceptedFrames = <String, List<Uint8List>>{};
  Timer? _partialTimer;
  int _visibleStartUs = 0;
  int _visibleEndUs = 0;

  @override
  void initState() {
    super.initState();
    widget.session.registerTimelineGestureProbe(
      this,
      () => mounted && _isTimelineGestureActive,
    );
  }

  @override
  void dispose() {
    widget.session.unregisterTimelineGestureProbe(this);
    _partialTimer?.cancel();
    super.dispose();
  }

  void _watchPartial() {
    _partialTimer ??= Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }
  @override
  void didUpdateWidget(covariant ProTimelineEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.session, widget.session)) {
      oldWidget.session.unregisterTimelineGestureProbe(this);
      widget.session.registerTimelineGestureProbe(
        this,
        () => mounted && _isTimelineGestureActive,
      );
    }
    if (oldWidget.filmstripCache != widget.filmstripCache ||
        oldWidget.waveformCache != widget.waveformCache) {
      _loads.clear();
    }
  }

  static const headerWidth = 220.0;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) => _buildTimeline(context),
  );

  Widget _buildTimeline(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final canvasWidth = math.max(1.0, box.maxWidth - headerWidth);
      final pps = canvasWidth / (s.timelineDurationUs / 1e6) * s.zoom;
      _visibleStartUs = (s.scrollOffset / pps * 1e6).round();
      _visibleEndUs = ((s.scrollOffset + canvasWidth) / pps * 1e6).round();
      int us(double x) => ((x + s.scrollOffset) / pps * 1e6).round().clamp(
        0,
        s.timelineDurationUs,
      );
      final c51 = CaptionBatchProTimelineStrings.of(context);
      final toolbar = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton(
                  onPressed: s.splitAtPlayhead,
                  child: Text(c51.proSplit),
                ),
                TextButton(
                  onPressed: s.deleteSelected,
                  child: Text(c51.proLiftDelete),
                ),
                TextButton(
                  onPressed: s.extractSelected,
                  child: Text(c51.proExtractDelete),
                ),
                TextButton(
                  onPressed: s.duplicateSelected,
                  child: Text(c51.proDuplicateClip),
                ),
                TextButton(
                  key: const Key('pro-timeline-copy'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () {
                    unawaited(
                      s.copySelectedClipsToOsClipboard(
                        gestureActive: _isTimelineGestureActive,
                      ),
                    );
                  },
                  child: Text(c51.proCopy),
                ),
                TextButton(
                  key: const Key('pro-timeline-paste'),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: () {
                    unawaited(
                      s.pasteClipsFromOsClipboard(
                        gestureActive: _isTimelineGestureActive,
                        isGestureActive: () =>
                            mounted && _isTimelineGestureActive,
                      ),
                    );
                  },
                  child: Text(c51.proPaste),
                ),
                Directionality(
                  key: const Key('c51_pro_timeline_technical_ltr'),
                  textDirection: TextDirection.ltr,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final rate in [0.5, 1.0, 1.5, 2.0])
                        TextButton(
                          onPressed: () => s.rateStretchSelected(rate),
                          child: Text('${rate}x'),
                        ),
                    ],
                  ),
                ),
                if (s.pendingRetimeTransitionRemoval?.kind ==
                    PendingRetimeKind.constantRate)
                  FilledButton(
                    key: const Key('pro-timeline-retime-remove-transitions'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () {
                      s.applyPendingRetimeRemovingConflictingTransitions();
                    },
                    child: Text(c51.proRemoveConflictingTransitionsRetime),
                  ),
                TextButton(
                  onPressed: s.toggleSnapping,
                  child: Text(c51.proSnappingLabel(s.snapping)),
                ),
                Semantics(
                  button: true,
                  toggled: s.autoCloseMoveEnabled,
                  child: TextButton(
                    key: const ValueKey('pro-timeline-auto-close-move'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: () =>
                        s.setAutoCloseMoveEnabled(!s.autoCloseMoveEnabled),
                    child: Text(
                      c51.proAutoCloseMoveLabel(s.autoCloseMoveEnabled),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: s.toggleMarker,
                  child: Text(c51.proMarkerM),
                ),
                Semantics(
                  button: true,
                  toggled: s.keyframesExpanded,
                  child: TextButton(
                    key: const Key('pro-timeline-keyframes-expand'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: s.toggleKeyframesExpanded,
                    child: Text(c51.proKeyframesRowToggle(s.keyframesExpanded)),
                  ),
                ),
                for (final kind in ['V', 'A', 'C', 'FX'])
                  TextButton(
                    onPressed: () => s.addTrack(kind),
                    child: Text(c51.proAddTrack(kind)),
                  ),
                TextButton(onPressed: s.undo, child: Text(c51.undoButton)),
                TextButton(onPressed: s.redo, child: Text(c51.redoButton)),
              ],
            ),
      );
      final ruler = Row(
        children: [
          const SizedBox(width: headerWidth),
              Expanded(
                child: GestureDetector(
                  key: const Key('workbench-ruler'),
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => s.scrubTo(us(d.localPosition.dx)),
                  onHorizontalDragUpdate: (d) =>
                      s.scrubTo(us(d.localPosition.dx)),
                  child: SizedBox(
                    height: 24,
                    child: CustomPaint(
                      painter: ProRulerPainter(
                                palette: _palette,
                        pixelsPerSecond: pps,
                        offset: s.scrollOffset,
                        playheadUs: s.playheadUs,
                        markers: s.markers,
                      ),
                    ),
                  ),
                ),
              ),
            ],
      );
      final keyframeRowsByTrack = <String, TrackKeyframeRowsResult>{
        if (s.keyframesExpanded)
          for (final track in s.tracks)
            track.id: collectRegisteredKeyframeRows(
              s,
              track,
              activeClipId: active,
              dragSide: dragSide,
              dragTarget: dragTarget,
            ),
      };
      final anyKeyframeRows = keyframeRowsByTrack.values.any(
        (r) => r.rows.isNotEmpty,
      );
      final trackRows = <Widget>[
        if (s.keyframesExpanded && !anyKeyframeRows)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Text(
              c51.proEmptyKeyframesHint,
              key: const Key('pro-timeline-keyframes-empty-note'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        for (final track in s.tracks) ...[
                  SizedBox(
                    height: 78,
                    child: Row(
                      children: [
                        SizedBox(
                          width: headerWidth,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '${track.id} ${s.professional.trackKindFor(track.id) == 'audio'
                                    ? "Audio"
                                    : s.professional.trackKindFor(track.id) == 'caption'
                                    ? "Caption"
                                    : track.id.startsWith("FX")
                                    ? "Effect"
                                    : "Video"}',
                                key: Key('workbench-track-${track.id}'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              SizedBox(
                                height: kStudioMinTouchTargetSize,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    _flag(
                                      'M',
                                      track.muted,
                                      track.locked
                                          ? () => s.professional.status(
                                                'FIELD_LOCKED',
                                              )
                                          : () => s.professional.setTrackMuteSolo(
                                                track.id,
                                                muted: !track.muted,
                                              ),
                                      keyName: 'workbench-track-mute-${track.id}',
                                      enabled: true,
                                    ),
                                    _flag(
                                      'S',
                                      track.solo,
                                      track.locked
                                          ? () => s.professional.status(
                                                'FIELD_LOCKED',
                                              )
                                          : () => s.professional.setTrackMuteSolo(
                                                track.id,
                                                solo: !track.solo,
                                              ),
                                      keyName: 'workbench-track-solo-${track.id}',
                                      enabled: true,
                                    ),
                                    _flag(
                                      'L',
                                      track.locked,
                                      () => s.setTrack(
                                        track.id,
                                        locked: !track.locked,
                                      ),
                                      keyName: 'workbench-track-lock-${track.id}',
                                    ),
                                    Tooltip(
                                      message: c51.proSyncLockTooltip,
                                      child: _flag(
                                        'SL',
                                        track.syncLock,
                                        () => s.professional.setTrackSyncLock(
                                          track.id,
                                          syncLock: !track.syncLock,
                                        ),
                                        keyName:
                                            'workbench-track-synclock-${track.id}',
                                        enabled: true,
                                      ),
                                    ),
                                    _flag(
                                      'Eye',
                                      track.visible,
                                      () => s.setTrack(
                                        track.id,
                                        visible: !track.visible,
                                      ),
                                      keyName: 'workbench-track-vis-${track.id}',
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: ClipRect(
                            child: Stack(
                              children: [
                                if (track.visible)
                                  for (final clip in s.clips.where(
                                    (c) => c.trackId == track.id,
                                  ))
                                    Positioned(
                                      left:
                                          ((active == clip.id &&
                                                          dragSide != 'right'
                                                      ? dragTarget
                                                      : null) ??
                                                  clip.startUs) /
                                              1e6 *
                                              pps -
                                          s.scrollOffset,
                                      width: math.max(
                                        24,
                                        (active == clip.id &&
                                                    dragTarget != null &&
                                                    dragSide != 'move'
                                                ? (dragSide == 'left'
                                                      ? clip.endUs - dragTarget!
                                                      : dragTarget! -
                                                            clip.startUs)
                                                : clip.durationUs) /
                                            1e6 *
                                            pps,
                                      ),
                                      top: 2,
                                      bottom: 2,
                                      child: _clip(context, clip, track, pps),
                                    ),
                                if (track.visible)
                                  for (final cut in _cutPointsFor(track.id))
                                    Positioned(
                                      left: cut.us / 1e6 * pps - s.scrollOffset - 12,
                                      top: 20,
                                      child: GestureDetector(
                                        key: Key('pro-cut-point-${cut.id}'),
                                        onTap: () {
                                          s.closedItems.openCutTransition(cut.id);
                                          s.bumpClosedItems();
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Color(_palette.surfaceRaised),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            c51.proCutPoint,
                                            style: TextStyle(
                                              color: Color(_palette.textPrimary),
                                              fontSize: 10,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                Positioned(
                                  left:
                                      s.playheadUs / 1e6 * pps - s.scrollOffset,
                                  top: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 2,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                                if (guide != null)
                                  Positioned(
                                    left: guide!,
                                    top: 0,
                                    bottom: 0,
                                    child: Container(
                                      key: const Key('timeline-snap-guide'),
                                      width: 2,
                                      color: Color(EditingBayPalette.of(context).focusRing),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          if (s.keyframesExpanded)
            for (final row
                in keyframeRowsByTrack[track.id]?.rows ??
                    const <RegisteredKeyframeRow>[])
              _registeredKeyframeRow(context, track, row, pps),
        ],
      ];
      Widget wrapPinchSurface(Widget child) {
        return Listener(
          key: const Key('pro-timeline-pinch-surface'),
          behavior: HitTestBehavior.translucent,
          onPointerDown: (e) {
            _canvasPointers[e.pointer] = e.localPosition;
            widget.touchGestureCoordinator?.pointerDown(e.pointer);
            if (_canvasPointers.length >= 2 && !_isTwoFingerSameClipEdge()) {
              if (active != null) {
                _cancelDrag();
              }
              final pts = _canvasPointers.values.take(2).toList(growable: false);
              final dist = (pts[1] - pts[0]).distance;
              final midCanvasX =
                  (((pts[0].dx + pts[1].dx) / 2) - headerWidth).clamp(
                    0.0,
                    canvasWidth,
                  );
              _pinchActive = true;
              _pinchLockedUntilAllUp = true;
              _pinchStartDistance = math.max(1.0, dist);
              _pinchBaseZoom = s.zoom;
              _pinchAnchorTimeSec = (midCanvasX + s.scrollOffset) / pps;
            }
          },
          onPointerMove: (e) {
            if (_canvasPointers.containsKey(e.pointer)) {
              _canvasPointers[e.pointer] = e.localPosition;
            }
            if (_pinchActive && _canvasPointers.length >= 2) {
              final pts = _canvasPointers.values.take(2).toList(growable: false);
              final currentDist = (pts[1] - pts[0]).distance;
              final midCanvasX =
                  (((pts[0].dx + pts[1].dx) / 2) - headerWidth).clamp(
                    0.0,
                    canvasWidth,
                  );
              if (currentDist > 1.0 && _pinchStartDistance > 1.0) {
                final scale = currentDist / _pinchStartDistance;
                widget.touchGestureCoordinator?.pinchScaleUpdate(scale);
                _applyAnchoredZoom(
                  nextZoom: _pinchBaseZoom * scale,
                  anchorCanvasX: midCanvasX,
                  canvasWidth: canvasWidth,
                  anchorTimeSec: _pinchAnchorTimeSec,
                );
              }
            }
          },
          onPointerUp: (e) {
            _canvasPointers.remove(e.pointer);
            _edgePointerClipIds.remove(e.pointer);
            widget.touchGestureCoordinator?.pointerUp(e.pointer);
            if (_canvasPointers.length < 2) {
              _pinchActive = false;
            }
            if (_canvasPointers.isEmpty) {
              _pinchLockedUntilAllUp = false;
            }
          },
          onPointerCancel: (e) {
            _canvasPointers.remove(e.pointer);
            _edgePointerClipIds.remove(e.pointer);
            widget.touchGestureCoordinator?.pointerCancel(e.pointer);
            if (_canvasPointers.length < 2) {
              _pinchActive = false;
            }
            if (_canvasPointers.isEmpty) {
              _pinchLockedUntilAllUp = false;
            }
          },
          onPointerSignal: (event) {
            if (event is PointerScaleEvent) {
              if (active != null) {
                _cancelDrag();
              }
              final anchorCanvasX =
                  (event.localPosition.dx - headerWidth).clamp(
                    0.0,
                    canvasWidth,
                  );
              final anchorTimeSec = (anchorCanvasX + s.scrollOffset) / pps;
              _applyAnchoredZoom(
                nextZoom: s.zoom * event.scale,
                anchorCanvasX: anchorCanvasX,
                canvasWidth: canvasWidth,
                anchorTimeSec: anchorTimeSec,
              );
            }
          },
          child: child,
        );
      }
      if (box.maxHeight < 96) {
        return SingleChildScrollView(
          key: const Key('pro-timeline-editor'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              toolbar,
              ruler,
              if (s.editMessage != null) Text(s.editMessage!, maxLines: 1),
              wrapPinchSurface(Column(mainAxisSize: MainAxisSize.min, children: trackRows)),
            ],
          ),
        );
      }
      return Column(
        key: const Key('pro-timeline-editor'),
        children: [
          toolbar,
          ruler,
          if (s.editMessage != null) Text(s.editMessage!, maxLines: 1),
          Expanded(child: wrapPinchSurface(ListView(children: trackRows))),
        ],
      );
    },
  );


  Widget _keyframeShape(AdmittedKeyframeChannel channel, {double size = 14}) {
    final color = Color(MotionLanguageLegend.colorForChannel(channel));
    final shape = MotionLanguageLegend.shapeForChannel(channel);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _KeyframeShapePainter(shape: shape, color: color),
      ),
    );
  }

  Widget _registeredKeyframeRow(
    BuildContext context,
    WorkbenchTrack track,
    RegisteredKeyframeRow row,
    double pps,
  ) {
    final c51 = CaptionBatchProTimelineStrings.of(context);
    final localizedRowLabel = registeredKeyframeRowLabel(
      row,
      locale: c51.locale,
    );
    final shapeName = MotionLanguageLegend.shapeForChannel(row.channel);
    double xOf(RegisteredKeyframePoint p) =>
        p.timelineUs / 1e6 * pps - s.scrollOffset;
    void jumpTo(RegisteredKeyframePoint p) {
      s.scrubTo(p.timelineUs);
      s.selectClip(p.clipId);
    }

    return SizedBox(
      key: Key('pro-keyframe-row-${track.id}-${row.fieldId}'),
      height: 48.0,
      child: Row(
        children: [
          SizedBox(
            width: headerWidth,
            height: 48,
            child: Semantics(
              button: true,
              label: localizedRowLabel,
              child: InkWell(
                key: Key('pro-keyframe-row-head-${track.id}-${row.fieldId}'),
                onTap: () {
                  final clipId = row.firstClipId;
                  if (clipId != null) s.selectClip(clipId);
                  final motionId = row.motionPropertyId;
                  if (row.source == RegisteredKeyframeSource.motionCurve &&
                      motionId != null) {
                    s.professional.selectMotionProperty(motionId);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.only(left: 16, right: 4),
                  child: Row(
                    children: [
                      _keyframeShape(row.channel, size: 12),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          localizedRowLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ClipRect(
              child: LayoutBuilder(
                builder: (context, lane) {
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) {
                      if (row.points.isEmpty) return;
                      RegisteredKeyframePoint? best;
                      var bestDist = double.infinity;
                      for (final p in row.points) {
                        final dist = (xOf(p) - d.localPosition.dx).abs();
                        if (dist < bestDist) {
                          bestDist = dist;
                          best = p;
                        }
                      }
                      if (best != null) jumpTo(best);
                    },
                    child: Stack(
                      children: [
                        for (var i = 0; i < row.points.length; i++)
                          Positioned(
                            left: xOf(row.points[i]) - 24,
                            top: 0,
                            width: 48,
                            height: 48,
                            child: IgnorePointer(
                              child: Tooltip(
                                message: c51.proKeyframeTooltip(
                                  rowLabel: localizedRowLabel,
                                  timeSeconds: (row.points[i].timelineUs / 1e6).toStringAsFixed(3),
                                  valueSummary: row.points[i].valueSummary,
                                  interpolation: row.points[i].interpolation,
                                  shapeName: shapeName,
                                ),
                                child: Semantics(
                                  button: true,
                                  label: c51.proKeyframeSemantics(
                                    rowLabel: localizedRowLabel,
                                    timeSeconds: (row.points[i].timelineUs / 1e6).toStringAsFixed(3),
                                    valueSummary: row.points[i].valueSummary,
                                    shapeName: shapeName,
                                  ),
                                  child: SizedBox(
                                    key: Key(
                                      'pro-keyframe-point-${track.id}-${row.fieldId}-$i',
                                    ),
                                    width: 48,
                                    height: 48,
                                    child: Center(
                                      child: _keyframeShape(row.channel),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          left: s.playheadUs / 1e6 * pps - s.scrollOffset,
                          top: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Container(
                              width: 2,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<({String id, int us})> _cutPointsFor(String trackId) {
    final clips = [
      for (final c in s.clips)
        if (c.trackId == trackId) c,
    ]..sort((a, b) => a.startUs.compareTo(b.startUs));
    final cuts = <({String id, int us})>[];
    for (var i = 0; i < clips.length - 1; i++) {
      final left = clips[i];
      final right = clips[i + 1];
      if (right.startUs >= left.endUs - 1) {
        cuts.add((id: 'cut-${left.id}-${right.id}', us: left.endUs));
      }
    }
    return cuts;
  }

  Widget _flag(
    String label,
    bool selected,
    VoidCallback tap, {
    String? keyName,
    bool enabled = true,
  }) =>
      ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: kStudioMinTouchTargetSize,
          minHeight: kStudioMinTouchTargetSize,
        ),
        child: TextButton(
          key: keyName == null ? null : Key(keyName),
          onPressed: enabled ? tap : null,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      );

  Widget _clip(
    BuildContext context,
    WorkbenchClip c,
    WorkbenchTrack track,
    double pps,
  ) {
    final source = widget.mediaSources[c.assetId ?? c.id];
    final audio = c.trackId.startsWith('A');
    if (source == null ||
        (audio
            ? widget.waveformCache == null
            : widget.filmstripCache == null)) {
      return _clipContent(context, c, track, pps);
    }
    final spanUs = math.max(1, (c.durationUs * c.rate).round());
    final identity = [
      audio ? waveformKey(source) : source.assetId,
      source.sourceHash,
      source.uri,
      c.sourceInUs,
      spanUs,
      (c.durationUs / 1e6 * pps / 64).ceil().clamp(1, 64),
    ].join(':');
    final requestId = '${c.id}:$identity';
    final request = FilmstripRequest(
      source,
      frameCount: (c.durationUs / 1e6 * pps / 64).ceil().clamp(1, 64),
      sourceInUs: c.sourceInUs,
      sourceSpanUs: spanUs,
      requestId: requestId,
    );
    if (_slotIdentity[c.id] != identity) {
      final previous = _slotIdentity[c.id];
      if (previous != null) {
        _gate.cancel(c.id);
        final cache = widget.filmstripCache;
        if (cache is FilmstripCancelPort) {
          (cache as FilmstripCancelPort).cancelFilmstrip('${c.id}:$previous');
        }
      }
      _slotGeneration[c.id] = _gate.begin(c.id, identity);
      _slotIdentity[c.id] = identity;
      _acceptedFrames.remove(c.id);
    }
    final generation = _slotGeneration[c.id] ?? 0;
    final key = '$identity:$generation';
    if (_loads.length > 128) _loads.clear();
    final future = _loads.putIfAbsent(
      key,
      () async => audio
          ? (null, await widget.waveformCache!.read(source))
          : (await widget.filmstripCache!.read(request), null),
    );
    if (audio && widget.waveformCache is WaveformPeakProgressPort) {
      final progressPort = widget.waveformCache! as WaveformPeakProgressPort;
      final local = (s.playheadUs - c.startUs).clamp(0, c.durationUs);
      progressPort.hintPlayhead(
        sourceHash: source.sourceHash,
        sourceTimeUs: c.sourceInUs + (local * c.rate).round(),
      );
      final visStart = math.max(c.startUs, _visibleStartUs);
      final visEnd = math.min(c.endUs, _visibleEndUs);
      if (visEnd > visStart) {
        progressPort.hintVisibleRange(
          sourceHash: source.sourceHash,
          startUs: c.sourceInUs + ((visStart - c.startUs) * c.rate).round(),
          endUs: c.sourceInUs + ((visEnd - c.startUs) * c.rate).round(),
        );
      }
      _watchPartial();
    }
    final liveIds = {for (final clip in s.clips) clip.id};
    for (final slot in _slotIdentity.keys.toList()) {
      if (!liveIds.contains(slot)) {
        _gate.drop(slot);
        _slotIdentity.remove(slot);
        _acceptedFrames.remove(slot);
      }
    }
    return FutureBuilder<(List<Uint8List>?, WaveformPeaks?)>(
      key: ValueKey(key),
      future: future,
      builder: (context, snap) {
        List<Uint8List>? frames = snap.data?.$1;
        if (!audio) {
          if (snap.connectionState == ConnectionState.done &&
              !snap.hasError &&
              frames != null &&
              _gate.isCurrent(c.id, generation, identity)) {
            _acceptedFrames[c.id] = frames;
          }
          frames = _gate.isCurrent(c.id, generation, identity)
              ? _acceptedFrames[c.id]
              : null;
        }
        WaveformPeaks? peaks = snap.data?.$2;
        double? progress;
        if (audio &&
            peaks == null &&
            widget.waveformCache is WaveformPeakProgressPort) {
          final progressPort = widget.waveformCache! as WaveformPeakProgressPort;
          peaks = progressPort.peekPartial(source);
          progress = progressPort.progressOf(source);
        }
        return _clipContent(
          context,
          c,
          track,
          pps,
          frames: frames,
          cachedPeaks: peaks,
          waveformProgress: progress,
          cacheError: snap.hasError ? '${snap.error}' : null,
        );
      },
    );
  }

  Widget _clipContent(
    BuildContext context,
    WorkbenchClip c,
    WorkbenchTrack track,
    double pps, {
    List<Uint8List>? frames,
    WaveformPeaks? cachedPeaks,
    double? waveformProgress,
    String? cacheError,
  }) {
    final audio = c.trackId.startsWith('A');
    final source = widget.mediaSources[c.assetId ?? c.id];
    final spanUs = math.max(1, (c.durationUs * c.rate).round());
    AudioWaveformPeaks? peaks;
    if (cachedPeaks != null) {
      final level = cachedPeaks.levelForPixelsPerSecond(pps);
      final sliced = level.sliceAbsPeaks(
        sourceInUs: c.sourceInUs,
        sourceSpanUs: spanUs,
      );
      peaks = sliced.isEmpty ? null : AudioWaveformPeaks(sliced);
    } else {
      final injected = widget.audioPeaks[c.assetId ?? c.id];
      if (injected != null && source != null && source.durationUs > 0) {
        peaks = AudioWaveformPeaks(
          _sliceInjected(injected.values, source.durationUs, c.sourceInUs, spanUs),
        );
      } else {
        peaks = injected;
      }
    }
    return GestureDetector(
      onTap: () => s.selectClip(c.id),
      onSecondaryTapDown: (d) => _menu(context, c, d.globalPosition),
      child: DecoratedBox(
        key: Key('workbench-clip-${c.id}'),
        decoration: BoxDecoration(
          color: c.selected
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          border: s.isClipMediaOffline(c)
              ? Border.all(
                  color: Color(_palette.statusError),
                  width: 2,
                )
              : Border.all(color: Theme.of(context).colorScheme.outline),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: Opacity(
                opacity: .55,
                child: audio
                    ? peaks == null
                          ? Center(child: Text(CaptionBatchProTimelineStrings.of(context).proNoPcmWaveform))
                          : CustomPaint(
                              key: Key('waveform-${c.id}'),
                              painter: AudioWaveformPainter(
                                      palette: _palette,
                                peaks: peaks,
                                muted: c.muted || !s.trackAudible(track.id),
                                gainDb:
                                    track.gainDb +
                                    c.gainDb +
                                    s.previewValue(
                                      AdmittedKeyframeChannel.gain,
                                    ),
                              ),
                            )
                    : frames != null && frames.isNotEmpty
                    ? Row(
                        key: Key('real-filmstrip-${c.id}'),
                        children: [
                          for (final frame in frames)
                            Expanded(
                              child: Image.memory(
                                frame,
                                fit: BoxFit.cover,
                                gaplessPlayback: true,
                              ),
                            ),
                        ],
                      )
                    : CustomPaint(
                        key: Key('filmstrip-${c.id}'),
                        painter: FilmstripPainter(
                                      palette: _palette,
                          pixelsPerSecond: pps,
                          durationSeconds: c.durationUs / 1e6,
                        ),
                      ),
              ),
            ),
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerDown: (e) {
                  if (!s.professional.isRootCompoundClip(c.id)) return;
                  if (_pinchActive ||
                      _pinchLockedUntilAllUp ||
                      _canvasPointers.length >= 2) {
                    _clearCompoundTap();
                    return;
                  }
                  _compoundDownPos[e.pointer] = e.position;
                },
                onPointerCancel: (e) {
                  _compoundDownPos.remove(e.pointer);
                  _clearCompoundTap();
                },
                onPointerUp: (e) {
                  final down = _compoundDownPos.remove(e.pointer);
                  if (down == null || !s.professional.isRootCompoundClip(c.id)) {
                    return;
                  }
                  if (_pinchActive ||
                      _pinchLockedUntilAllUp ||
                      active != null ||
                      (e.position - down).distance > kTouchSlop) {
                    _clearCompoundTap();
                    return;
                  }
                  final prevId = _lastCompoundTapClipId;
                  final prevTime = _lastCompoundTapTime;
                  final prevPos = _lastCompoundTapPos;
                  final prevKind = _lastCompoundTapKind;
                  if (prevId == c.id &&
                      prevTime != null &&
                      prevPos != null &&
                      prevKind == e.kind &&
                      (e.timeStamp - prevTime) <= kDoubleTapTimeout &&
                      (e.position - prevPos).distance <= kDoubleTapSlop) {
                    _clearCompoundTap();
                    s.selectClip(c.id);
                    s.professional.enterNestedEditor(c.id);
                    return;
                  }
                  _lastCompoundTapClipId = c.id;
                  _lastCompoundTapTime = e.timeStamp;
                  _lastCompoundTapPos = e.position;
                  _lastCompoundTapKind = e.kind;
                },
                child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (_) {
                  _clearCompoundTap();
                  if (_pinchActive ||
                      _pinchLockedUntilAllUp ||
                      _canvasPointers.length >= 2) {
                    return;
                  }
                  setState(() {
                    active = c.id;
                    dragSide = 'move';
                    dragTarget = null;
                    delta = 0;
                  });
                },
                onHorizontalDragUpdate: (d) {
                  if (_pinchActive ||
                      _pinchLockedUntilAllUp ||
                      _canvasPointers.length >= 2) {
                    if (active != null) _cancelDrag();
                    return;
                  }
                  _drag(c, pps, d.delta.dx, 'move');
                },
                onHorizontalDragEnd: (_) {
                  if (_pinchActive || _pinchLockedUntilAllUp) {
                    _cancelDrag();
                    return;
                  }
                  _commit(c, pps, 'move');
                },
                onHorizontalDragCancel: _cancelDrag,
                child: Center(
                  child: Text(
                    '${s.appliedPrefabs.where((a) => a.clipId == c.id).isNotEmpty ? '◆ ' : ''}${c.label} ${(c.durationUs / 1e6).toStringAsFixed(2)}s ${c.rate}x${c.muted ? CaptionBatchProTimelineStrings.of(context).proClipMutedSuffix : ""}\n${active == c.id
                        ? "Δ ${(delta / pps).toStringAsFixed(3)}s"
                        : audio
                        ? (peaks == null
                              ? (waveformProgress == null
                                    ? ""
                                    : CaptionBatchProTimelineStrings.of(context).proWaveformProgress((waveformProgress * 100).round()))
                              : "")
                        : frames != null && frames.isNotEmpty
                        ? CaptionBatchProTimelineStrings.of(context).proDecodedFrames
                        : CaptionBatchProTimelineStrings.of(context).proReferenceTiles}${cacheError == null ? '' : ' $cacheError'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              ),
            ),
            if (s.isClipMediaOffline(c))
              Positioned(
                left: 10,
                top: 2,
                child: IgnorePointer(
                  child: Container(
                    key: Key('clip-offline-${c.id}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: Color(_palette.statusError),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      CaptionBatchProTimelineStrings.of(context).proOfflineBadge,
                      style: TextStyle(
                        color: Color(_palette.canvas),
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: _handle(c, pps, 'left'),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: _handle(c, pps, 'right'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _handle(WorkbenchClip c, double pps, String side) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final extent = compact ? 48.0 : 8.0;
    return MouseRegion(
    cursor: SystemMouseCursors.resizeColumn,
    child: Listener(
      onPointerDown: (e) {
        _edgePointers.add(e.pointer);
        _edgePointerClipIds[e.pointer] = c.id;
        if (_edgePointers.length >= 2 && active == c.id && dragSide != 'move') {
          edgeDragCanceled = true;
          _cancelDrag();
        }
      },
      onPointerUp: (e) {
        _edgePointers.remove(e.pointer);
        _edgePointerClipIds.remove(e.pointer);
      },
      onPointerCancel: (e) {
        _edgePointers.remove(e.pointer);
        _edgePointerClipIds.remove(e.pointer);
      },
      child: GestureDetector(
      key: Key('trim-$side-${c.id}'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => setState(() {
        edgeDragCanceled = false;
        active = c.id;
        dragSide = side;
        dragTarget = null;
        delta = 0;
      }),
      onHorizontalDragUpdate: (d) => _drag(c, pps, d.delta.dx, side),
      onHorizontalDragEnd: (_) => _commit(c, pps, side),
      onHorizontalDragCancel: _cancelDrag,
      onLongPressStart: (_) {
        edgeDragCanceled = true;
        _cancelDrag();
      },
      child: SizedBox(width: extent, height: compact ? 48 : 70),
    ),
    ),
  );
  }
  void _drag(WorkbenchClip c, double pps, double dx, String side) {
    setState(() {
      dragSide = side;
      delta += dx;
      final raw =
          (side == 'right' ? c.endUs : c.startUs) + (delta / pps * 1e6).round();
      final snapped = s.snapPosition(
        c.id,
        raw,
        toleranceUs: (8 / pps * 1e6).round(),
      );
      final minStart = math.max(0, c.startUs - (c.sourceInUs / c.rate).floor());
      dragTarget = side == 'left'
          ? snapped.clamp(minStart, c.endUs - 1)
          : side == 'right'
          ? math.max(c.startUs + 1, snapped)
          : math.max(0, snapped);
      guide = s.snapping && snapped != raw
          ? snapped / 1e6 * pps - s.scrollOffset
          : null;
    });
  }

  void _commit(WorkbenchClip c, double pps, String side) {
    if (edgeDragCanceled) {
      _cancelDrag();
      edgeDragCanceled = false;
      return;
    }
    final raw =
        (side == 'right' ? c.endUs : c.startUs) + (delta / pps * 1e6).round();
    final target = s.snapPosition(
      c.id,
      raw,
      toleranceUs: (8 / pps * 1e6).round(),
    );
    final bounded = dragTarget ?? target;
    final origin = side == 'right' ? c.endUs : c.startUs;
    final handled = side != 'move' &&
        s.professional.commitProfessionalEdgeDrag(
          clipId: c.id,
          side: side,
          deltaUs: bounded - origin,
        );
    if (side == 'move' && s.autoCloseMoveEnabled) {
      s.professional.commitProfessionalAutoCloseMove(c.id, bounded);
    } else if (!handled) {
      if (side == 'right') {
        s.editClip(c.id, endUs: bounded);
      } else {
        s.editClip(c.id, startUs: bounded, trimLeft: side == 'left');
      }
    }
    setState(() {
      active = null;
      dragTarget = null;
      delta = 0;
      guide = null;
    });
  }

  void _cancelDrag() => setState(() {
    active = null;
    dragTarget = null;
    delta = 0;
    guide = null;
  });

  Future<void> _menu(BuildContext context, WorkbenchClip c, Offset pos) async {
    s.selectClip(c.id);
    final c51 = CaptionBatchProTimelineStrings.of(context);
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: [
        for (final actionId in ProTimelineClipMenuAction.all)
          PopupMenuItem<String>(
            value: actionId,
            child: Text(c51.proClipMenuLabel(actionId)),
          ),
      ],
    );
    switch (action) {
      case ProTimelineClipMenuAction.gainUp3Db:
        s.setClipGain(c.id, (c.gainDb + 3).clamp(-60, 12));
      case ProTimelineClipMenuAction.gainDown3Db:
        s.setClipGain(c.id, (c.gainDb - 3).clamp(-60, 12));
      case ProTimelineClipMenuAction.split:
        s.splitAtPlayhead();
      case ProTimelineClipMenuAction.duplicate:
        s.duplicateSelected();
      case ProTimelineClipMenuAction.mute:
        s.toggleMuteSelected();
      case ProTimelineClipMenuAction.liftDelete:
        s.deleteSelected();
      case ProTimelineClipMenuAction.extractDelete:
        s.extractSelected();
    }
  }
}

class ProRulerPainter extends CustomPainter {
  const ProRulerPainter({
    required this.pixelsPerSecond,
    required this.offset,
    required this.playheadUs,
    required this.markers,
      this.palette,
  });
  final EditingBayPalette? palette;
  final double pixelsPerSecond, offset;
  final int playheadUs;
  final List<int> markers;
  @override
  void paint(Canvas canvas, Size size) {
    final resolvedPalette = palette ?? EditingBayPalette.resolve(skinMode: EditingBaySkinMode.darkPro, accentPreset: EditingBayAccentPreset.iceBlue);
    final step = pixelsPerSecond > 120
        ? 0.1
        : pixelsPerSecond > 40
        ? 0.5
        : 1.0;
    final first = (offset / pixelsPerSecond / step).floor();
    for (
      var i = first;
      i < (offset + size.width) / pixelsPerSecond / step;
      i++
    ) {
      final x = i * step * pixelsPerSecond - offset;
      canvas.drawLine(
        Offset(x, 24),
        Offset(x, i % 5 == 0 ? 4 : 16),
        Paint()..color = Color(resolvedPalette.hairline),
      );
      if (i % 5 == 0) {
        final text = TextPainter(
          text: TextSpan(
            text: '${(i * step).toStringAsFixed(1)}s',
            style: TextStyle(fontSize: 10, color: Color(resolvedPalette.textSecondary)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        text.paint(canvas, Offset(x + 2, 0));
      }
    }
    for (final us in [playheadUs, ...markers]) {
      final x = us / 1e6 * pixelsPerSecond - offset;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, 24),
        Paint()
          ..color = Color(resolvedPalette.statusWarn)
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant ProRulerPainter old) => true;
}


class _KeyframeShapePainter extends CustomPainter {
  const _KeyframeShapePainter({required this.shape, required this.color});
  final String shape;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width, h = size.height;
    final path = Path();
    switch (shape) {
      case 'diamond':
        path
          ..moveTo(w / 2, 0)
          ..lineTo(w, h / 2)
          ..lineTo(w / 2, h)
          ..lineTo(0, h / 2)
          ..close();
      case 'triangle':
        path
          ..moveTo(w / 2, 0)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
      default:
        path.addRect(Rect.fromLTWH(0, 0, w, h));
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _KeyframeShapePainter old) =>
      old.shape != shape || old.color != color;
}
