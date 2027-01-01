import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;

import 'professional_nle_adapter.dart';
import 'professional_workbench_controller.dart';
import 'nested_compound_editor_i18n.dart';
import 'nested_inner_timeline_i18n.dart';
import 'workbench_editing_bay_theme.dart';
import 'workbench_locale.dart';
import 'workbench_session.dart';

final class _InnerTrackModel {
  const _InnerTrackModel({
    required this.id,
    required this.name,
    required this.kind,
    required this.order,
    required this.locked,
    required this.clips,
  });

  final String id;
  final String name;
  final String kind;
  final int order;
  final bool locked;
  final List<_InnerClipModel> clips;
}

final class _InnerClipModel {
  const _InnerClipModel({
    required this.id,
    required this.trackId,
    required this.name,
    required this.enabled,
    required this.isCompound,
    required this.start,
    required this.duration,
  });

  final String id;
  final String trackId;
  final String name;
  final bool enabled;
  final bool isCompound;
  final doc.Q start;
  final doc.Q duration;

  doc.Q get end => start + duration;
}

final class _SnapCandidate {
  const _SnapCandidate({required this.time, required this.isPlayhead});
  final doc.Q time;
  final bool isPlayhead;
}

/// Connects the inner timeline to precise controls rendered below the clip list.
/// Both views share one timeline state, including zoom, snapping and drags.
final class NestedInnerTimelineLink {
  _NestedInnerTimelineState? _timeline;
  _NestedInnerPrecisePanelState? _panel;

  void _refreshPanel() {
    final panel = _panel;
    if (panel != null && panel.mounted) panel._refresh();
  }
}

/// Renders the selected clip's precise controls after the existing clip list,
/// so selecting a clip never moves the list beneath the pointer.
class NestedInnerPrecisePanel extends StatefulWidget {
  const NestedInnerPrecisePanel({super.key, required this.link});

  final NestedInnerTimelineLink link;

  @override
  State<NestedInnerPrecisePanel> createState() =>
      _NestedInnerPrecisePanelState();
}

class _NestedInnerPrecisePanelState extends State<NestedInnerPrecisePanel> {
  @override
  void initState() {
    super.initState();
    widget.link._panel = this;
  }

  @override
  void didUpdateWidget(covariant NestedInnerPrecisePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.link != widget.link) {
      if (identical(oldWidget.link._panel, this)) {
        oldWidget.link._panel = null;
      }
      widget.link._panel = this;
    }
  }

  @override
  void dispose() {
    if (identical(widget.link._panel, this)) widget.link._panel = null;
    super.dispose();
  }

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final timeline = widget.link._timeline;
    if (timeline == null) return const SizedBox.shrink();
    return timeline._buildDetachedPrecisePanel(context);
  }
}

/// PEC ②-c2-b1 dedicated multi-track inner timeline canvas, toolbar, and
/// precise editing controls mounted inside [NestedCompoundEditorView].
class NestedInnerTimeline extends StatefulWidget {
  const NestedInnerTimeline({
    super.key,
    required this.session,
    required this.touch,
    this.preciseLink,
  });

  final DesktopWorkbenchSession session;
  final bool touch;
  final NestedInnerTimelineLink? preciseLink;

  @override
  State<NestedInnerTimeline> createState() => _NestedInnerTimelineState();
}

class _NestedInnerTimelineState extends State<NestedInnerTimeline> {
  static const List<int> _zoomLevels = [1, 2, 4];
  static const double _trackLabelWidth = 72.0;
  static const double _trackRowHeight = 56.0;
  static const double _minTouch = 48.0;

  int _zoomIndex = 0;
  bool _snapEnabled = true;

  // Passive pointer tracking for double-tap (without onDoubleTap delay) and drag anchor.
  final Set<int> _activePointers = <int>{};
  Offset? _pointerDownGlobalPos;
  String? _lastTapClipId;
  Duration? _lastTapTimestamp;
  Offset? _lastTapGlobalPos;

  // Active drag preview state.
  String? _dragClipId;
  doc.NestedStructuralEditKind? _dragKind;
  String? _dragStartDoc;
  List<String> _dragStartPathIds = const [];
  doc.Q? _dragOrigStart;
  doc.Q? _dragOrigEnd;
  double _dragTimelineWidth = 1.0;
  doc.Q _dragSeqDur = doc.Q.of(1);
  double _dragAnchorGlobalX = 0.0;
  bool _dragCancelled = false;

  doc.Q? _dragPreviewStart;
  doc.Q? _dragPreviewEnd;
  doc.Q? _dragPreviewTargetTime;
  bool _dragPreviewValid = true;
  String? _dragPreviewErrorCode;
  doc.Q? _snapGuideTime;

  // Precise input controllers and initial-value guards.
  final TextEditingController _startCtrl = TextEditingController();
  final TextEditingController _inCtrl = TextEditingController();
  final TextEditingController _outCtrl = TextEditingController();
  String _initialStartText = '';
  String _initialInText = '';
  String _initialOutText = '';
  String? _syncedClipId;
  doc.Q? _syncedClipStart;
  doc.Q? _syncedClipEnd;

  ProfessionalWorkbenchController get _pro => widget.session.professional;

  @override
  void initState() {
    super.initState();
    widget.preciseLink?._timeline = this;
    _pro.nestedEditorState.cancelActiveInnerTimelineEdit =
        _handleCancelActiveEdit;
  }

