# ADR 0314 — Workbench product chrome and 12D clip/layer semantic-tree interfaces

Status: accepted Increment 4.30 plan plus DEV/interface implementation.
Base `5318d2dd1cffd2d350aee87bb02d639686e62a55` was clean and matched
origin/feat/studio-foundation-20261125 before editing.
Follow [s1 workbench product-chrome component interface v1](../studio/spec/s1-workbench-product-chrome-v1.md)
and [s12d clip/layer semantic-tree component interface v1](../studio/spec/s12d-clip-layer-semantic-tree-v1.md).

t174u asked to turn already-planned art and UI gaps into implementable
component contracts, then land Linux/Web-verifiable interfaces, without
inventing product surfaces outside the four existing plans (engineering
specification, crew/LARP design page, art-design plan, and the
client-side implementation plan). Increment 2.22 officialized only the
12D workbench *visual-language constraint* and explicitly was not a
component API. Increment 3.82 officialized LocaleBundle / action maps /
a timeline list alternative for split/trim/save/export, but not a
component that requires the 12D clip/layer alternative set. Increment
3.86 already officialized the Look / three-view DEV preview API, and
Increment 3.87 already officialized the role-card / scene-marker /
script-binding vocabulary. Those two contracts are not reopened or
replaced here.

## Decision

1. `WorkbenchProductChrome` is the missing component interface for the
   already-planned finished workbench chrome: §1 four zones plus a
   persistent session sidebar, 8H/8J shot-list fields and marketing /
   display / story / script *entries*, and the Increment 2.22 12D
   auditor. The Linux command workbench may be declared only in the
   timeline or export zone. An Agent suggestion cannot auto-apply
   (`AGENT_IMPLICIT_AUTHORITY`). A paid phase cannot start while listed
   shots are unconfirmed (`UNCONFIRMED_PAID_START`). FoundationApp is
   not rewritten into a four-zone product UI, and the DEV object does
   not claim finished product chrome.
2. `SemanticTree` is the missing 12D clip/layer semantic-tree component
   interface. Clips must expose select, jump-in, precise in/out, nudge
   frame, nudge sample, and track lock. Layers must expose move up,
   move down, numeric transform, and edge trim. Those alternatives are
   invocable from the keyboard and the list; a drag-only or pinch-drag
   path is refused. A clip error cannot be color-only. I-055 stays
   planned; this is not VoiceOver/TalkBack or marketed language quality.
3. Role-card / scene-marker vocabulary (Increment 3.87) and Look /
   three-view preview (Increment 3.86) already have official component
   contracts and DEV bindings. This increment does not invent a new
   play product, does not open I-038 / PlayRecipe / RTC / schema v10,
   and does not open I-061, V-026=gltf-preview, or NeRF/3DGS.
4. I-025 remainingAcceptance stays 「恢复最后durable编辑；导出通过I-024。」
   InversePatch kind stays `restoreSnapshot`. `user_version` stays 9.
   The frozen Increment 2.22 / 3.82 / 3.86 / 3.87 suites and
   `foundation_app_test.dart` are not rewritten.

## Consequences

A later Flutter slice may bind these slots to pixels after that
surface is officially opened. This increment does not open it, does
not download production weights, and does not claim real-device,
paid-API, OS assistive, screen-reader, or store-release acceptance.
Counts stay 0/62/12/13. `fullTasksCompleted` stays 0.
