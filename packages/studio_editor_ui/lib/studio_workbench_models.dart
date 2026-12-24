/// Models and controller for the Increment 4.95 four-zone editing-bay
/// workbench shell. This library does not import dart:io and can be used
/// by Linux and Web. It does not rewrite FoundationApp, does not claim
/// I-025 / I-055 / I-061 / V-026 / I-008 complete, and does not open
/// NeRF/3DGS, maskWipe, assetLuma, assetAlpha, or I-007.
library;

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/l10n/accessibility_actions.dart';
import 'package:studio_editor_ui/l10n/semantic_tree.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/live_preview_math.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';
import 'package:studio_editor_ui/closed_items_entry_shell.dart';

export 'package:studio_editor_ui/studio_platform_ux.dart'
    show WorkbenchLayoutWidth, layoutWidthFor, workbenchWideBreakpoint;

/// Workspace presets that retarget the rail and inspector.
enum WorkbenchWorkspacePreset {
  edit('edit', 'Edit'),
  color('color', 'Color'),
  captions('captions', 'Captions'),
  play('play', 'Play'),
  diagnostics('diagnostics', 'Diagnostics');

  const WorkbenchWorkspacePreset(this.id, this.label);
  final String id;
  final String label;

  String get keyName => 'workbench-preset-$id';
}

/// Left-rail destinations.
enum WorkbenchRailDestination {
  media('media', 'Media', Icons.video_library_outlined),
  filters('filters', 'Filters', Icons.gradient_outlined),
  transitions('transitions', 'Transitions', Icons.stacked_line_chart),
  captions('captions', 'Captions', Icons.title_outlined),
  stickers('stickers', 'Stickers', Icons.auto_awesome_mosaic_outlined),
  playTemplates('play-templates', 'Templates', Icons.dashboard_customize_outlined),
  tools('tools', 'Tools', Icons.tune_outlined);

  const WorkbenchRailDestination(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;

  String get keyName => 'workbench-rail-$id';

  bool get hostsPrefabBrowser =>
      this == filters ||
      this == transitions ||
      this == captions ||
      this == stickers ||
      this == playTemplates;
}

/// Program-monitor aspect ratios.
enum WorkbenchAspectRatio {
  landscape16x9('16x9', '16:9', 16 / 9),
  portrait9x16('9x16', '9:16', 9 / 16),
  square1x1('1x1', '1:1', 1);

  const WorkbenchAspectRatio(this.id, this.label, this.value);
  final String id;
  final String label;
  final double value;

  String get keyName => 'workbench-aspect-$id';
}

/// Right-inspector tabs.
enum WorkbenchInspectorTab {
  transform('transform', 'Transform'),
  color('color', 'Color'),
  audio('audio', 'Audio'),
  captions('captions', 'Captions'),
  motion('motion', 'Motion'),
  capabilities('capabilities', 'Capabilities');

  const WorkbenchInspectorTab(this.id, this.label);
  final String id;
  final String label;

  String get keyName => 'workbench-inspector-tab-$id';
}

/// Track kinds with a high-contrast visual code (color is never the only
/// channel; [label] stays visible on the track header).
enum WorkbenchTrackKind {
  video('video', 'Video', 0xFF8EC0FF),
  overlay('overlay', 'Overlay / sticker', 0xFF8ED9A4),
  caption('caption', 'Captions', 0xFFE8C15A),
  audio('audio', 'Audio', 0xFFD4A0FF);

  const WorkbenchTrackKind(this.id, this.label, this.accent);
  final String id;
  final String label;
  final int accent;
}

/// Narrow-layout zone pages.
enum WorkbenchShellZone {
  media('media', 'Media'),
  monitor('monitor', 'Monitor'),
  inspector('inspector', 'Inspector'),
  timeline('timeline', 'Timeline');

  const WorkbenchShellZone(this.id, this.label);
  final String id;
  final String label;

  String get keyName => 'workbench-zone-$id';
}

/// Maps an official 4.72–4.89 panel onto a [StudioFeatureEntry] host slot.
StudioFeatureEntry featureEntryForPanel(EditingBayPanelId panel) =>
    switch (panel) {
      EditingBayPanelId.modelPackManager => StudioFeatureEntry.modelPacks,
      EditingBayPanelId.aiExecution => StudioFeatureEntry.aiExecution,
      EditingBayPanelId.collabConflict => StudioFeatureEntry.collabConflict,
      EditingBayPanelId.subscriptionPaywall => StudioFeatureEntry.subscription,
      EditingBayPanelId.cloudQuota => StudioFeatureEntry.cloudQuota,
      EditingBayPanelId.compliancePreflight =>
        StudioFeatureEntry.releaseCompliance,
      EditingBayPanelId.audioLoudness => StudioFeatureEntry.audioLoudness,
      EditingBayPanelId.localeAccessibility => StudioFeatureEntry.localeA11y,
      EditingBayPanelId.hdrColor => StudioFeatureEntry.hdrColor,
      EditingBayPanelId.preview3d => StudioFeatureEntry.preview3d,
      EditingBayPanelId.hwCodec => StudioFeatureEntry.hwCodec,
      EditingBayPanelId.qaErase => StudioFeatureEntry.qaErase,
    };

/// Formats a frame index as `HH:MM:SS:FF` at [frameRate].
String formatTimecode({required int frame, required double frameRate}) {
  final safeFrame = frame < 0 ? 0 : frame;
  final fps = frameRate.round().clamp(1, 240);
  final ff = safeFrame.remainder(fps);
  final totalSeconds = safeFrame ~/ fps;
  final ss = totalSeconds.remainder(60);
  final mm = (totalSeconds ~/ 60).remainder(60);
  final hh = totalSeconds ~/ 3600;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(hh)}:${two(mm)}:${two(ss)}:${two(ff)}';
}

int framesForSeconds(double seconds, double frameRate) {
  final fps = frameRate.round().clamp(1, 240);
  return (seconds * fps).round();
}

final class WorkbenchClip {
  const WorkbenchClip({
    required this.id,
    required this.label,
    required this.startFrame,
    required this.endFrame,
    this.keyframes = const [],
    this.layerId,
  });

  final String id;
  final String label;
  final int startFrame;
  final int endFrame;
  final List<AdmittedKeyframeMark> keyframes;
  final String? layerId;

  int get durationFrames =>
      endFrame > startFrame ? endFrame - startFrame : 0;

