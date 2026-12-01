# Increment 4.74 evidence — desktop full runtime and gated-channel wiring

Timezone: Asia/Shanghai (UTC+8).

This directory records the desktop Linux workbench wiring for all
twelve official packs, V-025 offline multimodal ingest, and the
desktop `GatedDownloadAuthChannel` callback. No weights or tokens are
stored here. V-017 stays unpinned and blocked. V-025 stays planned.

## Artifacts

- `contract.json`
- `reviews.md` — plan binding, acceptance gates, non-claims

## Dart

`LinuxEditorAiActionRunner` and `LinuxGatedDownloadBridge` live only
in `apps/studio_demo`. The web-safe catalog gained the
`offlineMultimodalIngest` capability entry.
