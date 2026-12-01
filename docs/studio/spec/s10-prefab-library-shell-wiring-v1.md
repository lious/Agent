# S10 — Prefab library shell wiring v1

Increment 4.94 / ADR 0377. Honesty badge: `code-layer prefab library shell wiring`.

## Creation hub 「模板玩法」

- Entry: mid-layer shortcut `creation-hub-tool-templates`, top / bottom
  「模板」 navigation, and section `CreationHubSection.templates`.
- The section hosts `CreationHubTemplateGallery` (`creation-hub-templates-gallery`),
  which loads `packages/studio_prefab_assets` through `PrefabAssetLoader`.
- Default lane is the twelve official `playCover` assets with 16:9 PNG
  previews (`meta.png`), subcategory labels, and keyword search.
- Users may switch to 滤镜 / 贴纸 / 花字 / 转场 / 示例角色 / 应用视觉 / 全部.
- 「使用模板创作」 (`prefab-apply-<id>` on a play cover) creates a
  `CreationDraft` with `kind=template`, `prefabId`, and `prefabLabel`,
  then opens `DesktopWorkbenchShell`. The session auto-mounts that
  template as an applied prefab.

## Workbench left media drawer

- Desktop widths show `WorkbenchPrefabMediaPane` (`workbench-prefab-media-pane`)
  in the left column. Compact widths expose the same pane behind a
  「素材」 tab (`workbench-compact-media-tab`).
- Category tabs: 滤镜, 贴纸, 花字, 转场, 模板, 全部. Search,
  subcategory chips, LUT swatches, sticker / cover PNG thumbs, and
  caption lettering previews are the 4.93 browser, not a second catalog.
- 「应用到工程」 records `DesktopWorkbenchSession.applyPrefab` against
  the selected clip when one is selected, otherwise the project.
- `removePrefab` and session `undo` / `redo` reverse apply and remove.
- Applied prefabs are listed in `workbench-applied-prefabs` (preview
  status bar and right drawer) and summarized on
  `workbench-timeline-applied`. A mounted play cover is also labeled
  by `workbench-mounted-template`.

## Non-goals

Settings, diagnostics, and compliance stay out of the home screen.
I-055 / I-061 / I-035 / I-036 / I-026 / V-026 stay unfinished.
No `dart:io`. No `build/` or model weights. FoundationApp and
WebStudioApp constructors stay unchanged.