  bool containsFrame(int frame) => frame >= startFrame && frame < endFrame;

  WorkbenchClip copyWith({
    String? label,
    int? startFrame,
    int? endFrame,
    List<AdmittedKeyframeMark>? keyframes,
  }) {
    return WorkbenchClip(
      id: id,
      label: label ?? this.label,
      startFrame: startFrame ?? this.startFrame,
      endFrame: endFrame ?? this.endFrame,
      keyframes: keyframes ?? this.keyframes,
      layerId: layerId,
    );
  }
}

final class WorkbenchTransitionMark {
  const WorkbenchTransitionMark({
    required this.id,
    required this.kind,
    required this.startFrame,
    required this.endFrame,
    required this.leftClipId,
    required this.rightClipId,
  });

  final String id;
  final AdmittedTransitionKind kind;
  final int startFrame;
  final int endFrame;
  final String leftClipId;
  final String rightClipId;
}

final class WorkbenchTrack {
  const WorkbenchTrack({
    required this.id,
    required this.kind,
    required this.label,
    required this.order,
    this.muted = false,
    this.solo = false,
    this.locked = false,
    this.visible = true,
    this.clips = const [],
    this.transitions = const [],
    this.layerId,
  });

  final String id;
  final WorkbenchTrackKind kind;
  final String label;
  final int order;
  final bool muted, solo, locked, visible;
  final List<WorkbenchClip> clips;
  final List<WorkbenchTransitionMark> transitions;
  final String? layerId;

  bool get isVisualKind =>
      kind == WorkbenchTrackKind.video || kind == WorkbenchTrackKind.caption;

  WorkbenchTrack copyWith({
    bool? muted,
    bool? solo,
    bool? locked,
    bool? visible,
    List<WorkbenchClip>? clips,
    List<WorkbenchTransitionMark>? transitions,
  }) {
    return WorkbenchTrack(
      id: id,
      kind: kind,
      label: label,
      order: order,
      muted: muted ?? this.muted,
      solo: solo ?? this.solo,
      locked: locked ?? this.locked,
      visible: visible ?? this.visible,
      clips: clips ?? this.clips,
      transitions: transitions ?? this.transitions,
      layerId: layerId,
    );
  }
}

final class WorkbenchTransform {
  const WorkbenchTransform({
    this.scale = 100,
    this.rotation = 0,
    this.positionX = 0,
    this.positionY = 0,
    this.opacity = 100,
    this.gainDb = 0,
  });

  final double scale, rotation, positionX, positionY, opacity, gainDb;

  WorkbenchTransform copyWith({
    double? scale,
    double? rotation,
    double? positionX,
    double? positionY,
    double? opacity,
    double? gainDb,
  }) {
    return WorkbenchTransform(
      scale: scale ?? this.scale,
      rotation: rotation ?? this.rotation,
      positionX: positionX ?? this.positionX,
      positionY: positionY ?? this.positionY,
      opacity: opacity ?? this.opacity,
      gainDb: gainDb ?? this.gainDb,
    );
  }
}

final class _WorkbenchPanelSession {
  _WorkbenchPanelSession({required this.label, required this.base});
  final String label;
  final _Snapshot base;
  int opCount = 0;
}

class _Snapshot {
  const _Snapshot({
    required this.tracks,
    required this.selectedClipId,
    required this.selectedTrackId,
    required this.playheadFrame,
    required this.transform,
    required this.snapEnabled,
    required this.keyframesExpanded,
  });

  final List<WorkbenchTrack> tracks;
  final String? selectedClipId;
  final String? selectedTrackId;
  final int playheadFrame;
  final WorkbenchTransform transform;
  final bool snapEnabled;
  final bool keyframesExpanded;
}


/// Which program-monitor layer is being inspected. Filter is the
/// default reference-chart + LUT view. Transition is the admitted
/// dissolve / incomingLuma process preview. Caption overlays sit on
/// top of either layer.
enum WorkbenchLiveMonitorLayer {
  filter('filter', 'Filter'),
  transition('transition', 'Transition');

  const WorkbenchLiveMonitorLayer(this.id, this.label);
  final String id;
  final String label;

  String get keyName => 'live-monitor-layer-$id';
}

/// Playhead-evaluated admitted motion used by the program monitor.
final class LiveEvaluatedFrame {
  const LiveEvaluatedFrame({
    required this.opacity,
    required this.translateX,
    required this.translateY,
    required this.scaleX,
    required this.scaleY,
    required this.rotationDeg,
    required this.anchorX,
    required this.anchorY,
    required this.gainDb,
    this.activeTransition,
    this.autoTransitionProgress,
  });

  final double opacity;
  final double translateX, translateY, scaleX, scaleY;
  final double rotationDeg, anchorX, anchorY, gainDb;
  final WorkbenchTransitionMark? activeTransition;
  final double? autoTransitionProgress;
}

/// Interactive state for [StudioWorkbenchShell].
typedef VisualTrackMuteSoloDispatcher = void Function(
  String trackId, {
  required bool muted,
  required bool solo,
});

final class StudioWorkbenchController extends ChangeNotifier {
  StudioWorkbenchController({
    this.projectTitle = 'Untitled Sequence',
    this.resolution = '1920×1080',
    this.frameRate = 30,
    this.colorSpace = 'Rec.709 SDR · local preview',
    this._preset = WorkbenchWorkspacePreset.edit,
    List<WorkbenchTrack>? tracks,
    this._playheadFrame = 0,
    this._durationFrames = 300,
    this._transform = const WorkbenchTransform(),
  }) : _tracks = List<WorkbenchTrack>.from(
         tracks ?? officialWorkbenchFixture(frameRate: 30),
       ),
       actionMap = AccessibilityActionMap(
         keyboard: officialAlternativeActionSet(),
         list: officialAlternativeActionSet(),
         pointerDrag: const {},
       ) {
    _selectedTrackId = _tracks.isEmpty ? null : _tracks.first.id;
    _selectedClipId = _tracks.isEmpty || _tracks.first.clips.isEmpty
        ? null
        : _tracks.first.clips.first.id;
  }

  static const honestyCopy =
      'local editing-bay preview / no device playback clock / '
      'not a real-device, cloud, or GPU qualification / '
      'I-055, I-061 and V-026 remain unclaimed';

  static const livePreviewHonestyCopy =
      'Local deterministic real-time preview / not a GPU, WebGPU, '
      'or device-export qualification';

