# ADR 0377 — Prefab library shell wiring

## Status

Accepted for Increment 4.94 (t227u). This increment wires the official
4.93 packable prefab library (191 registry entries) into the
Increment 4.91 creation hub 「模板玩法」 area and the four-zone
workbench left media drawer, with a real apply / remove path that is
part of `DesktopWorkbenchSession` undo and redo. It does not rewrite
`FoundationApp` or `WebStudioApp` constructors, does not tile
settings, diagnostics, or compliance panels on the home screen, does
not mark I-055 / I-061 / I-035 / I-036 / I-026 / V-026 complete, and
does not claim store, paid-API, or real-device acceptance.

## Context

Increment 4.91 landed a creation hub whose 「模板玩法」 shortcut only
switched a placeholder scene-button strip, and a workbench whose left
「素材」 pane was a static label. Increment 4.92–4.93 landed an
original CC0 prefab pack and a Web-safe `PrefabAssetBrowser`, but the
pack was not yet reachable from the product shell.

## Decision

1. The creation-hub templates section hosts `CreationHubTemplateGallery` and loads the official
   `PrefabRegistry` through `PrefabAssetLoader` (`AssetBundle` only)
   and shows the twelve 16:9 play covers with PNG previews, plus
   filters for LUT / sticker / caption / transition / look / app
   visuals. 「使用模板创作」 creates a real `CreationDraft` that stores
   the prefab id and label, opens the four-zone workbench, and auto-
   mounts that template on the session.
2. The workbench left media pane hosts `PrefabAssetBrowser` with
   Chinese category tabs (滤镜 / 贴纸 / 花字 / 转场 / 模板 / 全部),
   the 4.93 search and subcategory chips, and an 「应用到工程」 action
   that records an `AppliedPrefab` on the current project or selected
   clip. Applied items are visible in the preview status bar, the
   right-hand drawer, and the timeline, and are pushed onto the
   existing undo / redo stack (`Cmd`/`Ctrl+Z` and Shift+Z).
3. `StudioPlatformUxProfile` placement, 4.90 visual theme rules, and
   existing widget keys remain. New constructors only add optional
   named arguments. `apps/studio_demo` and `apps/studio_web` receive
   the pack through the existing `studio_editor_ui` →
   `studio_prefab_assets` `flutter.assets` dependency. New libraries
   do not import `dart:io`.

## Non-claims and frozen leftovers

Official remainingAcceptance strings stay verbatim. I-055, I-061, and
I-035 stay planned. I-045 stays partial. Counts stay 0 complete / 62
partial / 12 planned / 13 blocked. XD counts stay 0 / 8 / 1 / 1.
`LICENSE.core` and SQLite `user_version = 9` are untouched. This is a
code-layer shell wiring slice, not a claim that typography, Schema
v10, I-004 attach, HDR appearance, GPU PBR, or marketed language
quality are complete.

Official leftover strings (verbatim):

- I-025: 恢复最后durable编辑；导出通过I-024。
