import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/l10n/accessibility_actions.dart';
import 'package:studio_editor_ui/l10n/semantic_tree.dart';
import 'package:studio_editor_ui/workbench_visual_language.dart';

/// Increment 4.30 official 12D clip/layer semantic-tree DEV interface.
/// This is not VoiceOver/TalkBack and does not mark I-055 complete.
/// The frozen Increment 3.82 suite is not rewritten.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('a complete clip/layer tree is ordered by track, order, and PTS', () {
    final tree = SemanticTree(
      nodes: [
        officialClipNode(id: 'clip-b', track: 1, order: 0, ptsMicros: 0),
        officialClipNode(id: 'clip-a', track: 0, order: 1, ptsMicros: 2000),
        officialClipNode(id: 'clip-c', track: 0, order: 0, ptsMicros: 0),
        officialLayerNode(id: 'layer-1', track: 2),
      ],
    );
    expect(tree.list.clips.map((c) => c.id).toList(), [
      'clip-c',
      'clip-a',
      'clip-b',
      'layer-1',
    ]);
    expect(tree.i055MarkedComplete, isFalse);
    expect(tree.realDeviceScreenReaderClaimed, isFalse);
    expect(tree.osAssistiveDeviceClaimed, isFalse);
    expect(tree.marketedLanguageQualityClaimed, isFalse);
    expect(tree.userVersion, 9);
  });

  test('a clip missing a 12D alternative is MISSING_CLIP_ALTERNATIVE', () {
    expect(
      () => SemanticTree(
        nodes: [
          officialClipNode(
            id: 'clip-x',
            actions: officialClipAlternatives
                .where((a) => a != EditorActionKind.nudgeSample)
                .toList(),
          ),
        ],
      ),
      code(missingClipAlternative),
    );
  });

  test(
    'a layer missing move-down or trim-edge is MISSING_LAYER_ALTERNATIVE',
    () {
      expect(
        () => SemanticTree(
          nodes: [
            officialLayerNode(
              id: 'layer-x',
              actions: const [
                EditorActionKind.moveLayerUp,
                EditorActionKind.numericTransform,
                EditorActionKind.trimEdge,
              ],
            ),
          ],
        ),
        code(missingLayerAlternative),
      );
    },
  );

  test('clip and layer alternatives are invocable from the keyboard and the list, not only by drag or pinch', () {
    final tree = SemanticTree(
      nodes: [
        officialClipNode(id: 'clip-1'),
        officialLayerNode(id: 'layer-1', track: 1),
      ],
    );
    for (final action in officialClipAlternatives) {
      tree.invoke('clip-1', action, input: ActionInput.keyboard);
      tree.invoke('clip-1', action, input: ActionInput.list);
    }
    for (final action in officialLayerAlternatives) {
      tree.invoke('layer-1', action, input: ActionInput.keyboard);
      tree.invoke('layer-1', action, input: ActionInput.list);
    }
    expect(
      () => tree.invoke(
        'clip-1',
        EditorActionKind.nudgeSample,
        input: ActionInput.pointerDrag,
      ),
      code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => SemanticTree(
        nodes: [officialClipNode(id: 'clip-1')],
        pinchDragIsRequired: true,
      ),
      code(pinchDragRequired),
    );
    expect(
      () => SemanticTree(
        nodes: [officialClipNode(id: 'clip-1')],
        actions: AccessibilityActionMap(
          keyboard: const {},
          list: officialAlternativeActionSet(),
        ),
      ).invoke('clip-1', EditorActionKind.split, input: ActionInput.list),
      code(dragOnlyAction),
    );
  });

  test('a clip error must expose a message or code; color-only is refused', () {
    final ok = SemanticTree(
      nodes: [
        officialClipNode(
          id: 'clip-err',
          errorCode: 'TRACK_LOCKED',
          errorMessageKey: 'workbench.error',
        ),
      ],
    );
    expect(ok.list.clips.single.hasErrorText, isTrue);
    expect(
      () => SemanticTree(
        nodes: [officialClipNode(id: 'clip-err', colorOnlyError: true)],
      ),
      code(colorOnlyError),
    );
  });

  test('en, zh-Hans, and the RTL fixture look up the new alternative keys', () {
    final tree = SemanticTree(nodes: [officialClipNode(id: 'clip-1')]);
    final bundle = LocaleBundle();
    expect(
      tree.label(bundle, EditorActionKind.nudgeSample, locale: localeEn),
      'Nudge one audio sample',
    );
    expect(
      tree.label(bundle, EditorActionKind.moveLayerDown, locale: localeZhHans),
      '下移图层',
    );
    expect(
      tree.label(bundle, EditorActionKind.trimEdge, locale: localeArRtlFixture),
      'قص الحافة',
    );
    expect(bundle.marketedLanguageAdvertised, isFalse);
  });
}