  final String projectTitle;
  final String resolution;
  final double frameRate;
  final String colorSpace;
  final AccessibilityActionMap actionMap;

  /// Slice A cut-point / nested entry controller for the editing bay.
  final closedItems = ClosedItemsEntryController();

  /// Last track-header action status (e.g. FIELD_LOCKED). Cleared on success.
  String? lastTrackActionStatus;

  /// Optional NLE bridge: when set, video/caption M/S also dispatch SetVisualTrackMuteSolo.
  VisualTrackMuteSoloDispatcher? visualTrackMuteSoloDispatcher;

  WorkbenchWorkspacePreset _preset;
  WorkbenchRailDestination _rail = WorkbenchRailDestination.media;
  String _railQuery = '';
  EditingBayPanelId? _selectedToolPanel;
  bool _railExpanded = true;

  WorkbenchAspectRatio _aspect = WorkbenchAspectRatio.landscape16x9;
  bool _titleSafe = false;
  bool _actionSafe = false;
  int _playheadFrame;
  final int _durationFrames;
  bool _playing = false;
  double _monitorZoom = 1;

  WorkbenchInspectorTab _inspectorTab = WorkbenchInspectorTab.transform;
  WorkbenchTransform _transform;

  bool _snapEnabled = true;
  bool _keyframesExpanded = true;
  double _timelineZoom = 1;
  String? _selectedClipId;
  String? _selectedTrackId;
  WorkbenchShellZone _narrowZone = WorkbenchShellZone.monitor;

  WorkbenchLiveMonitorLayer _monitorLayer = WorkbenchLiveMonitorLayer.filter;
  CubeLut? _liveLut;
  String? _liveLutId;
  String? _liveLutLabel;
  double _filterStrength = 1;
  double _splitCompare = 0.5;
  bool _compareOriginal = false;

  AdmittedTransitionKind _previewTransitionKind =
      AdmittedTransitionKind.dissolve;
  String? _liveTransitionId;
  double _transitionProgress = 0;
  double _lumaSoftness = 0.1;
  bool _lumaInvert = false;
  bool _transitionPreviewPlaying = false;
  bool _followPlayheadTransition = true;

  CaptionStylePreset? _liveCaptionStyle;
  String _captionPreviewText = 'Studio Title';
  bool _captionOverlayVisible = false;

  AdmittedKeyframeChannel _curveChannel = AdmittedKeyframeChannel.opacity;
  Transform2dParam _curveTransformParam = Transform2dParam.scaleX;
  AdmittedKeyframeInterpolation _defaultInterpolation =
      AdmittedKeyframeInterpolation.linear;

  int _playheadStepSerial = 0;
  int _keyframePulseSerial = 0;
  int _selectionPulseSerial = 0;

  List<WorkbenchTrack> _tracks;
  final List<_Snapshot> _undo = [];
  final List<_Snapshot> _redo = [];
  _WorkbenchPanelSession? _panelSession;
  int _revision = 0;

  WorkbenchWorkspacePreset get preset => _preset;
  WorkbenchRailDestination get rail => _rail;
  String get railQuery => _railQuery;
  EditingBayPanelId? get selectedToolPanel => _selectedToolPanel;
  bool get railExpanded => _railExpanded;
  WorkbenchAspectRatio get aspect => _aspect;
  bool get titleSafe => _titleSafe;
  bool get actionSafe => _actionSafe;
  int get playheadFrame => _playheadFrame;
  int get durationFrames => _durationFrames;
  bool get playing => _playing;
  double get monitorZoom => _monitorZoom;
  WorkbenchInspectorTab get inspectorTab => _inspectorTab;
  WorkbenchTransform get transform => _transform;
  bool get snapEnabled => _snapEnabled;
  bool get keyframesExpanded => _keyframesExpanded;
  double get timelineZoom => _timelineZoom;
  String? get selectedClipId => _selectedClipId;
  String? get selectedTrackId => _selectedTrackId;
  WorkbenchShellZone get narrowZone => _narrowZone;
  List<WorkbenchTrack> get tracks => List.unmodifiable(_tracks);
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  int get undoDepth => _undo.length;
  int get redoDepth => _redo.length;
  bool get hasActivePanelSession => _panelSession != null;
  String? get activePanelSessionLabel => _panelSession?.label;
  int get activePanelSessionOpCount => _panelSession?.opCount ?? 0;
  bool get activePanelSessionHasChanges =>
      _panelSession != null && _panelSession!.opCount > 0;

  void beginPanelSession({String label = ''}) {
    if (_panelSession != null) {
      throw StateError('EDIT_SESSION_IN_PROGRESS');
    }
    _panelSession = _WorkbenchPanelSession(label: label, base: _capture());
    notifyListeners();
  }

  void cancelPanelSession() {
    final active = _panelSession;
    if (active == null) return;
    _panelSession = null;
    _restore(active.base);
    notifyListeners();
  }

  bool applyPanelSession() {
    final active = _panelSession;
    if (active == null) return false;
    _panelSession = null;
    if (active.opCount == 0) {
      notifyListeners();
      return false;
    }
    _undo.add(active.base);
    _redo.clear();
    _revision += 1;
    notifyListeners();
    return true;
  }
  int get revision => _revision;
  String get timecode =>
      formatTimecode(frame: _playheadFrame, frameRate: frameRate);
  int get fps => frameRate.round().clamp(1, 240);

  WorkbenchClip? get selectedClip {
    for (final track in _tracks) {
      for (final clip in track.clips) {
        if (clip.id == _selectedClipId) return clip;
      }
    }
    return null;
  }

  WorkbenchTrack? get selectedTrack {
    for (final track in _tracks) {
      if (track.id == _selectedTrackId) return track;
    }
    return null;
  }

  String get overlayLabel {
    final clip = selectedClip;
    if (clip == null) return 'No clip selected · local preview';
    return '${clip.label} · local preview';
  }

