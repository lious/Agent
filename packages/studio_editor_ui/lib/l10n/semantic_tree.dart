import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/l10n/accessibility_actions.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// DEV 12D clip/layer semantic-tree component interface.
/// This is not a pixel widget API, not VoiceOver/TalkBack, and not a
/// real-device qualification. I-055 stays planned.
const missingClipAlternative = 'MISSING_CLIP_ALTERNATIVE';
const missingLayerAlternative = 'MISSING_LAYER_ALTERNATIVE';
const pinchDragRequired = 'PINCH_DRAG_REQUIRED';

const officialClipAlternatives = <EditorActionKind>[
  EditorActionKind.select,
  EditorActionKind.jumpIn,
  EditorActionKind.setIn,
  EditorActionKind.setOut,
  EditorActionKind.nudgeFrame,
  EditorActionKind.nudgeSample,
  EditorActionKind.toggleTrackLock,
];

const officialLayerAlternatives = <EditorActionKind>[
  EditorActionKind.moveLayerUp,
  EditorActionKind.moveLayerDown,
  EditorActionKind.numericTransform,
  EditorActionKind.trimEdge,
];

const clipLayerLabelKeys = <EditorActionKind, String>{
  EditorActionKind.nudgeSample: 'action.nudgeSample',
  EditorActionKind.moveLayerDown: 'action.moveLayerDown',
  EditorActionKind.trimEdge: 'action.trimEdge',
  EditorActionKind.moveLayerUp: 'action.moveLayerUp',
  EditorActionKind.nudgeFrame: 'action.nudgeFrame',
  EditorActionKind.setIn: 'action.setIn',
  EditorActionKind.setOut: 'action.setOut',
};

Set<EditorActionKind> officialAlternativeActionSet() => {
  ...keyActions,
  ...officialClipAlternatives,
  ...officialLayerAlternatives,
};

final class SemanticTree {
  SemanticTree({
    required List<SemanticNode> nodes,
    AccessibilityActionMap? actions,
    this.pinchDragIsRequired = false,
  }) : list = TimelineListAlternative(nodes),
       actions =
           actions ??
           AccessibilityActionMap(
             keyboard: officialAlternativeActionSet(),
             list: officialAlternativeActionSet(),
             pointerDrag: const {},
           ) {
    if (pinchDragIsRequired) {
      throw const StudioException(pinchDragRequired, 'pinch');
    }
    for (final node in list.clips) {
      _requireAlternatives(node);
    }
  }

  final TimelineListAlternative list;
  final AccessibilityActionMap actions;
  final bool pinchDragIsRequired;

  bool get i055MarkedComplete => false;
  bool get realDeviceScreenReaderClaimed => false;
  bool get osAssistiveDeviceClaimed => false;
  bool get marketedLanguageQualityClaimed => false;
  int get userVersion => 9;

  void _requireAlternatives(SemanticNode node) {
    if (node.role == SemanticRole.clip) {
      for (final action in officialClipAlternatives) {
        if (!node.actions.contains(action)) {
          throw StudioException(
            missingClipAlternative,
            '${node.id}.${action.name}',
          );
        }
      }
      if (node.colorOnlyError ||
          ((node.errorCode != null || node.errorMessageKey != null) &&
              !node.hasErrorText)) {
        throw StudioException(colorOnlyError, node.id);
      }
    }
    if (node.role == SemanticRole.layer) {
      for (final action in officialLayerAlternatives) {
        if (!node.actions.contains(action)) {
          throw StudioException(
            missingLayerAlternative,
            '${node.id}.${action.name}',
          );
        }
      }
    }
  }

  void invoke(
    String nodeId,
    EditorActionKind action, {
    required ActionInput input,
  }) {
    final node = list.clips.firstWhere(
      (n) => n.id == nodeId,
      orElse: () => throw StudioException('INVALID_ID', nodeId),
    );
    if (!node.actions.contains(action) && !keyActions.contains(action)) {
      throw StudioException('UNSUPPORTED_EDIT_TECHNIQUE', action.name);
    }
    actions.invoke(action, input: input);
  }

  /// Looks up newly required alternative labels. [ar] is an RTL fixture
  /// only and is not advertised as a marketed language pack.
  String label(
    LocaleBundle bundle,
    EditorActionKind action, {
    String? locale,
    Map<String, String> args = const {},
  }) {
    final key = clipLayerLabelKeys[action] ?? 'action.${action.name}';
    return bundle.message(key, locale: locale, args: args);
  }
}

SemanticNode officialClipNode({
  required String id,
  int track = 0,
  int order = 0,
  int ptsMicros = 0,
  String? errorCode,
  String? errorMessageKey,
  String valueText = '',
  bool colorOnlyError = false,
  List<EditorActionKind>? actions,
}) {
  return SemanticNode(
    id: id,
    role: SemanticRole.clip,
    labelKey: 'action.select',
    track: track,
    order: order,
    ptsMicros: ptsMicros,
    errorCode: errorCode,
    errorMessageKey: errorMessageKey,
    valueText: valueText,
    colorOnlyError: colorOnlyError,
    actions: actions ?? officialClipAlternatives,
  );
}

SemanticNode officialLayerNode({
  required String id,
  int track = 0,
  List<EditorActionKind>? actions,
}) {
  return SemanticNode(
    id: id,
    role: SemanticRole.layer,
    labelKey: 'action.moveLayerUp',
    track: track,
    actions: actions ?? officialLayerAlternatives,
  );
}
