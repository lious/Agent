# Increment 4.75 evidence — AI project writeback and undo

Timezone: Asia/Shanghai (UTC+8).

This directory records the official-document writeback of succeeded
workbench AI outcomes, with single-transaction undo and redo. No
weights or tokens are stored here. V-017 stays unpinned and blocked.
V-025 stays planned.

## Artifacts

- `contract.json`
- `reviews.md` — plan binding, acceptance gates, non-claims

## Dart

`EditorAiWritebackController` and `ProjectCommandPort` in
`packages/studio_editor_ui/lib/ai_project_writeback.dart`, mounted
from `AiWorkbenchActionPanel`, `FoundationApp`, and `WebStudioApp`.