  WorkbenchLiveMonitorLayer get monitorLayer => _monitorLayer;
  CubeLut? get liveLut => _liveLut;
  String? get liveLutId => _liveLutId;
  String? get liveLutLabel => _liveLutLabel;
  double get filterStrength => _filterStrength;
  double get splitCompare => _splitCompare;
  bool get compareOriginal => _compareOriginal;
  AdmittedTransitionKind get previewTransitionKind => _previewTransitionKind;
  String? get liveTransitionId => _liveTransitionId;
  double get transitionProgress => _transitionProgress;
  double get lumaSoftness => _lumaSoftness;
  bool get lumaInvert => _lumaInvert;
  bool get transitionPreviewPlaying => _transitionPreviewPlaying;
  bool get followPlayheadTransition => _followPlayheadTransition;
  CaptionStylePreset? get liveCaptionStyle => _liveCaptionStyle;
  String get captionPreviewText => _captionPreviewText;
  bool get captionOverlayVisible =>
      _captionOverlayVisible && _liveCaptionStyle != null;
  AdmittedKeyframeChannel get curveChannel => _curveChannel;
  Transform2dParam get curveTransformParam => _curveTransformParam;
  AdmittedKeyframeInterpolation get defaultInterpolation =>
      _defaultInterpolation;
  int get playheadStepSerial => _playheadStepSerial;
  int get keyframePulseSerial => _keyframePulseSerial;
  int get selectionPulseSerial => _selectionPulseSerial;
  CubeLut get effectiveLut => _liveLut ?? identityCubeLut();

  LiveEvaluatedFrame get evaluatedFrame => evaluateLiveFrame(
    tracks: _tracks,
    playheadFrame: _playheadFrame,
    frameRate: frameRate,
    transform: _transform,
    selectedClipId: _selectedClipId,
  );

  WorkbenchTransitionMark? get activeTransitionAtPlayhead {
    for (final track in _tracks) {
      for (final tx in track.transitions) {
        if (_playheadFrame >= tx.startFrame && _playheadFrame < tx.endFrame) {
          return tx;
        }
      }
    }
    return null;
  }

  double? get autoTransitionProgress {
    final tx = activeTransitionAtPlayhead;
    if (tx == null) return null;
    final span = tx.endFrame - tx.startFrame;
    if (span <= 0) return 0;
    return ((_playheadFrame - tx.startFrame) / span).clamp(0.0, 1.0).toDouble();
  }

  bool get showTransitionLayer {
    if (_monitorLayer == WorkbenchLiveMonitorLayer.transition) return true;
    return _followPlayheadTransition && activeTransitionAtPlayhead != null;
  }

  double get effectiveTransitionProgress {
    if (_monitorLayer == WorkbenchLiveMonitorLayer.transition ||
        !_followPlayheadTransition) {
      return _transitionProgress;
    }
    return autoTransitionProgress ?? _transitionProgress;
  }

  AdmittedTransitionKind get effectiveTransitionKind {
    if (_monitorLayer == WorkbenchLiveMonitorLayer.transition ||
        !_followPlayheadTransition) {
      return _previewTransitionKind;
    }
    return activeTransitionAtPlayhead?.kind ?? _previewTransitionKind;
  }

  bool get i025MarkedComplete => false;
  bool get i055MarkedComplete => false;
  bool get i061MarkedComplete => false;
  bool get v026GltfPreviewClaimed => false;
  bool get i008MarkedComplete => false;
  bool get foundationAppRewritten => false;
  bool get nerfOr3dgsOpened => false;
  bool get maskWipeOpened => false;
  bool get assetLumaOpened => false;
  bool get assetAlphaOpened => false;
  bool get realDeviceScreenReaderClaimed => false;
  bool get paidApiCalled => false;
  int get userVersion => 9;

  SemanticTree get semanticTree {
    final nodes = <SemanticNode>[];
    for (final track in _tracks) {
      for (var i = 0; i < track.clips.length; i++) {
        final clip = track.clips[i];
        nodes.add(
          officialClipNode(
            id: clip.id,
            track: track.order,
            order: i,
            ptsMicros: (clip.startFrame / fps * 1e6).round(),
            valueText: clip.label,
          ),
        );
      }
      if (track.layerId != null) {
        nodes.add(officialLayerNode(id: track.layerId!, track: track.order));
      }
    }
    return SemanticTree(nodes: nodes, actions: actionMap);
  }

  void selectPreset(WorkbenchWorkspacePreset value) {
    _preset = value;
    switch (value) {
      case WorkbenchWorkspacePreset.edit:
        _rail = WorkbenchRailDestination.media;
        _inspectorTab = WorkbenchInspectorTab.transform;
      case WorkbenchWorkspacePreset.color:
        _rail = WorkbenchRailDestination.filters;
        _inspectorTab = WorkbenchInspectorTab.color;
      case WorkbenchWorkspacePreset.captions:
        _rail = WorkbenchRailDestination.captions;
        _inspectorTab = WorkbenchInspectorTab.captions;
      case WorkbenchWorkspacePreset.play:
        _rail = WorkbenchRailDestination.playTemplates;
        _inspectorTab = WorkbenchInspectorTab.transform;
      case WorkbenchWorkspacePreset.diagnostics:
        _rail = WorkbenchRailDestination.tools;
        _inspectorTab = WorkbenchInspectorTab.capabilities;
    }
    _railExpanded = true;
    notifyListeners();
  }

  void selectRail(WorkbenchRailDestination value, {bool expand = true}) {
    if (_rail == value && expand) {
      _railExpanded = !_railExpanded;
    } else {
      _rail = value;
      _railExpanded = expand;
    }
    notifyListeners();
  }

  void setRailExpanded(bool value) {
    _railExpanded = value;
    notifyListeners();
  }

  void setRailQuery(String value) {
    _railQuery = value;
    notifyListeners();
  }

  void selectToolPanel(EditingBayPanelId panel) {
    _selectedToolPanel = panel;
    _rail = WorkbenchRailDestination.tools;
    _railExpanded = true;
    _inspectorTab = WorkbenchInspectorTab.capabilities;
    notifyListeners();
  }

  void setAspect(WorkbenchAspectRatio value) {
    _aspect = value;
    notifyListeners();
  }

  void setTitleSafe(bool value) {
    _titleSafe = value;
    notifyListeners();
  }

  void setActionSafe(bool value) {
    _actionSafe = value;
    notifyListeners();
  }

  void togglePlaying() {
    _playing = !_playing;
    notifyListeners();
  }

  void stopPlaying() {
    if (!_playing) return;
    _playing = false;
    notifyListeners();
  }

  void seekToFrame(int frame) {
    final clamped = frame.clamp(0, _durationFrames);
    if (clamped == _playheadFrame) return;
    _playheadFrame = clamped;
    _playheadStepSerial++;
    notifyListeners();
  }

  void stepFrame(int delta) => seekToFrame(_playheadFrame + delta);

