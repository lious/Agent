# Increment 4.73 evidence — editor AI workbench action execution

Timezone: Asia/Shanghai (UTC+8).

This directory records the editor business-layer and UI wiring for AI
workbench action execution after catalog preflight. No weights or
tokens are stored here. V-017 stays unpinned and blocked.

## Artifacts

- `contract.json`
- `reviews.md` — plan binding, acceptance gates, non-claims

## Dart

`EditorAiActionController`, `EditorAiActionRunner`, and
`AiWorkbenchActionPanel` in
`packages/studio_editor_ui/lib/ai_workbench_actions.dart`.

Desktop Linux bindings live only in
`apps/studio_demo/lib/linux_ai_action_runner.dart`.
