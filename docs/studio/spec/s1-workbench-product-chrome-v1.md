# s1 workbench product-chrome component interface v1 (Increment 4.30)

Status: official PLAN plus a DEV/interface implementation slice.
Base `5318d2dd1cffd2d350aee87bb02d639686e62a55` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment writes the missing *implementable component interface*
for the already-planned finished workbench chrome, then lands DEV
bindings that Linux/Web unit tests can execute. It does not rewrite
FoundationApp into a new four-zone Flutter widget tree, does not
invent a visual-token API, and does not claim that the Linux command
workbench is finished product UI.

## Sources (already written; not a new product surface)

- Engineering specification §1: four collaboration zones in order —
  Brief/剧本 → 故事板/素材候选 → 图片画布/多轨时间线 → 导出/工程归档 —
  with a persistent session sidebar through all four. The user may
  start from natural language or edit fully by hand. An Agent may
  only suggest and produce candidates; it must not take implicit
  highest authority over the user editor.
- 8H / 8J: Flutter is the form / shot-list / approval / candidate
  surface. The four vertical workbench *entries* are marketing,
  display, story, and script. A shot list shows purpose, character,
  action, media route, time budget, sound, and fact source. The next
  paid phase must not start until the user has confirmed the shots.
- 12D and Increment 2.22 `WorkbenchVisualAuditor`: 48 logical-pixel
  touch targets, WCAG AA 4.5:1, 200% type scale with Confirm/Cancel
  still hittable, errors not color-only, reduced motion stops
  autoplay and flicker preview but must not strip authored program
  motion, progress is announced by phase, a late Agent result must
  not steal focus.
- Art-design plan (Studio 美术设计功能规划): I-025 is a
  timeline/Inspector vertical slice, not finished visual language.
  The Linux command workbench can issue already-admitted commands
  and is not finished product UI. Increment 2.22 already wrote the
  visual-language *constraint* chapter and said it was not a
  component API. This increment is the follow-up component contract
  for that already-planned chrome, not a new chrome invention.

## E1 — scope and non-claims

t174u authorizes filling the named art/UI contract gaps and landing
Linux/Web-verifiable interfaces inside the four existing plans.
This increment does not invent an unrelated product surface, a
sticker product, a new play product, ImageDocument, I-026, I-038,
PlayRecipe, RTC, or schema v10. FoundationApp is not rewritten into
the four-zone product UI. I-025 remainingAcceptance stays
「恢复最后durable编辑；导出通过I-024。」 I-025 stays partial.
I-055 stays planned. I-061 stays planned. The V-026=gltf-preview
gate stays unmet. NeRF/3DGS stay closed. Increments 3.82, 3.86,
and 3.87 are not requalified. `user_version` stays 9. InversePatch
kind stays `restoreSnapshot`. Counts stay 0/62/12/13.
`fullTasksCompleted` stays 0. Real-device, paid-API, OS assistive,
screen-reader, and store-release acceptance are not claimed.

## E2 — official component slots

`WorkbenchProductChrome` in `packages/studio_editor_ui` is the DEV
component interface. It validates a declared chrome catalog; it is
not a pixel widget tree.

Official zone order (ids already used by Increment 2.22):

1. `sessionSidebar` — persistent; present in every layout.
2. `briefScript` — Brief / script.
3. `storyboardCandidates` — storyboard / media candidates.
4. `timelineCanvas` — image canvas / multi-track timeline.
5. `exportArchive` — export / project archive.

Required regions:

| Zone | Required region ids |
| --- | --- |
| sessionSidebar | `session`, `progressPhase`, `agentSuggestion` |
| briefScript | `briefForm`, `scriptEntry` |
| storyboardCandidates | `candidateShelf`, `shotList`, `approval` |
| timelineCanvas | `commandWorkbench`, `inspector`, `timelineListAlternative`, `imageCanvas` |
| exportArchive | `save`, `export`, `confirm`, `cancel` |

The Linux command workbench is a command surface and may be declared
only in `timelineCanvas` or `exportArchive`. Declaring it in another
zone is `COMMAND_WORKBENCH_ZONE_FORBIDDEN`. A missing required
region is `ZONE_REGION_MISSING`. An unknown zone id is `INVALID_ID`.

`shotList` must carry the official 8H fields: `purpose`, `character`,
`action`, `mediaRoute`, `timeBudget`, `sound`, `factSource`. A
missing field is `SHOT_LIST_FIELD_MISSING`.

The four 8J vertical workbench entries — `marketing`, `display`,
`story`, `script` — are *entries* into already-planned workbenches.
They are not an 8L PlayRecipe compiler and not a new play product.

An Agent suggestion is recorded on `agentSuggestion` and stays
unapplied until the user confirms it. Auto-applying a suggestion is
`AGENT_IMPLICIT_AUTHORITY`. Starting a paid phase while any listed
shot is unconfirmed is `UNCONFIRMED_PAID_START`.

The declared chrome must also pass `WorkbenchVisualAuditor` (48 lu,
contrast, 200% Confirm/Cancel, not color-only errors, reduced-motion
preview/autoplay stopped, program motion retained, phase-only
progress, no late-result focus steal).

`foundationAppRewritten`, `finishedProductUiClaimed`,
`playRecipeInvented`, `i055MarkedComplete`, `i061MarkedComplete`,
`v026GltfPreviewClaimed`, `nerfOr3dgsOpened`, and
`realDeviceScreenReaderClaimed` stay false.

## E3 — deferred

A FoundationApp four-zone widget rewrite, real-device screen-reader
and usability qualification, marketed language packs beyond en and
zh-Hans, I-038 workflow compilation, I-026 templates, I-061/V-026
runtime preview, and paid generation remain out of this slice.