  void setMonitorZoom(double value) {
    _monitorZoom = value.clamp(0.25, 4);
    notifyListeners();
  }

  void selectInspectorTab(WorkbenchInspectorTab value) {
    _inspectorTab = value;
    notifyListeners();
  }

  void setNarrowZone(WorkbenchShellZone value) {
    _narrowZone = value;
    notifyListeners();
  }

  void selectClip(String clipId, {String? trackId}) {
    _push();
    _selectedClipId = clipId;
    if (trackId != null) {
      _selectedTrackId = trackId;
    } else {
      for (final track in _tracks) {
        if (track.clips.any((c) => c.id == clipId)) {
          _selectedTrackId = track.id;
          break;
        }
      }
    }
    notifyListeners();
  }

  void setSnapEnabled(bool value) {
    _push();
    _snapEnabled = value;
    notifyListeners();
  }

  void setKeyframesExpanded(bool value) {
    _keyframesExpanded = value;
    notifyListeners();
  }

  void setTimelineZoom(double value) {
    _timelineZoom = value.clamp(0.25, 4);
    notifyListeners();
  }

  void setTransform({
    double? scale,
    double? rotation,
    double? positionX,
    double? positionY,
    double? opacity,
    double? gainDb,
  }) {
    _push();
    _transform = _transform.copyWith(
      scale: scale,
      rotation: rotation,
      positionX: positionX,
      positionY: positionY,
      opacity: opacity,
      gainDb: gainDb,
    );
    notifyListeners();
  }

  bool clipHasChannel(AdmittedKeyframeChannel channel) {
    final clip = selectedClip;
    if (clip == null) return false;
    final time = _playheadFrame / fps;
    return clip.keyframes.any(
      (m) =>
          m.channel == channel && (m.timeSeconds - time).abs() * fps < 0.51,
    );
  }

  void toggleKeyframe(AdmittedKeyframeChannel channel) {
    final clip = selectedClip;
    if (clip == null) return;
    _push();
    final time = _playheadFrame / fps;
    final existing = [...clip.keyframes];
    final index = existing.indexWhere((m) {
      if (m.channel != channel) return false;
      if ((m.timeSeconds - time).abs() * fps >= 0.51) return false;
      if (channel == AdmittedKeyframeChannel.transform2d) {
        return m.resolvedTransformParam == _curveTransformParam;
      }
      return true;
    });
    if (index >= 0) {
      existing.removeAt(index);
    } else {
      final value = switch (channel) {
        AdmittedKeyframeChannel.opacity => _transform.opacity / 100,
        AdmittedKeyframeChannel.transform2d => _transform.scale / 100,
        AdmittedKeyframeChannel.gain => _transform.gainDb,
      };
      existing.add(
        AdmittedKeyframeMark(
          channel: channel,
          timeSeconds: time,
          value: value,
          interpolation: _defaultInterpolation,
          transformParam: channel == AdmittedKeyframeChannel.transform2d
              ? _curveTransformParam
              : null,
        ),
      );
    }
    _replaceClip(clip.copyWith(keyframes: existing));
    _keyframePulseSerial++;
    notifyListeners();
  }

  void upsertKeyframe({
    required AdmittedKeyframeChannel channel,
    required double value,
    AdmittedKeyframeInterpolation? interpolation,
    Transform2dParam? transformParam,
    double? timeSeconds,
  }) {
    final clip = selectedClip;
    if (clip == null) return;
    _push();
    final time = timeSeconds ?? (_playheadFrame / fps);
    final interp = interpolation ?? _defaultInterpolation;
    final existing = [...clip.keyframes];
    final index = existing.indexWhere((m) {
      if (m.channel != channel) return false;
      if ((m.timeSeconds - time).abs() * fps >= 0.51) return false;
      if (channel == AdmittedKeyframeChannel.transform2d) {
        return m.resolvedTransformParam ==
            (transformParam ?? _curveTransformParam);
      }
      return true;
    });
    final mark = AdmittedKeyframeMark(
      channel: channel,
      timeSeconds: time,
      value: value,
      interpolation: interp,
      transformParam: channel == AdmittedKeyframeChannel.transform2d
          ? (transformParam ?? _curveTransformParam)
          : null,
    );
    if (index >= 0) {
      existing[index] = mark;
    } else {
      existing.add(mark);
    }
    _replaceClip(clip.copyWith(keyframes: existing));
    _keyframePulseSerial++;
    notifyListeners();
  }


  void setMonitorLayer(WorkbenchLiveMonitorLayer layer) {
    _monitorLayer = layer;
    _selectionPulseSerial++;
    notifyListeners();
  }

  void setLiveLut(CubeLut lut, {String? id, String? label}) {
    _liveLut = lut;
    _liveLutId = id ?? lut.title;
    _liveLutLabel = label ?? lut.title;
    _monitorLayer = WorkbenchLiveMonitorLayer.filter;
    _selectionPulseSerial++;
    notifyListeners();
  }

  void clearLiveLut() {
    _liveLut = null;
    _liveLutId = null;
    _liveLutLabel = null;
    notifyListeners();
  }

  void setFilterStrength(double value) {
    _filterStrength = value.clamp(0.0, 1.0).toDouble();
    notifyListeners();
  }

  void setSplitCompare(double value) {
    _splitCompare = value.clamp(0.0, 1.0).toDouble();
    notifyListeners();
  }

  void setCompareOriginal(bool value) {
    _compareOriginal = value;
    notifyListeners();
  }

  void setPreviewTransitionKind(AdmittedTransitionKind kind) {
    _previewTransitionKind = kind;
    _monitorLayer = WorkbenchLiveMonitorLayer.transition;
    _followPlayheadTransition = false;
    _selectionPulseSerial++;
    notifyListeners();
  }

  void setPreviewTransitionTechnique(String technique) {
    setPreviewTransitionKind(liveTransitionKindOrThrow(technique));
  }

  void setLiveTransitionPreset(TransitionPreset preset) {
    setPreviewTransitionTechnique(preset.kind);
    _liveTransitionId = preset.id;
    if (preset.softness != null) {
      _lumaSoftness = preset.softness!.clamp(
        lumaWipeSoftnessMinPreview,
        lumaWipeSoftnessMaxPreview,
      );
    }
    if (preset.invert != null) _lumaInvert = preset.invert!;
    notifyListeners();
  }

