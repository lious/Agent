# s12d clip/layer semantic-tree component interface v1 (Increment 4.30)

Status: official PLAN plus a DEV/interface implementation slice.
Base `5318d2dd1cffd2d350aee87bb02d639686e62a55` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

12D already names `EditorSemantics` / `SemanticNode` and requires a
timeline list alternative so that clip and layer operations do not
depend on pinch-drag. Increment 3.82 officialized `SemanticNode`,
`TimelineListAlternative`, and keyboard/list paths for
split/trim/save/export, and a fixture node may already *list* layer
numeric actions. It did not land a component interface that
*requires* the 12D clip/layer alternative set and invokes those
actions without pinch-drag. This increment fills that missing
component contract and DEV bindings. It does not invent an unrelated
widget toolkit, does not rewrite `foundation_app_test.dart` or the
frozen Increment 3.82 / 2.22 suites, and does not mark I-055
complete.

## Sources

- 12D `EditorSemantics`: `SemanticNode{id,role,labelKey,valueText,enabled,actions[]}`.
  The timeline alternative list is ordered by track / order / PTS.
  Each clip exposes select, jump-in, precise in/out time input,
  nudge one frame or one audio sample, track lock, and an error
  description. Each layer exposes move up, move down, numeric
  transform, and edge-trim controls. Pinch-drag must not be the
  only path.
- Increment 3.82: `LocaleBundle`, `AccessibilityActionMap`,
  `TimelineListAlternative`, `KeyboardFocusSession`, and the
  I-025 `WorkbenchVisualAuditor` composition. English and
  Simplified Chinese are the first copy set; `ar` is an RTL
  fixture only.

## E1 — scope and non-claims

This is not a VoiceOver/TalkBack qualification, not an OS
assistive-device pass, not marketed language quality, and not a
pixel editor. I-055 stays planned. Real-device screen-reader and
user-usability testing remain human tests per 12D. Increments
2.22 and 3.82 are not requalified. `user_version` stays 9.
Counts stay 0/62/12/13.

## E2 — official component interface

`SemanticTree` in `packages/studio_editor_ui` composes the already
official `SemanticNode` and `TimelineListAlternative` types.

- A clip node must expose `select`, `jumpIn`, `setIn`, `setOut`,
  `nudgeFrame`, `nudgeSample`, and `toggleTrackLock`. A missing
  action is `MISSING_CLIP_ALTERNATIVE`.
- A layer node must expose `moveLayerUp`, `moveLayerDown`,
  `numericTransform`, and `trimEdge`. A missing action is
  `MISSING_LAYER_ALTERNATIVE`.
- Those alternatives, and the already-official key actions
  split/trim/save/export, must be invocable from the keyboard and
  from the list. A drag-only or pinch-drag-only path is
  `DRAG_ONLY_ACTION` or `PINCH_DRAG_REQUIRED`.
- The list stays sorted by track, then order, then PTS.
- When a clip reports an error, a machine-readable `errorCode`
  and/or `errorMessageKey` (or plain `valueText`) must stay
  visible. A color-only error is `COLOR_ONLY_ERROR`.
- Locale labels for the newly required keys (`action.nudgeSample`,
  `action.moveLayerDown`, `action.trimEdge`) exist in en, zh-Hans,
  and the `ar` RTL fixture, and are looked up through `LocaleBundle`
  with stable keys and typed args. This does not advertise `ar` as
  a marketed language pack.

`i055MarkedComplete`, `realDeviceScreenReaderClaimed`,
`osAssistiveDeviceClaimed`, and `marketedLanguageQualityClaimed`
stay false.

## E3 — deferred

integration_test / real-device screen-reader runs, marketed
language packs beyond en and zh-Hans, and a FoundationApp pixel
rewrite of the semantic tree remain out of this slice.