  @override
  void didUpdateWidget(covariant NestedInnerTimeline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.preciseLink != widget.preciseLink) {
      if (identical(oldWidget.preciseLink?._timeline, this)) {
        oldWidget.preciseLink?._timeline = null;
      }
      widget.preciseLink?._timeline = this;
    }
    if (oldWidget.session != widget.session) {
      final oldSt = oldWidget.session.professional.nestedEditorState;
      if (identical(
        oldSt.cancelActiveInnerTimelineEdit,
        _handleCancelActiveEdit,
      )) {
        oldSt.cancelActiveInnerTimelineEdit = null;
      }
      _pro.nestedEditorState.cancelActiveInnerTimelineEdit =
          _handleCancelActiveEdit;
    }
  }

  @override
  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    widget.preciseLink?._refreshPanel();
  }

  @override
  void dispose() {
    if (identical(widget.preciseLink?._timeline, this)) {
      widget.preciseLink?._timeline = null;
    }
    final st = _pro.nestedEditorState;
    if (identical(
      st.cancelActiveInnerTimelineEdit,
      _handleCancelActiveEdit,
    )) {
      st.cancelActiveInnerTimelineEdit = null;
    }
    _startCtrl.dispose();
    _inCtrl.dispose();
    _outCtrl.dispose();
    super.dispose();
  }

  bool _handleCancelActiveEdit() {
    if (_dragClipId != null && !_dragCancelled) {
      setState(() {
        _dragCancelled = true;
        _clearDragPreviewFields();
      });
      return true;
    }
    if (_syncedClipId != null &&
        (_startCtrl.text != _initialStartText ||
            _inCtrl.text != _initialInText ||
            _outCtrl.text != _initialOutText)) {
      setState(() {
        _startCtrl.text = _initialStartText;
        _inCtrl.text = _initialInText;
        _outCtrl.text = _initialOutText;
      });
      return true;
    }
    return false;
  }

  void _clearDragPreviewFields() {
    _dragPreviewStart = null;
    _dragPreviewEnd = null;
    _dragPreviewTargetTime = null;
    _dragPreviewValid = true;
    _dragPreviewErrorCode = null;
    _snapGuideTime = null;
  }

  void _clearAllDragState() {
    _dragClipId = null;
    _dragKind = null;
    _dragStartDoc = null;
    _dragStartPathIds = const [];
    _dragOrigStart = null;
    _dragOrigEnd = null;
    _dragCancelled = false;
    _clearDragPreviewFields();
  }

  void _clearDoubleTapMemory() {
    _lastTapClipId = null;
    _lastTapTimestamp = null;
    _lastTapGlobalPos = null;
  }

  double _qToDouble(doc.Q q) => q.n.toDouble() / q.d.toDouble();

  doc.Q _doubleToQ(double seconds) {
    final us = (seconds * 1000000.0).round();
    return doc.Q.of(us, 1000000);
  }

  String _formatInputSeconds(doc.Q q) {
    final s = _qToDouble(q);
    final str = s.toStringAsFixed(6);
    return str.replaceFirst(RegExp(r'.?0+$'), '');
  }

  void _syncPreciseInputsIfNeeded(_InnerClipModel? selected) {
    if (selected == null) {
      if (_syncedClipId != null) {
        _syncedClipId = null;
        _syncedClipStart = null;
        _syncedClipEnd = null;
        _initialStartText = '';
        _initialInText = '';
        _initialOutText = '';
        _startCtrl.clear();
        _inCtrl.clear();
        _outCtrl.clear();
      }
      return;
    }
    if (_syncedClipId == selected.id &&
        _syncedClipStart == selected.start &&
        _syncedClipEnd == selected.end) {
      return;
    }
    _syncedClipId = selected.id;
    _syncedClipStart = selected.start;
    _syncedClipEnd = selected.end;
    _initialStartText = _formatInputSeconds(selected.start);
    _initialInText = _formatInputSeconds(selected.start);
    _initialOutText = _formatInputSeconds(selected.end);
    _startCtrl.text = _initialStartText;
    _inCtrl.text = _initialInText;
    _outCtrl.text = _initialOutText;
  }

  ({
    String seqId,
    doc.Q seqDur,
    List<_InnerTrackModel> tracks,
    Map<String, dynamic> raw,
  })? _readCurrentSequence() {
    final st = _pro.nestedEditorState;
    if (!st.isActive) return null;
    final raw = _pro.nleDocument.toJson();
    final seqId = st.path.last.childSequenceId;
    Map<String, dynamic>? seq;
    for (final s in (raw['sequences'] as List? ?? const [])) {
      if (s is Map && s['id'] == seqId) {
        seq = Map<String, dynamic>.from(s);
        break;
      }
    }
    if (seq == null || seq['duration'] is! Map) return null;
    final seqDur = doc.Q.fromJson(
      Map<String, dynamic>.from(seq['duration'] as Map),
    );
    if (seqDur <= doc.Q.of(0)) return null;

    final tracks = <_InnerTrackModel>[];
    for (final t in (seq['tracks'] as List? ?? const [])) {
      if (t is! Map || t['id'] is! String) continue;
      final kind = (t['kind'] as String?) ?? 'video';
      final order = (t['order'] as num?)?.toInt() ?? 0;
      final name = (t['name'] as String?) ?? (t['id'] as String);
      final locked = t['locked'] == true;
      final clips = <_InnerClipModel>[];
      for (final item in (t['items'] as List? ?? const [])) {
        if (item is! Map || item['source'] == null || item['id'] is! String) {
          continue;
        }
        final tr = item['timelineRange'];
        if (tr is! Map || tr['start'] is! Map || tr['duration'] is! Map) {
          continue;
        }
        final start = doc.Q.fromJson(Map<String, dynamic>.from(tr['start']));
        final dur = doc.Q.fromJson(Map<String, dynamic>.from(tr['duration']));
        final src = item['source'];
        final isCompound = src is Map && src['kind'] == 'sequence';
        clips.add(
          _InnerClipModel(
            id: item['id'] as String,
            trackId: t['id'] as String,
            name: (item['name'] as String?) ?? (item['id'] as String),
            enabled: item['enabled'] != false,
            isCompound: isCompound,
            start: start,
            duration: dur,
          ),
        );
      }
      tracks.add(
        _InnerTrackModel(
          id: t['id'] as String,
          name: name,
          kind: kind,
          order: order,
          locked: locked,
          clips: clips,
        ),
      );
    }

    tracks.sort((a, b) {
      final aAudio = a.kind == 'audio';
      final bAudio = b.kind == 'audio';
      if (aAudio != bAudio) return aAudio ? 1 : -1;
      return aAudio ? a.order.compareTo(b.order) : b.order.compareTo(a.order);
    });

    return (seqId: seqId, seqDur: seqDur, tracks: tracks, raw: raw);
  }

  List<_SnapCandidate> _collectSnapCandidates({
    required Map<String, dynamic> raw,
    required String seqId,
    required doc.Q seqDur,
    required List<_InnerTrackModel> tracks,
    required String excludeClipId,
    required NestedEditorVisibleWindow? win,
    required doc.Q? localPlayhead,
  }) {
    final cands = <_SnapCandidate>[
      _SnapCandidate(time: doc.Q.of(0), isPlayhead: false),
      _SnapCandidate(time: seqDur, isPlayhead: false),
    ];
    if (win != null) {
      cands.add(_SnapCandidate(time: win.localStart, isPlayhead: false));
      cands.add(_SnapCandidate(time: win.localEnd, isPlayhead: false));
    }
    if (localPlayhead != null) {
      cands.add(_SnapCandidate(time: localPlayhead, isPlayhead: true));
    }
    for (final t in tracks) {
      for (final c in t.clips) {
        if (c.id == excludeClipId) continue;
        cands.add(_SnapCandidate(time: c.start, isPlayhead: false));
        cands.add(_SnapCandidate(time: c.end, isPlayhead: false));
      }
    }
    for (final m in (raw['markers'] as List? ?? const [])) {
      if (m is! Map || m['sequenceId'] != seqId) continue;
      final anchor = m['anchor'];
      if (anchor is Map && anchor['kind'] == 'absolute' && m['time'] is Map) {
        cands.add(
          _SnapCandidate(
            time: doc.Q.fromJson(Map<String, dynamic>.from(m['time'] as Map)),
            isPlayhead: false,
          ),
        );
      }
    }
    return cands;
  }

  doc.Q _frameAlignLocal(doc.Q localTime) {
    final rootQ = _pro.nestedEditorRootTimeForLocal(localTime);
    if (rootQ == null) return localTime;
    final fr = _pro.sequenceFrameRateQ;
    final alignedRoot = fr.frameTime(
      fr.frameIndex(rootQ, doc.Rounding.tiesToEven),
    );
    return _pro.nestedEditorLocalTimeForRoot(alignedRoot) ?? localTime;
  }

  void _startDrag({
    required _InnerClipModel clip,
    required doc.NestedStructuralEditKind kind,
    required DragStartDetails details,
    required double timelineWidth,
    required doc.Q seqDur,
  }) {
    _clearDoubleTapMemory();
    final st = _pro.nestedEditorState;
    if (!st.isActive) return;
    _pro.selectNestedEditorClip(clip.id);
    setState(() {
      _dragClipId = clip.id;
      _dragKind = kind;
      _dragStartDoc = _pro.nleDocument.canonicalJson;
      _dragStartPathIds = [for (final s in st.path) s.nestClipId];
      _dragOrigStart = clip.start;
      _dragOrigEnd = clip.end;
      _dragTimelineWidth = timelineWidth > 0 ? timelineWidth : 1.0;
      _dragSeqDur = seqDur;
      _dragAnchorGlobalX =
          _pointerDownGlobalPos?.dx ?? details.globalPosition.dx;
      _dragCancelled = false;
      _dragPreviewStart = clip.start;
      _dragPreviewEnd = clip.end;
      _dragPreviewTargetTime =
          kind == doc.NestedStructuralEditKind.trimOut ? clip.end : clip.start;
      _dragPreviewValid = true;
      _dragPreviewErrorCode = null;
      _snapGuideTime = null;
    });
    // The first accepted movement may only fire onHorizontalDragStart.
    // Reflect that movement immediately instead of waiting for another event.
    final seqData = _readCurrentSequence();
    if (seqData != null) {
      _updateDrag(
        details: DragUpdateDetails(globalPosition: details.globalPosition),
        raw: seqData.raw,
        seqId: seqData.seqId,
        tracks: seqData.tracks,
        win: _pro.nestedEditorVisibleWindow,
        localPlayhead: _pro.nestedEditorLocalTimeForRoot(
          doc.Q.of(widget.session.playheadUs, 1000000),
        ),
      );
    }
  }

  void _updateDrag({
    required DragUpdateDetails details,
    required Map<String, dynamic> raw,
    required String seqId,
    required List<_InnerTrackModel> tracks,
    required NestedEditorVisibleWindow? win,
    required doc.Q? localPlayhead,
  }) {
    if (_dragCancelled ||
        _dragClipId == null ||
        _dragKind == null ||
        _dragOrigStart == null ||
        _dragOrigEnd == null) {
      return;
    }
    final dx = details.globalPosition.dx - _dragAnchorGlobalX;
    final seqSec = _qToDouble(_dragSeqDur);
    final deltaSec = (dx / _dragTimelineWidth) * seqSec;
    final deltaQ = _doubleToQ(deltaSec);
    final origStart = _dragOrigStart!;
    final origEnd = _dragOrigEnd!;
    final origDur = origEnd - origStart;

    final rawTarget = switch (_dragKind!) {
      doc.NestedStructuralEditKind.move => origStart + deltaQ,
      doc.NestedStructuralEditKind.trimIn => origStart + deltaQ,
      doc.NestedStructuralEditKind.trimOut => origEnd + deltaQ,
      doc.NestedStructuralEditKind.split ||
      doc.NestedStructuralEditKind.delete ||
      doc.NestedStructuralEditKind.rippleDelete ||
      doc.NestedStructuralEditKind.duplicate => origStart,
    };

    final altHeld = HardwareKeyboard.instance.isAltPressed;
    doc.Q resolvedTarget;
    doc.Q? guideTime;

    if (_snapEnabled && !altHeld) {
      final thresholdPx = widget.touch ? 12.0 : 8.0;
      final pxPerSec = _dragTimelineWidth / seqSec;
      final cands = _collectSnapCandidates(
        raw: raw,
        seqId: seqId,
        seqDur: _dragSeqDur,
        tracks: tracks,
        excludeClipId: _dragClipId!,
        win: win,
        localPlayhead: localPlayhead,
      );

      double? bestDist;
      _SnapCandidate? bestCand;
      var bestIsStartEdge = true;

      void consider(_SnapCandidate cand, doc.Q testTime, bool isStartEdge) {
        final dist = (_qToDouble(testTime - cand.time)).abs() * pxPerSec;
        if (dist > thresholdPx) return;
        var better = false;
        if (bestDist == null) {
          better = true;
        } else if ((dist - bestDist!).abs() > 1e-6) {
          better = dist < bestDist!;
        } else if (cand.isPlayhead != bestCand!.isPlayhead) {
          better = cand.isPlayhead;
        } else if (cand.time != bestCand!.time) {
          better = cand.time < bestCand!.time;
        } else if (isStartEdge != bestIsStartEdge) {
          better = isStartEdge;
        }
        if (better) {
          bestDist = dist;
          bestCand = cand;
          bestIsStartEdge = isStartEdge;
        }
      }

      for (final cand in cands) {
        if (_dragKind == doc.NestedStructuralEditKind.move) {
          consider(cand, rawTarget, true);
          consider(cand, rawTarget + origDur, false);
        } else {
          consider(cand, rawTarget, true);
        }
      }

      if (bestCand != null) {
        guideTime = bestCand!.time;
        resolvedTarget =
            (_dragKind == doc.NestedStructuralEditKind.move && !bestIsStartEdge)
                ? bestCand!.time - origDur
                : bestCand!.time;
      } else {
        resolvedTarget = _frameAlignLocal(rawTarget);
      }
    } else {
      resolvedTarget = _frameAlignLocal(rawTarget);
    }

    final res = _pro.editNestedEditorStructure(
      NestedInnerEditRequest(
        clipId: _dragClipId!,
        kind: _dragKind!,
        time: resolvedTarget,
      ),
      dryRun: true,
    );

    final previewStart = res.ok && res.start != null
        ? res.start!
        : (_dragKind == doc.NestedStructuralEditKind.trimOut
            ? origStart
            : resolvedTarget);
    final previewEnd = res.ok && res.end != null
        ? res.end!
        : (_dragKind == doc.NestedStructuralEditKind.move
            ? resolvedTarget + origDur
            : (_dragKind == doc.NestedStructuralEditKind.trimIn
                ? origEnd
                : resolvedTarget));

    setState(() {
      _dragPreviewStart = previewStart;
      _dragPreviewEnd = previewEnd;
      _dragPreviewTargetTime = resolvedTarget;
      _dragPreviewValid = res.ok;
      _dragPreviewErrorCode = res.errorCode;
      _snapGuideTime = guideTime;
    });
  }

  void _endDrag() {
    if (_dragClipId == null || _dragKind == null) return;
    final cancelled = _dragCancelled;
    final clipId = _dragClipId!;
    final kind = _dragKind!;
    final startDoc = _dragStartDoc;
    final startPathIds = _dragStartPathIds;
    final targetTime = _dragPreviewTargetTime;

    setState(() {
      _clearAllDragState();
    });

    if (cancelled || targetTime == null) return;

    final st = _pro.nestedEditorState;
    final curPathIds = [for (final s in st.path) s.nestClipId];
    final pathSame =
        curPathIds.length == startPathIds.length &&
        [
          for (var i = 0; i < curPathIds.length; i++)
            curPathIds[i] == startPathIds[i],
        ].every((v) => v);
    if (_pro.nleDocument.canonicalJson != startDoc || !pathSame) {
      _pro.setInnerTimelineError('errStale');
      return;
    }

    _pro.editNestedEditorStructure(
      NestedInnerEditRequest(clipId: clipId, kind: kind, time: targetTime),
    );
  }

  void _cancelDrag() {
    if (_dragClipId == null) return;
    setState(() {
      _clearAllDragState();
    });
  }

  void _handleClipTapUp(_InnerClipModel clip, PointerUpEvent event) {
    final prevId = _lastTapClipId;
    final prevTime = _lastTapTimestamp;
    final prevPos = _lastTapGlobalPos;
    final isDouble =
        prevId == clip.id &&
        prevTime != null &&
        prevPos != null &&
        (event.timeStamp - prevTime) <= const Duration(milliseconds: 300) &&
        (event.position - prevPos).distance <= kTouchSlop;

    if (isDouble) {
      _clearDoubleTapMemory();
      if (clip.isCompound) {
        _pro.enterNestedEditor(clip.id);
      } else {
        _pro.selectNestedEditorClip(clip.id);
      }
      return;
    }

    _lastTapClipId = clip.id;
    _lastTapTimestamp = event.timeStamp;
    _lastTapGlobalPos = event.position;
    _pro.selectNestedEditorClip(clip.id);
  }

  void _nudgeSelected(int frameDelta) {
    final st = _pro.nestedEditorState;
    final clipId = st.selectedClipId;
    if (clipId == null) return;
    final seq = _readCurrentSequence();
    if (seq == null) return;
    _InnerClipModel? target;
    for (final t in seq.tracks) {
      for (final c in t.clips) {
        if (c.id == clipId) target = c;
      }
    }
    if (target == null) return;
    final oneFrame = _pro.sequenceFrameRateQ.frameTime(BigInt.one);
    final newStart = target.start + oneFrame * doc.Q.of(frameDelta);
    _pro.moveNestedEditorClip(clipId, newStart);
  }

  void _applyPreciseInput(
    _InnerClipModel clip,
    doc.NestedStructuralEditKind kind,
    TextEditingController ctrl,
    String initialText,
  ) {
    if (ctrl.text == initialText) {
      _pro.clearNestedEditorFeedback();
      return;
    }
    final parsed = parseNestedDecimalSeconds(ctrl.text);
    if (parsed == null) {
      _pro.setInnerTimelineError('errInvalidInput');
      return;
    }
    final res = _pro.editNestedEditorStructure(
      NestedInnerEditRequest(clipId: clip.id, kind: kind, time: parsed),
    );
    if (res.ok) {
      _syncedClipId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final seqData = _readCurrentSequence();
    if (seqData == null) return const SizedBox.shrink();

    final palette = EditingBayPalette.of(context);
    final chromeDir = NestedCompoundEditorI18n.chromeDirectionOf(context);
    final st = _pro.nestedEditorState;
    final win = _pro.nestedEditorVisibleWindow;
    final localPlayhead = _pro.nestedEditorLocalTimeForRoot(
      doc.Q.of(widget.session.playheadUs, 1000000),
    );

    _InnerClipModel? selectedClip;
    for (final t in seqData.tracks) {
      for (final c in t.clips) {
        if (c.id == st.selectedClipId) {
          selectedClip = c;
          break;
        }
      }
    }
    // When detached, the later sibling panel owns synchronization. Changing
    // text controllers here would notify that sibling during this build.
    if (widget.preciseLink == null) {
      _syncPreciseInputsIfNeeded(selectedClip);
    }

    final zoom = _zoomLevels[_zoomIndex];
    final seqSec = _qToDouble(seqData.seqDur);
    final errorCode = st.innerTimelineErrorCode;
    final errorKey =
        errorCode == null
            ? null
            : NestedInnerTimelineI18n.errorKeyForCode(errorCode);

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        _activePointers.add(e.pointer);
        _pointerDownGlobalPos = e.position;
        if (_activePointers.length > 1) {
          _clearDoubleTapMemory();
          if (_dragClipId != null) {
            setState(() {
              _dragCancelled = true;
              _clearDragPreviewFields();
            });
          }
        }
      },
      onPointerUp: (e) {
        _activePointers.remove(e.pointer);
      },
      onPointerCancel: (e) {
        _activePointers.remove(e.pointer);
        _clearDoubleTapMemory();
        if (_dragClipId != null) {
          setState(() {
            _dragCancelled = true;
            _clearDragPreviewFields();
          });
        }
      },
      child: Directionality(
        textDirection: chromeDir,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: palette.surfaceColor,
            border: Border.all(color: palette.hairlineColor),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Toolbar (follows chromeDirection: RTL in Arabic)
              Wrap(
                key: const Key('nested-inner-toolbar'),
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    NestedInnerTimelineI18n.tr(
                      context,
                      NestedInnerTimelineTextKey.title,
                    ),
                    style: TextStyle(
                      color: palette.textPrimaryColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-split'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimaryColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: () => _pro.splitNestedEditorClipAtPlayhead(),
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.split,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-delete'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimaryColor,
                      disabledForegroundColor: palette.textSecondaryColor,
                      disabledBackgroundColor: palette.surfaceRaisedColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: selectedClip == null
                        ? null
                        : () => _pro.deleteNestedEditorClip(),
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.delete,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-ripple-delete'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimaryColor,
                      disabledForegroundColor: palette.textSecondaryColor,
                      disabledBackgroundColor: palette.surfaceRaisedColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: selectedClip == null
                        ? null
                        : () => _pro.deleteNestedEditorClip(ripple: true),
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.rippleDelete,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-duplicate'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimaryColor,
                      disabledForegroundColor: palette.textSecondaryColor,
                      disabledBackgroundColor: palette.surfaceRaisedColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: selectedClip == null
                        ? null
                        : () => _pro.duplicateNestedEditorClip(),
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.duplicate,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-snap'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _snapEnabled
                          ? palette.accentColor
                          : palette.textSecondaryColor,
                      side: BorderSide(
                        color: _snapEnabled
                            ? palette.accentColor
                            : palette.hairlineColor,
                      ),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: () =>
                        setState(() => _snapEnabled = !_snapEnabled),
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.snap,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-nudge-prev'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimaryColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: selectedClip == null
                        ? null
                        : () => _nudgeSelected(-1),
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.nudgePrev,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-nudge-next'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimaryColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: selectedClip == null
                        ? null
                        : () => _nudgeSelected(1),
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.nudgeNext,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-zoom-out'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimaryColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: _zoomIndex > 0
                        ? () => setState(() => _zoomIndex--)
                        : null,
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.zoomOut,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('nested-inner-zoom-in'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: palette.textPrimaryColor,
                      side: BorderSide(color: palette.hairlineColor),
                      minimumSize: const Size(_minTouch, _minTouch),
                    ),
                    onPressed: _zoomIndex < _zoomLevels.length - 1
                        ? () => setState(() => _zoomIndex++)
                        : null,
                    child: Text(
                      NestedInnerTimelineI18n.tr(
                        context,
                        NestedInnerTimelineTextKey.zoomIn,
                      ),
                    ),
                  ),
                ],
              ),
              if (errorCode != null) ...[
                const SizedBox(height: 6),
                Container(
                  key: const Key('nested-inner-error'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surfaceRaisedColor,
                    border: Border.all(color: Color(palette.statusError)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 16,
                        color: Color(palette.statusError),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          errorKey != null
                              ? NestedInnerTimelineI18n.tr(context, errorKey)
                              : errorCode,
                          style: TextStyle(
                            color: Color(palette.statusError),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              // Permanently LTR timeline canvas
              Directionality(
                textDirection: TextDirection.ltr,
                child: WorkbenchLtrMedia(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final availWidth =
                          (constraints.maxWidth - _trackLabelWidth)
                              .clamp(120.0, double.infinity);
                      final timelineWidth = availWidth * zoom;
                      final shortClips = <_InnerClipModel>[];
                      for (final t in seqData.tracks) {
                        for (final c in t.clips) {
                          final w =
                              (_qToDouble(c.duration) / seqSec) * timelineWidth;
                          if (w < 48.0) shortClips.add(c);
                        }
                      }

                      final playheadFrac = localPlayhead == null
                          ? null
                          : (_qToDouble(localPlayhead) / seqSec)
                              .clamp(0.0, 1.0);

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            key: const Key('nested-inner-timeline'),
                            decoration: BoxDecoration(
                              color: palette.canvasColor,
                              border: Border.all(color: palette.hairlineColor),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Fixed track name column (72dp)
                                SizedBox(
                                  width: _trackLabelWidth,
                                  child: Column(
                                    children: [
                                      Container(
                                        height: 28,
                                        alignment: Alignment.centerLeft,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          border: Border(
                                            bottom: BorderSide(
                                              color: palette.hairlineColor,
                                            ),
                                            right: BorderSide(
                                              color: palette.hairlineColor,
                                            ),
                                          ),
                                        ),
                                        child: Text(
                                          '${zoom}x',
                                          style: TextStyle(
                                            color: palette.textSecondaryColor,
                                            fontSize: 11,
                                          ),
                                        ),
                                      ),
                                      for (final track in seqData.tracks)
                                        Container(
                                          height: _trackRowHeight,
                                          alignment: Alignment.centerLeft,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          decoration: BoxDecoration(
                                            border: Border(
                                              bottom: BorderSide(
                                                color: palette.hairlineColor,
                                              ),
                                              right: BorderSide(
                                                color: palette.hairlineColor,
                                              ),
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                track.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color:
                                                      palette.textPrimaryColor,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              if (track.locked)
                                                Text(
                                                  NestedInnerTimelineI18n.tr(
                                                    context,
                                                    NestedInnerTimelineTextKey
                                                        .locked,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: Color(
                                                      palette.statusWarn,
                                                    ),
                                                    fontSize: 10,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                // Horizontally scrollable ruler + tracks
                                Expanded(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: SizedBox(
                                      width: timelineWidth,
                                      child: Stack(
                                        children: [
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // Ruler
                                              GestureDetector(
                                                behavior:
                                                    HitTestBehavior.opaque,
                                                onTapUp: (details) {
                                                  final frac =
                                                      (details.localPosition
                                                                  .dx /
                                                              timelineWidth)
                                                          .clamp(0.0, 1.0);
                                                  _pro.seekNestedEditor(
                                                    _doubleToQ(frac * seqSec),
                                                  );
                                                },
                                                child: Container(
                                                  key: const Key(
                                                    'nested-inner-ruler',
                                                  ),
                                                  width: timelineWidth,
                                                  height: 28,
                                                  decoration: BoxDecoration(
                                                    color: palette.surfaceColor,
                                                    border: Border(
                                                      bottom: BorderSide(
                                                        color: palette
                                                            .hairlineColor,
                                                      ),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .spaceBetween,
                                                    children: [
                                                      Text(
                                                        '0.000s',
                                                        style: TextStyle(
                                                          color: palette
                                                              .textSecondaryColor,
                                                          fontSize: 10,
                                                        ),
                                                      ),
                                                      Text(
                                                        formatNestedSeconds(
                                                          seqData.seqDur,
                                                        ),
                                                        style: TextStyle(
                                                          color: palette
                                                              .textSecondaryColor,
                                                          fontSize: 10,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              // Track lanes
                                              for (final track
                                                  in seqData.tracks)
                                                _buildTrackLane(
                                                  context,
                                                  track: track,
                                                  seqData: seqData,
                                                  seqSec: seqSec,
                                                  timelineWidth: timelineWidth,
                                                  win: win,
                                                  localPlayhead: localPlayhead,
                                                  selectedClipId:
                                                      st.selectedClipId,
                                                  palette: palette,
                                                ),
                                            ],
                                          ),
                                          // Parent-hidden region overlays
                                          if (win != null &&
                                              win.localStart > doc.Q.of(0))
                                            Positioned(
                                              left: 0,
                                              top: 28,
                                              bottom: 0,
                                              width:
                                                  (_qToDouble(win.localStart) /
                                                          seqSec) *
                                                      timelineWidth,
                                              child: IgnorePointer(
                                                child: Container(
                                                  color: palette.canvasColor
                                                      .withValues(alpha: 0.45),
                                                  alignment: Alignment.topLeft,
                                                  padding:
                                                      const EdgeInsets.all(2),
                                                  child: Text(
                                                    NestedInnerTimelineI18n.tr(
                                                      context,
                                                      NestedInnerTimelineTextKey
                                                          .hiddenByParent,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: palette
                                                          .textSecondaryColor,
                                                      fontSize: 10,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          if (win != null &&
                                              win.localEnd < seqData.seqDur)
                                            Positioned(
                                              left:
                                                  (_qToDouble(win.localEnd) /
                                                          seqSec) *
                                                      timelineWidth,
                                              top: 28,
                                              bottom: 0,
                                              right: 0,
                                              child: IgnorePointer(
                                                child: Container(
                                                  color: palette.canvasColor
                                                      .withValues(alpha: 0.45),
                                                  alignment: Alignment.topRight,
                                                  padding:
                                                      const EdgeInsets.all(2),
                                                  child: Text(
                                                    NestedInnerTimelineI18n.tr(
                                                      context,
                                                      NestedInnerTimelineTextKey
                                                          .hiddenByParent,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: palette
                                                          .textSecondaryColor,
                                                      fontSize: 10,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          // Snap guide
                                          if (_snapGuideTime != null &&
                                              _dragClipId != null &&
                                              !_dragCancelled)
                                            Positioned(
                                              left: ((_qToDouble(
                                                                _snapGuideTime!,
                                                              ) /
                                                              seqSec) *
                                                          timelineWidth)
                                                      .clamp(
                                                        0.0,
                                                        timelineWidth - 2,
                                                      ),
                                              top: 0,
                                              bottom: 0,
                                              child: IgnorePointer(
                                                child: Container(
                                                  key: const Key(
                                                    'nested-inner-snap-guide',
                                                  ),
                                                  width: 2,
                                                  color: Color(
                                                    palette.focusRing,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          // Playhead
                                          if (playheadFrac != null)
                                            Positioned(
                                              left: (playheadFrac *
                                                      timelineWidth)
                                                  .clamp(
                                                    0.0,
                                                    timelineWidth - 2,
                                                  ),
                                              top: 0,
                                              bottom: 0,
                                              child: IgnorePointer(
                                                child: Container(
                                                  key: const Key(
                                                    'nested-inner-playhead',
                                                  ),
                                                  width: 2,
                                                  color: palette.accentColor,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          // Short clip selector buttons (<48dp on canvas)
                          if (shortClips.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Directionality(
                              textDirection: chromeDir,
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    NestedInnerTimelineI18n.tr(
                                      context,
                                      NestedInnerTimelineTextKey.shortClips,
                                    ),
                                    style: TextStyle(
                                      color: palette.textSecondaryColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                  for (final sc in shortClips)
                                    OutlinedButton(
                                      key: Key('nested-inner-select-${sc.id}'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            palette.textPrimaryColor,
                                        side: BorderSide(
                                          color: sc.id == st.selectedClipId
                                              ? palette.accentColor
                                              : palette.hairlineColor,
                                        ),
                                        minimumSize: const Size(
                                          _minTouch,
                                          _minTouch,
                                        ),
                                      ),
                                      onPressed: () =>
                                          _pro.selectNestedEditorClip(sc.id),
                                      child: Text(sc.name),
                                    ),
                                ],
                              ),
                            ),
                          ],
                          // Precise editing controls when a clip is selected
                          if (selectedClip != null &&
                              widget.preciseLink == null) ...[
                            const SizedBox(height: 8),
                            _buildPreciseControls(
                              context,
                              clip: selectedClip,
                              seqData: seqData,
                              timelineWidth: timelineWidth,
                              win: win,
                              localPlayhead: localPlayhead,
                              chromeDir: chromeDir,
                              palette: palette,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTrackLane(
    BuildContext context, {
    required _InnerTrackModel track,
    required ({
      String seqId,
      doc.Q seqDur,
      List<_InnerTrackModel> tracks,
      Map<String, dynamic> raw,
    }) seqData,
    required double seqSec,
    required double timelineWidth,
    required NestedEditorVisibleWindow? win,
    required doc.Q? localPlayhead,
    required String? selectedClipId,
    required EditingBayPalette palette,
  }) {
    final showPreviewHere =
        _dragClipId != null &&
        !_dragCancelled &&
        _dragPreviewStart != null &&
        _dragPreviewEnd != null &&
        track.clips.any((c) => c.id == _dragClipId);

    return Container(
      width: timelineWidth,
      height: _trackRowHeight,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.hairlineColor)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final clip in track.clips)
            _buildClipBlock(
              context,
              clip: clip,
              track: track,
              seqData: seqData,
              seqSec: seqSec,
              timelineWidth: timelineWidth,
              win: win,
              localPlayhead: localPlayhead,
              selected: clip.id == selectedClipId,
              palette: palette,
            ),
          if (showPreviewHere)
            _buildDragPreviewOverlay(
              context,
              seqSec: seqSec,
              timelineWidth: timelineWidth,
              palette: palette,
            ),
        ],
      ),
    );
  }

  Widget _buildClipBlock(
    BuildContext context, {
    required _InnerClipModel clip,
    required _InnerTrackModel track,
    required ({
      String seqId,
      doc.Q seqDur,
      List<_InnerTrackModel> tracks,
      Map<String, dynamic> raw,
    }) seqData,
    required double seqSec,
    required double timelineWidth,
    required NestedEditorVisibleWindow? win,
    required doc.Q? localPlayhead,
    required bool selected,
    required EditingBayPalette palette,
  }) {
    final left = (_qToDouble(clip.start) / seqSec) * timelineWidth;
    final width = (_qToDouble(clip.duration) / seqSec) * timelineWidth;
    final showInlineHandles = selected && width >= 144.0;

    return Positioned(
      left: left,
      top: 4,
      width: width > 1.0 ? width : 1.0,
      height: _trackRowHeight - 8,
      child: Focus(
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent &&
              (event.logicalKey == LogicalKeyboardKey.enter ||
                  event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
              clip.isCompound) {
            _pro.enterNestedEditor(clip.id);
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: Listener(
          onPointerUp: (e) {
            if (_dragClipId == null) {
              _handleClipTapUp(clip, e);
            }
          },
          child: GestureDetector(
            key: Key('nested-inner-clip-${clip.id}'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (details) => _startDrag(
              clip: clip,
              kind: doc.NestedStructuralEditKind.move,
              details: details,
              timelineWidth: timelineWidth,
              seqDur: seqData.seqDur,
            ),
            onHorizontalDragUpdate: (details) => _updateDrag(
              details: details,
              raw: seqData.raw,
              seqId: seqData.seqId,
              tracks: seqData.tracks,
              win: win,
              localPlayhead: localPlayhead,
            ),
            onHorizontalDragEnd: (_) => _endDrag(),
            onHorizontalDragCancel: _cancelDrag,
            child: Container(
              decoration: BoxDecoration(
                color: clip.enabled
                    ? palette.surfaceRaisedColor
                    : palette.disabledColor,
                border: Border.all(
                  color: selected ? palette.accentColor : palette.hairlineColor,
                  width: selected ? 2 : 1,
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: showInlineHandles ? 50 : 6,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              clip.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.textPrimaryColor,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (!clip.enabled) ...[
                            const SizedBox(width: 4),
                            Text(
                              NestedInnerTimelineI18n.tr(
                                context,
                                NestedInnerTimelineTextKey.disabled,
                              ),
                              style: TextStyle(
                                color: palette.textSecondaryColor,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (showInlineHandles) ...[
                    Positioned(
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: _minTouch,
                      child: GestureDetector(
                        key: Key('nested-inner-trim-in-${clip.id}'),
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart: (d) => _startDrag(
                          clip: clip,
                          kind: doc.NestedStructuralEditKind.trimIn,
                          details: d,
                          timelineWidth: timelineWidth,
                          seqDur: seqData.seqDur,
                        ),
                        onHorizontalDragUpdate: (d) => _updateDrag(
                          details: d,
                          raw: seqData.raw,
                          seqId: seqData.seqId,
                          tracks: seqData.tracks,
                          win: win,
                          localPlayhead: localPlayhead,
                        ),
                        onHorizontalDragEnd: (_) => _endDrag(),
                        onHorizontalDragCancel: _cancelDrag,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(color: palette.accentColor),
                            ),
                          ),
                          child: Icon(
                            Icons.chevron_left,
                            size: 16,
                            color: palette.accentColor,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      bottom: 0,
                      width: _minTouch,
                      child: GestureDetector(
                        key: Key('nested-inner-trim-out-${clip.id}'),
                        behavior: HitTestBehavior.opaque,
                        onHorizontalDragStart: (d) => _startDrag(
                          clip: clip,
                          kind: doc.NestedStructuralEditKind.trimOut,
                          details: d,
                          timelineWidth: timelineWidth,
                          seqDur: seqData.seqDur,
                        ),
                        onHorizontalDragUpdate: (d) => _updateDrag(
                          details: d,
                          raw: seqData.raw,
                          seqId: seqData.seqId,
                          tracks: seqData.tracks,
                          win: win,
                          localPlayhead: localPlayhead,
                        ),
                        onHorizontalDragEnd: (_) => _endDrag(),
                        onHorizontalDragCancel: _cancelDrag,
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: palette.accentColor),
                            ),
                          ),
                          child: Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: palette.accentColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDragPreviewOverlay(
    BuildContext context, {
    required double seqSec,
    required double timelineWidth,
    required EditingBayPalette palette,
  }) {
    final pStart = _dragPreviewStart!;
    final pEnd = _dragPreviewEnd!;
    final left = ((_qToDouble(pStart) / seqSec) * timelineWidth)
        .clamp(0.0, timelineWidth);
    final right = ((_qToDouble(pEnd) / seqSec) * timelineWidth)
        .clamp(left + 2.0, timelineWidth);
    final borderColor = _dragPreviewValid
        ? palette.accentColor
        : Color(palette.statusError);
    final errKey = _dragPreviewErrorCode == null
        ? null
        : NestedInnerTimelineI18n.errorKeyForCode(_dragPreviewErrorCode!);

    return Positioned(
      left: left,
      top: 2,
      width: (right - left).clamp(24.0, timelineWidth),
      height: _trackRowHeight - 4,
      child: IgnorePointer(
        child: Container(
          key: const Key('nested-inner-drag-preview'),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: palette.surfaceRaisedColor.withValues(alpha: 0.85),
            border: Border.all(color: borderColor, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            children: [
              if (!_dragPreviewValid) ...[
                Icon(Icons.block, size: 14, color: borderColor),
                const SizedBox(width: 4),
              ],
              Expanded(
                child: Text(
                  _dragPreviewValid
                      ? '${formatNestedSeconds(pStart)}–${formatNestedSeconds(pEnd)}'
                      : (errKey != null
                          ? NestedInnerTimelineI18n.tr(context, errKey)
                          : (_dragPreviewErrorCode ?? '')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: palette.textPrimaryColor, fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetachedPrecisePanel(BuildContext panelContext) {
    final seqData = _readCurrentSequence();
    if (seqData == null) return const SizedBox.shrink();
    final selectedId = _pro.nestedEditorState.selectedClipId;
    _InnerClipModel? selected;
    for (final t in seqData.tracks) {
      for (final c in t.clips) {
        if (c.id == selectedId) {
          selected = c;
          break;
        }
      }
    }
    _syncPreciseInputsIfNeeded(selected);
    if (selected == null) return const SizedBox.shrink();
    final clip = selected;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (e) {
        _activePointers.add(e.pointer);
        _pointerDownGlobalPos = e.position;
        if (_activePointers.length > 1) {
          _clearDoubleTapMemory();
          if (_dragClipId != null) {
            setState(() {
              _dragCancelled = true;
              _clearDragPreviewFields();
            });
          }
        }
      },
      onPointerUp: (e) => _activePointers.remove(e.pointer),
      onPointerCancel: (e) {
        _activePointers.remove(e.pointer);
        _clearDoubleTapMemory();
        if (_dragClipId != null) {
          setState(() {
            _dragCancelled = true;
            _clearDragPreviewFields();
          });
        }
      },
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Match the main canvas, which has 8 dp padding and a 1 dp border.
            final availWidth =
                (constraints.maxWidth -
                        16 -
                        _trackLabelWidth)
                    .clamp(120.0, double.infinity);
            final timelineWidth = availWidth * _zoomLevels[_zoomIndex];
            return _buildPreciseControls(
              context,
              clip: clip,
              seqData: seqData,
              timelineWidth: timelineWidth,
              win: _pro.nestedEditorVisibleWindow,
              localPlayhead: _pro.nestedEditorLocalTimeForRoot(
                doc.Q.of(widget.session.playheadUs, 1000000),
              ),
              chromeDir: NestedCompoundEditorI18n.chromeDirectionOf(context),
              palette: EditingBayPalette.of(context),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPreciseControls(
    BuildContext context, {
    required _InnerClipModel clip,
    required ({
      String seqId,
      doc.Q seqDur,
      List<_InnerTrackModel> tracks,
      Map<String, dynamic> raw,
    }) seqData,
    required double timelineWidth,
    required NestedEditorVisibleWindow? win,
    required doc.Q? localPlayhead,
    required TextDirection chromeDir,
    required EditingBayPalette palette,
  }) {
    Widget dragControl({
      required Key key,
      required String label,
      required doc.NestedStructuralEditKind kind,
    }) {
      return GestureDetector(
        key: key,
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) => _startDrag(
          clip: clip,
          kind: kind,
          details: d,
          timelineWidth: timelineWidth,
          seqDur: seqData.seqDur,
        ),
        onHorizontalDragUpdate: (d) => _updateDrag(
          details: d,
          raw: seqData.raw,
          seqId: seqData.seqId,
          tracks: seqData.tracks,
          win: win,
          localPlayhead: localPlayhead,
        ),
        onHorizontalDragEnd: (_) => _endDrag(),
        onHorizontalDragCancel: _cancelDrag,
        child: Container(
          constraints: const BoxConstraints(
            minWidth: _minTouch,
            minHeight: _minTouch,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.surfaceRaisedColor,
            border: Border.all(color: palette.hairlineColor),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            label,
            style: TextStyle(color: palette.textPrimaryColor, fontSize: 12),
          ),
        ),
      );
    }

    Widget inputPair({
      required String label,
      required Key inputKey,
      required Key applyKey,
      required TextEditingController controller,
      required String initialText,
      required doc.NestedStructuralEditKind kind,
    }) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 96,
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                key: inputKey,
                controller: controller,
                style: TextStyle(color: palette.textPrimaryColor, fontSize: 12),
                decoration: InputDecoration(
                  labelText: label,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: palette.hairlineColor),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          OutlinedButton(
            key: applyKey,
            style: OutlinedButton.styleFrom(
              foregroundColor: palette.textPrimaryColor,
              side: BorderSide(color: palette.hairlineColor),
              minimumSize: const Size(_minTouch, _minTouch),
            ),
            onPressed: () =>
                _applyPreciseInput(clip, kind, controller, initialText),
            child: Text(
              NestedInnerTimelineI18n.tr(
                context,
                NestedInnerTimelineTextKey.apply,
              ),
            ),
          ),
        ],
      );
    }

    return Directionality(
      textDirection: chromeDir,
      child: Container(
        key: const Key('nested-inner-precise'),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: palette.surfaceRaisedColor,
          border: Border.all(color: palette.hairlineColor),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            dragControl(
              key: const Key('nested-inner-move-handle'),
              label: NestedInnerTimelineI18n.tr(
                context,
                NestedInnerTimelineTextKey.moveHandle,
              ),
              kind: doc.NestedStructuralEditKind.move,
            ),
            dragControl(
              key: const Key('nested-inner-left-handle'),
              label: NestedInnerTimelineI18n.tr(
                context,
                NestedInnerTimelineTextKey.leftHandle,
              ),
              kind: doc.NestedStructuralEditKind.trimIn,
            ),
            dragControl(
              key: const Key('nested-inner-right-handle'),
              label: NestedInnerTimelineI18n.tr(
                context,
                NestedInnerTimelineTextKey.rightHandle,
              ),
              kind: doc.NestedStructuralEditKind.trimOut,
            ),
            inputPair(
              label: NestedInnerTimelineI18n.tr(
                context,
                NestedInnerTimelineTextKey.start,
              ),
              inputKey: const Key('nested-inner-start-input'),
              applyKey: const Key('nested-inner-start-input-apply'),
              controller: _startCtrl,
              initialText: _initialStartText,
              kind: doc.NestedStructuralEditKind.move,
            ),
            inputPair(
              label: NestedInnerTimelineI18n.tr(
                context,
                NestedInnerTimelineTextKey.inPoint,
              ),
              inputKey: const Key('nested-inner-in-input'),
              applyKey: const Key('nested-inner-in-input-apply'),
              controller: _inCtrl,
              initialText: _initialInText,
              kind: doc.NestedStructuralEditKind.trimIn,
            ),
            inputPair(
              label: NestedInnerTimelineI18n.tr(
                context,
                NestedInnerTimelineTextKey.outPoint,
              ),
              inputKey: const Key('nested-inner-out-input'),
              applyKey: const Key('nested-inner-out-input-apply'),
              controller: _outCtrl,
              initialText: _initialOutText,
              kind: doc.NestedStructuralEditKind.trimOut,
            ),
          ],
        ),
      ),
    );
  }
}