  void setTransitionProgress(double value) {
    _transitionProgress = value.clamp(0.0, 1.0).toDouble();
    _followPlayheadTransition = false;
    notifyListeners();
  }

  void resetTransitionPreview() {
    _transitionProgress = 0;
    _transitionPreviewPlaying = false;
    _followPlayheadTransition = true;
    notifyListeners();
  }

  void setTransitionPreviewPlaying(bool value) {
    _transitionPreviewPlaying = value;
    if (value) {
      _monitorLayer = WorkbenchLiveMonitorLayer.transition;
      _followPlayheadTransition = false;
    }
    notifyListeners();
  }

  void setLumaSoftness(double value) {
    _lumaSoftness = value
        .clamp(lumaWipeSoftnessMinPreview, lumaWipeSoftnessMaxPreview)
        .toDouble();
    notifyListeners();
  }

  void setLumaInvert(bool value) {
    _lumaInvert = value;
    notifyListeners();
  }

  void setFollowPlayheadTransition(bool value) {
    _followPlayheadTransition = value;
    notifyListeners();
  }

  void setLiveCaptionStyle(CaptionStylePreset style) {
    _liveCaptionStyle = style;
    _captionOverlayVisible = true;
    _selectionPulseSerial++;
    notifyListeners();
  }

  void setCaptionPreviewText(String value) {
    _captionPreviewText = value;
    if (_liveCaptionStyle != null) _captionOverlayVisible = true;
    notifyListeners();
  }

  void setCaptionOverlayVisible(bool value) {
    _captionOverlayVisible = value;
    notifyListeners();
  }

  void setCurveChannel(AdmittedKeyframeChannel channel) {
    _curveChannel = channel;
    notifyListeners();
  }

  void setCurveTransformParam(Transform2dParam param) {
    _curveTransformParam = param;
    _curveChannel = AdmittedKeyframeChannel.transform2d;
    notifyListeners();
  }

  void setDefaultInterpolation(AdmittedKeyframeInterpolation value) {
    _defaultInterpolation = value;
    notifyListeners();
  }

  Future<void> applyPrefabAsset(
    PrefabAsset asset,
    PrefabAssetLoader loader,
  ) async {
    switch (asset.type) {
      case 'lutCube':
        final lut = await loader.loadLut(asset.id);
        setLiveLut(lut, id: asset.id, label: asset.label);
      case 'transitionPreset':
        final pack = await loader.loadTransitions();
        final preset = pack.presets.firstWhere((item) => item.id == asset.id);
        setLiveTransitionPreset(preset);
      case 'captionStyle':
        final pack = await loader.loadCaptionStyles();
        final style = pack.styles.firstWhere((item) => item.id == asset.id);
        setLiveCaptionStyle(style);
      default:
        _selectionPulseSerial++;
        notifyListeners();
    }
  }

  void splitSelected() {
    final clip = selectedClip;
    final track = selectedTrack;
    if (clip == null || track == null) return;
    if (track.locked) return;
    if (_playheadFrame <= clip.startFrame || _playheadFrame >= clip.endFrame) {
      return;
    }
    _push();
    final left = clip.copyWith(endFrame: _playheadFrame);
    final right = WorkbenchClip(
      id: '${clip.id}-split-$_revision',
      label: '${clip.label} B',
      startFrame: _playheadFrame,
      endFrame: clip.endFrame,
      keyframes: [
        for (final mark in clip.keyframes)
          if (mark.timeSeconds * fps >= _playheadFrame) mark,
      ],
      layerId: clip.layerId,
    );
    final nextClips = [
      for (final item in track.clips)
        if (item.id == clip.id) left else item,
      right,
    ]..sort((a, b) => a.startFrame.compareTo(b.startFrame));
    _replaceTrack(track.copyWith(clips: nextClips));
    _selectedClipId = left.id;
    notifyListeners();
  }

  void trimSelected({required bool fromIn, int frames = 15}) {
    final clip = selectedClip;
    final track = selectedTrack;
    if (clip == null || track == null || track.locked) return;
    _push();
    var start = clip.startFrame;
    var end = clip.endFrame;
    if (fromIn) {
      start = (start + frames).clamp(start, end - 1);
    } else {
      end = (end - frames).clamp(start + 1, end);
    }
    _replaceClip(clip.copyWith(startFrame: start, endFrame: end));
    notifyListeners();
  }

  void toggleTrackMute(String trackId) {
    final track = _trackById(trackId);
    if (track == null) return;
    if (track.locked) {
      lastTrackActionStatus = 'FIELD_LOCKED';
      notifyListeners();
      return;
    }
    lastTrackActionStatus = null;
    _push();
    _replaceTrack(track.copyWith(muted: !track.muted));
    final dispatcher = visualTrackMuteSoloDispatcher;
    if (dispatcher != null && track.isVisualKind) {
      final next = _trackById(trackId)!;
      dispatcher(trackId, muted: next.muted, solo: next.solo);
    }
    notifyListeners();
  }

  void toggleTrackSolo(String trackId) {
    final track = _trackById(trackId);
    if (track == null) return;
    if (track.locked) {
      lastTrackActionStatus = 'FIELD_LOCKED';
      notifyListeners();
      return;
    }
    lastTrackActionStatus = null;
    _push();
    _replaceTrack(track.copyWith(solo: !track.solo));
    final dispatcher = visualTrackMuteSoloDispatcher;
    if (dispatcher != null && track.isVisualKind) {
      final next = _trackById(trackId)!;
      dispatcher(trackId, muted: next.muted, solo: next.solo);
    }
    notifyListeners();
  }

  void toggleTrackLock(String trackId) {
    final track = _trackById(trackId);
    if (track == null) return;
    lastTrackActionStatus = null;
    _push();
    _replaceTrack(track.copyWith(locked: !track.locked));
    notifyListeners();
  }

  void toggleTrackVisible(String trackId) {
    final track = _trackById(trackId);
    if (track == null) return;
    lastTrackActionStatus = null;
    _push();
    _replaceTrack(track.copyWith(visible: !track.visible));
    notifyListeners();
  }

