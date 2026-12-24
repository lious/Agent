/// Web-safe timeline. PCM peaks are measured, not invented from clip names.
library;

import 'dart:typed_data';

import 'package:studio_media_cache/studio_media_cache.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'workbench_session.dart';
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

class FilmstripPainter extends CustomPainter {
  const FilmstripPainter({
    required this.pixelsPerSecond,
    required this.durationSeconds,
  });
  final double pixelsPerSecond, durationSeconds;
  int get frameCount =>
      (durationSeconds * pixelsPerSecond / 48).ceil().clamp(1, 512);
  @override
  void paint(Canvas canvas, Size size) {
    final n = frameCount;
    for (var i = 0; i < n; i++) {
      final x = i * size.width / n;
      final rect = Rect.fromLTWH(x + 1, 0, size.width / n - 2, size.height);
      canvas.drawRect(
        rect,
        Paint()
          ..color = Color.lerp(
            const Color(EditingBayTokens.surface),
            const Color(EditingBayTokens.surfaceRaised),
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
          ..color = const Color(EditingBayTokens.hairline)
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant FilmstripPainter old) =>
      old.pixelsPerSecond != pixelsPerSecond ||
      old.durationSeconds != durationSeconds;
}

class AudioWaveformPainter extends CustomPainter {
  const AudioWaveformPainter({
    required this.peaks,
    this.muted = false,
    this.gainDb = 0,
  });
  final AudioWaveformPeaks peaks;
  final bool muted;
  final double gainDb;
  @override
  void paint(Canvas canvas, Size size) {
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
      final h = peak.clamp(0, 1) * size.height;
      canvas.drawLine(
        Offset(i * size.width / bars, (size.height - h) / 2),
        Offset(i * size.width / bars, (size.height + h) / 2),
        Paint()
          ..strokeWidth = 2
          ..color = muted
              ? const Color(EditingBayTokens.disabled)
              : peak >= .98
              ? const Color(EditingBayTokens.statusError)
              : const Color(EditingBayTokens.statusOk),
      );
    }
  }

  @override
  bool shouldRepaint(covariant AudioWaveformPainter old) =>
      old.peaks != peaks || old.muted != muted || old.gainDb != gainDb;
}

class ProTimelineEditor extends StatefulWidget {
  const ProTimelineEditor({
    super.key,
    required this.session,
    this.audioPeaks = const {},
    this.mediaSources = const {},
    this.filmstripCache,
    this.waveformCache,
  });
  final DesktopWorkbenchSession session;

  /// Inject PCM-derived peaks by source asset/clip id. No fake media decoding.
  final Map<String, AudioWaveformPeaks> audioPeaks;
  final Map<String, MediaCacheSource> mediaSources;
  final FilmstripCachePort? filmstripCache;
  final WaveformPeakCachePort? waveformCache;
  @override
  State<ProTimelineEditor> createState() => _ProTimelineEditorState();
}

class _ProTimelineEditorState extends State<ProTimelineEditor> {
  DesktopWorkbenchSession get s => widget.session;
  double? guide;
  String dragSide = "move";
  int? dragTarget;
  double delta = 0;
  String? active;
  final _loads = <String, Future<(List<Uint8List>?, WaveformPeaks?)>>{};
  @override
  void didUpdateWidget(covariant ProTimelineEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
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
      int us(double x) => ((x + s.scrollOffset) / pps * 1e6).round().clamp(
        0,
        s.timelineDurationUs,
      );
      final toolbar = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton(
                  onPressed: s.splitAtPlayhead,
                  child: const Text('分割'),
                ),
                TextButton(
                  onPressed: s.deleteSelected,
                  child: const Text('提升删除'),
                ),
                TextButton(
                  onPressed: s.extractSelected,
                  child: const Text('提取删除'),
                ),
                TextButton(
                  onPressed: s.duplicateSelected,
                  child: const Text('复制片段'),
                ),
                for (final rate in [0.5, 1.0, 1.5, 2.0])
                  TextButton(
                    onPressed: () => s.rateStretchSelected(rate),
                    child: Text('${rate}x'),
                  ),
                TextButton(
                  onPressed: s.toggleSnapping,
                  child: Text('磁吸 ${s.snapping ? "ON" : "OFF"}'),
                ),
                TextButton(
                  onPressed: s.toggleMarker,
                  child: const Text('标记 M'),
                ),
                for (final kind in ['V', 'A', 'C', 'FX'])
                  TextButton(
                    onPressed: () => s.addTrack(kind),
                    child: Text('+$kind 轨'),
                  ),
                TextButton(onPressed: s.undo, child: const Text('撤销')),
                TextButton(onPressed: s.redo, child: const Text('重做')),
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
      final trackRows = <Widget>[
        for (final track in s.tracks)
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
                                            color: const Color(EditingBayTokens.surfaceRaised),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            '切点',
                                            style: TextStyle(
                                              color: Color(EditingBayTokens.textPrimary),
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
                                      color: const Color(EditingBayTokens.focusRing),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
      ];
      if (box.maxHeight < 96) {
        return SingleChildScrollView(
          key: const Key('pro-timeline-editor'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              toolbar,
              ruler,
              if (s.editMessage != null) Text(s.editMessage!, maxLines: 1),
              ...trackRows,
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
          Expanded(child: ListView(children: trackRows)),
        ],
      );
    },
  );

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
    final request = FilmstripRequest(
      source,
      frameCount: (c.durationUs / 1e6 * pps / 64).ceil().clamp(1, 64),
    );
    final key = '${audio ? waveformKey(source) : request.key}:${source.uri}';
    if (_loads.length > 128) _loads.clear();
    final future = _loads.putIfAbsent(
      key,
      () async => audio
          ? (null, await widget.waveformCache!.read(source))
          : (await widget.filmstripCache!.read(request), null),
    );
    return FutureBuilder<(List<Uint8List>?, WaveformPeaks?)>(
      key: ValueKey(key),
      future: future,
      builder: (context, snap) => _clipContent(
        context,
        c,
        track,
        pps,
        frames: snap.data?.$1,
        cachedPeaks: snap.data?.$2,
        cacheError: snap.hasError ? '${snap.error}' : null,
      ),
    );
  }

  Widget _clipContent(
    BuildContext context,
    WorkbenchClip c,
    WorkbenchTrack track,
    double pps, {
    List<Uint8List>? frames,
    WaveformPeaks? cachedPeaks,
    String? cacheError,
  }) {
    final audio = c.trackId.startsWith('A');
    final peaks = cachedPeaks == null
        ? widget.audioPeaks[c.assetId ?? c.id]
        : AudioWaveformPeaks([
            for (var i = 0; i < cachedPeaks.minimum.length; i++)
              math.max(
                cachedPeaks.minimum[i].abs(),
                cachedPeaks.maximum[i].abs(),
              ),
          ]);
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
                  color: const Color(EditingBayTokens.statusError),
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
                          ? const Center(child: Text('未生成 PCM 波形'))
                          : CustomPaint(
                              key: Key('waveform-${c.id}'),
                              painter: AudioWaveformPainter(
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
                          pixelsPerSecond: pps,
                          durationSeconds: c.durationUs / 1e6,
                        ),
                      ),
              ),
            ),
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onHorizontalDragStart: (_) => setState(() {
                  active = c.id;
                  dragSide = 'move';
                  dragTarget = null;
                  delta = 0;
                }),
                onHorizontalDragUpdate: (d) =>
                    _drag(c, pps, d.delta.dx, 'move'),
                onHorizontalDragEnd: (_) => _commit(c, pps, 'move'),
                onHorizontalDragCancel: _cancelDrag,
                child: Center(
                  child: Text(
                    '${s.appliedPrefabs.where((a) => a.clipId == c.id).isNotEmpty ? '◆ ' : ''}${c.label} ${(c.durationUs / 1e6).toStringAsFixed(2)}s ${c.rate}x${c.muted ? " 静音" : ""}\n${active == c.id
                        ? "Δ ${(delta / pps).toStringAsFixed(3)}s"
                        : audio
                        ? ""
                        : frames != null && frames.isNotEmpty
                        ? "真实抽取帧"
                        : "参考帧瓦片（非解码帧）"}${cacheError == null ? '' : ' $cacheError'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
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
                      color: const Color(EditingBayTokens.statusError),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text(
                      '离线',
                      style: TextStyle(
                        color: Color(EditingBayTokens.canvas),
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

  Widget _handle(WorkbenchClip c, double pps, String side) => MouseRegion(
    cursor: SystemMouseCursors.resizeColumn,
    child: GestureDetector(
      key: Key('trim-$side-${c.id}'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) => setState(() {
        active = c.id;
        dragSide = side;
        dragTarget = null;
        delta = 0;
      }),
      onHorizontalDragUpdate: (d) => _drag(c, pps, d.delta.dx, side),
      onHorizontalDragEnd: (_) => _commit(c, pps, side),
      onHorizontalDragCancel: _cancelDrag,
      child: const SizedBox(width: 8, height: 70),
    ),
  );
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
    final raw =
        (side == 'right' ? c.endUs : c.startUs) + (delta / pps * 1e6).round();
    final target = s.snapPosition(
      c.id,
      raw,
      toleranceUs: (8 / pps * 1e6).round(),
    );
    final bounded = dragTarget ?? target;
    if (side == 'right') {
      s.editClip(c.id, endUs: bounded);
    } else {
      s.editClip(c.id, startUs: bounded, trimLeft: side == 'left');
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
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, pos.dx, pos.dy),
      items: [
        for (final label in [
          '分割',
          '复制',
          '静音',
          '提升删除',
          '提取删除',
          '增益 +3 dB',
          '增益 -3 dB',
        ])
          PopupMenuItem(value: label, child: Text(label)),
      ],
    );
    switch (action) {
      case '增益 +3 dB':
        s.setClipGain(c.id, (c.gainDb + 3).clamp(-60, 12));
      case '增益 -3 dB':
        s.setClipGain(c.id, (c.gainDb - 3).clamp(-60, 12));
      case '分割':
        s.splitAtPlayhead();
      case '复制':
        s.duplicateSelected();
      case '静音':
        s.toggleMuteSelected();
      case '提升删除':
        s.deleteSelected();
      case '提取删除':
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
  });
  final double pixelsPerSecond, offset;
  final int playheadUs;
  final List<int> markers;
  @override
  void paint(Canvas canvas, Size size) {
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
        Paint()..color = const Color(EditingBayTokens.hairline),
      );
      if (i % 5 == 0) {
        final text = TextPainter(
          text: TextSpan(
            text: '${(i * step).toStringAsFixed(1)}s',
            style: const TextStyle(fontSize: 10, color: Color(EditingBayTokens.textSecondary)),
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
          ..color = const Color(EditingBayTokens.statusWarn)
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant ProRulerPainter old) => true;
}