  /// 12D clip/layer alternatives. Pointer-drag is never required.
  void invokeAlternative(
    EditorActionKind action, {
    ActionInput input = ActionInput.list,
  }) {
    final layerActions = officialLayerAlternatives.toSet();
    final track = selectedTrack;
    final clip = selectedClip;
    final isLayer = layerActions.contains(action) &&
        !officialClipAlternatives.contains(action);
    final nodeId = isLayer
        ? (track?.layerId ?? _firstLayerId())
        : (clip?.id ?? _tracks.first.clips.first.id);
    if (nodeId == null) return;
    semanticTree.invoke(nodeId, action, input: input);
    switch (action) {
      case EditorActionKind.select:
        if (clip != null) selectClip(clip.id, trackId: track?.id);
      case EditorActionKind.jumpIn:
        if (clip != null) seekToFrame(clip.startFrame);
      case EditorActionKind.setIn:
        trimSelected(fromIn: true, frames: 1);
      case EditorActionKind.setOut:
        trimSelected(fromIn: false, frames: 1);
      case EditorActionKind.nudgeFrame:
        if (clip != null && track != null && !track.locked) {
          _push();
          _replaceClip(
            clip.copyWith(
              startFrame: clip.startFrame + 1,
              endFrame: clip.endFrame + 1,
            ),
          );
          notifyListeners();
        }
      case EditorActionKind.nudgeSample:
        if (clip != null && track != null && !track.locked) {
          // One audio sample at 48 kHz is smaller than a frame; honor the
          // action by recording it and leaving the frame grid unchanged.
          notifyListeners();
        }
      case EditorActionKind.toggleTrackLock:
        if (track != null) toggleTrackLock(track.id);
      case EditorActionKind.moveLayerUp:
        _nudgeTrackOrder(-1);
      case EditorActionKind.moveLayerDown:
        _nudgeTrackOrder(1);
      case EditorActionKind.numericTransform:
        selectInspectorTab(WorkbenchInspectorTab.transform);
      case EditorActionKind.trimEdge:
        trimSelected(fromIn: false, frames: 1);
      case EditorActionKind.split:
        splitSelected();
      case EditorActionKind.trim:
        trimSelected(fromIn: false);
      case EditorActionKind.save:
      case EditorActionKind.export:
      case EditorActionKind.confirm:
      case EditorActionKind.cancel:
        notifyListeners();
    }
  }

  void undo() {
    if (_panelSession != null || _undo.isEmpty) return;
    _redo.add(_capture());
    _restore(_undo.removeLast());
    notifyListeners();
  }

  void redo() {
    if (_panelSession != null || _redo.isEmpty) return;
    _undo.add(_capture());
    _restore(_redo.removeLast());
    notifyListeners();
  }

  String? _firstLayerId() {
    for (final track in _tracks) {
      if (track.layerId != null) return track.layerId;
    }
    return null;
  }

  WorkbenchTrack? _trackById(String id) {
    for (final track in _tracks) {
      if (track.id == id) return track;
    }
    return null;
  }

  void _nudgeTrackOrder(int delta) {
    final track = selectedTrack;
    if (track == null) return;
    final index = _tracks.indexWhere((t) => t.id == track.id);
    final next = index + delta;
    if (next < 0 || next >= _tracks.length) return;
    _push();
    final moved = [..._tracks];
    final item = moved.removeAt(index);
    moved.insert(next, item);
    _tracks = moved;
    notifyListeners();
  }

  void _replaceClip(WorkbenchClip clip) {
    _tracks = [
      for (final track in _tracks)
        if (track.clips.any((c) => c.id == clip.id))
          track.copyWith(
            clips: [
              for (final item in track.clips)
                if (item.id == clip.id) clip else item,
            ],
          )
        else
          track,
    ];
  }

  void _replaceTrack(WorkbenchTrack track) {
    _tracks = [
      for (final item in _tracks)
        if (item.id == track.id) track else item,
    ];
  }

  _Snapshot _capture() => _Snapshot(
    tracks: [
      for (final track in _tracks)
        track.copyWith(
          clips: [for (final clip in track.clips) clip.copyWith()],
          transitions: [...track.transitions],
        ),
    ],
    selectedClipId: _selectedClipId,
    selectedTrackId: _selectedTrackId,
    playheadFrame: _playheadFrame,
    transform: _transform,
    snapEnabled: _snapEnabled,
    keyframesExpanded: _keyframesExpanded,
  );

  void _restore(_Snapshot snap) {
    _tracks = snap.tracks;
    _selectedClipId = snap.selectedClipId;
    _selectedTrackId = snap.selectedTrackId;
    _playheadFrame = snap.playheadFrame;
    _transform = snap.transform;
    _snapEnabled = snap.snapEnabled;
    _keyframesExpanded = snap.keyframesExpanded;
  }

  void _push() {
    final active = _panelSession;
    if (active != null) {
      active.opCount += 1;
      return;
    }
    _undo.add(_capture());
    _redo.clear();
    _revision += 1;
  }
}

/// Default demo sequence used by the product shell and official tests.
List<WorkbenchTrack> officialWorkbenchFixture({double frameRate = 30}) {
  final fps = frameRate.round().clamp(1, 240);
  double seconds(int frame) => frame / fps;
  return [
    WorkbenchTrack(
      id: 'track-v1',
      kind: WorkbenchTrackKind.video,
      label: 'V1 Video',
      order: 0,
      clips: [
        WorkbenchClip(
          id: 'clip-v1-a',
          label: 'Hero open',
          startFrame: 0,
          endFrame: 120,
          keyframes: [
            AdmittedKeyframeMark(
              channel: AdmittedKeyframeChannel.opacity,
              timeSeconds: seconds(0),
              value: 0,
            ),
            AdmittedKeyframeMark(
              channel: AdmittedKeyframeChannel.opacity,
              timeSeconds: seconds(30),
              value: 1,
            ),
            AdmittedKeyframeMark(
              channel: AdmittedKeyframeChannel.transform2d,
              timeSeconds: seconds(45),
              value: 1,
            ),
          ],
        ),
        WorkbenchClip(
          id: 'clip-v1-b',
          label: 'Product detail',
          startFrame: 120,
          endFrame: 210,
        ),
        const WorkbenchClip(
          id: 'clip-v1-c',
          label: 'Close hold',
          startFrame: 210,
          endFrame: 300,
        ),
      ],
      transitions: const [
        WorkbenchTransitionMark(
          id: 'tx-v1-dissolve',
          kind: AdmittedTransitionKind.dissolve,
          startFrame: 108,
          endFrame: 132,
          leftClipId: 'clip-v1-a',
          rightClipId: 'clip-v1-b',
        ),
        WorkbenchTransitionMark(
          id: 'tx-v1-luma',
          kind: AdmittedTransitionKind.incomingLuma,
          startFrame: 198,
          endFrame: 222,
          leftClipId: 'clip-v1-b',
          rightClipId: 'clip-v1-c',
        ),
      ],
    ),
    WorkbenchTrack(
      id: 'track-v2',
      kind: WorkbenchTrackKind.overlay,
      label: 'V2 Overlay',
      order: 1,
      layerId: 'layer-v2',
      clips: const [
        WorkbenchClip(
          id: 'clip-v2-sticker',
          label: 'Star accent',
          startFrame: 60,
          endFrame: 200,
          layerId: 'layer-v2',
        ),
      ],
    ),
    const WorkbenchTrack(
      id: 'track-c1',
      kind: WorkbenchTrackKind.caption,
      label: 'C1 Captions',
      order: 2,
      clips: [
        WorkbenchClip(
          id: 'clip-c1-title',
          label: 'Title card',
          startFrame: 30,
          endFrame: 180,
        ),
      ],
    ),
    WorkbenchTrack(
      id: 'track-a1',
      kind: WorkbenchTrackKind.audio,
      label: 'A1 Audio',
      order: 3,
      clips: [
        WorkbenchClip(
          id: 'clip-a1-voice',
          label: 'Voice bed',
          startFrame: 0,
          endFrame: 300,
          keyframes: [
            AdmittedKeyframeMark(
              channel: AdmittedKeyframeChannel.gain,
              timeSeconds: seconds(0),
              value: 0,
            ),
          ],
        ),
      ],
    ),
  ];
}


const lumaWipeSoftnessMinPreview = 0.001;
const lumaWipeSoftnessMaxPreview = 0.5;

List<AdmittedKeyframeMark> _marksFor({
  required List<AdmittedKeyframeMark> marks,
  required AdmittedKeyframeChannel channel,
  Transform2dParam? param,
}) {
  return [
    for (final mark in marks)
      if (mark.channel == channel &&
          (param == null || mark.resolvedTransformParam == param))
        mark,
  ];
}

/// Evaluate admitted opacity, transform2d, and gain at a playhead.
LiveEvaluatedFrame evaluateLiveFrame({
  required List<WorkbenchTrack> tracks,
  required int playheadFrame,
  required double frameRate,
  required WorkbenchTransform transform,
  String? selectedClipId,
}) {
  final fps = frameRate.round().clamp(1, 240);
  final time = playheadFrame / fps;
  WorkbenchClip? covering({required bool Function(WorkbenchTrack) trackOk}) {
    WorkbenchClip? selected;
    WorkbenchClip? first;
    for (final track in tracks) {
      if (!trackOk(track)) continue;
      for (final clip in track.clips) {
        if (!clip.containsFrame(playheadFrame)) continue;
        first ??= clip;
        if (clip.id == selectedClipId) selected = clip;
      }
    }
    return selected ?? first;
  }

  final video = covering(
    trackOk: (t) =>
        t.kind == WorkbenchTrackKind.video ||
        t.kind == WorkbenchTrackKind.overlay,
  );
  final audio = covering(trackOk: (t) => t.kind == WorkbenchTrackKind.audio);
  final videoMarks = video?.keyframes ?? const <AdmittedKeyframeMark>[];
  final audioMarks = audio?.keyframes ?? const <AdmittedKeyframeMark>[];

  final opacity = interpolateAdmittedKeyframes(
    marks: _marksFor(marks: videoMarks, channel: AdmittedKeyframeChannel.opacity),
    timeSeconds: time,
    defaultValue: transform.opacity / 100,
  ).clamp(0.0, 1.0).toDouble();

  List<AdmittedKeyframeMark> xf(Transform2dParam param) => _marksFor(
    marks: videoMarks,
    channel: AdmittedKeyframeChannel.transform2d,
    param: param,
  );

  final scaleXKeys = xf(Transform2dParam.scaleX);
  final scaleYKeys = xf(Transform2dParam.scaleY);
  final uniform = scaleXKeys.isNotEmpty && scaleYKeys.isEmpty;
  final scaleX = interpolateAdmittedKeyframes(
    marks: scaleXKeys,
    timeSeconds: time,
    defaultValue: transform.scale / 100,
  );
  final scaleY = interpolateAdmittedKeyframes(
    marks: uniform ? scaleXKeys : scaleYKeys,
    timeSeconds: time,
    defaultValue: transform.scale / 100,
  );
  final translateX = interpolateAdmittedKeyframes(
    marks: xf(Transform2dParam.translateX),
    timeSeconds: time,
    defaultValue: transform.positionX,
  );
  final translateY = interpolateAdmittedKeyframes(
    marks: xf(Transform2dParam.translateY),
    timeSeconds: time,
    defaultValue: transform.positionY,
  );
  final rotationDeg = interpolateAdmittedKeyframes(
    marks: xf(Transform2dParam.rotationDeg),
    timeSeconds: time,
    defaultValue: transform.rotation,
  );
  final anchorX = interpolateAdmittedKeyframes(
    marks: xf(Transform2dParam.anchorX),
    timeSeconds: time,
    defaultValue: 0.5,
  );
  final anchorY = interpolateAdmittedKeyframes(
    marks: xf(Transform2dParam.anchorY),
    timeSeconds: time,
    defaultValue: 0.5,
  );
  final gainDb = interpolateAdmittedKeyframes(
    marks: _marksFor(marks: audioMarks, channel: AdmittedKeyframeChannel.gain),
    timeSeconds: time,
    defaultValue: transform.gainDb,
  );

  WorkbenchTransitionMark? active;
  double? autoP;
  for (final track in tracks) {
    for (final tx in track.transitions) {
      if (playheadFrame >= tx.startFrame && playheadFrame < tx.endFrame) {
        active = tx;
        final span = tx.endFrame - tx.startFrame;
        autoP = span <= 0
            ? 0.0
            : ((playheadFrame - tx.startFrame) / span).clamp(0.0, 1.0).toDouble();
      }
    }
  }

  return LiveEvaluatedFrame(
    opacity: opacity,
    translateX: translateX,
    translateY: translateY,
    scaleX: scaleX,
    scaleY: scaleY,
    rotationDeg: rotationDeg,
    anchorX: anchorX,
    anchorY: anchorY,
    gainDb: gainDb,
    activeTransition: active,
    autoTransitionProgress: autoP,
  );
}
