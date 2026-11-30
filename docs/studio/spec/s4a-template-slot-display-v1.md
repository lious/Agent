# s4a TemplateSlot safeRect / license / pin-upgrade display DEV API v1 (Increment 3.89)

Status: official PLAN plus a DEV/interface implementation slice.
Base 00850f4464845d9bd8f24e4966d47964b6b71772 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the already
written 4A TemplateSlot safeRect, license, and pin-upgrade presentation
constraints, then lands display-only DEV bindings. Sources: Studio
美术设计功能规划 (prefab domain: 「按 4A 写资产种类、槽位绑定与安全区
safeRect、授权与 pin 升级的设计约束，并标清三族样例只是设计范本」),
s4a (safeRect位于模板画布内; 选用不代表可公开再分发; 无授权素材不能打入
共享模板; 发布新版本不改变旧项目pin; 升级三方比较base/local/new，冲突
逐项确认; 未知模板元数据不影响已物化图层渲染，但禁升级/重绑; 原创
photo-card、paper-collage、brand-card 三族只是设计样例，不是必须先完成
贴纸产品), and the 3.42 gap audit (I-026 templates/library already
landed and must not be relabelled as a new first slice).

It is not an ImageDocument operator, not I-004 attach, not V-003 GPU
qualification, not a pixel Flutter widget tree, and not a
FoundationApp four-zone rewrite. It does not mark I-026 complete.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize downloading
production weights, opening a real inference, HDR/LUT, or glTF
runtime, inventing ImageDocument operators, or claiming real-device,
paid-API, or store-release acceptance.

`TemplatePrefabDisplay`:

- `presentPack(pack)` presents each TemplateSlot's id, kind, required
  flag, fit, binding layer, and `safeRect` as `[x, y, width, height]`
  in pack-canvas coordinates. A rect is inside the canvas only when
  `x >= 0`, `y >= 0`, `width > 0`, `height > 0`, `x + width <= canvas
  width`, and `y + height <= canvas height`. An out-of-canvas or
  non-positive rect is flagged; it is never silently clamped or
  presented as a valid safe area
- official photo-card, paper-collage, and brand-card families remain
  design samples and are not presented as a sticker product
- `presentLicense(rights)` presents rights id, allowed uses, and
  whether the material is redistributable. Selecting or pinning a
  graphic is not a redistribution grant. Portrait materials are
  labelled along PortraitRights and ordinary materials along Rights;
  this slice does not open a portrait-rights runtime. Embedding into
  a shared template without a redistributable right is refused
- `presentPinUpgrade(head, projectPins, threeWay, metadataRecognized)`
  presents that publishing a new head does not move other project
  pins. Only an explicit upgrade of a named project would move that
  pin. Three-way `base` / `local` / `new` disagreements are listed
  as conflicts that require per-item confirmation. This slice does
  not apply the upgrade or write an ImageDocument
- unknown template metadata does not retract already-materialized
  layers from the display, but upgrade and rebind are refused
- does not invent ImageDocument operators, does not open I-004
  attach, does not write ProjectDocument, and `user_version` stays 9
- does not invent a semantic-tree widget API or rewrite
  FoundationApp into finished four-zone chrome
- I-035, I-055, I-059, I-061, FilmCraft mapping, Look/three-view
  preview, play visual vocabulary, and VoiceProfile display are not
  reopened. I-049 / I-050 runtimes stay closed

## P2 — errors

- `SAFE_RECT_OUTSIDE_CANVAS` — a caller claims an out-of-canvas or
  non-positive `safeRect` is inside the pack canvas, or asks this
  display to silently clamp it
- `SELECTION_IS_NOT_REDISTRIBUTION` — selecting or pinning a graphic
  is presented as a public redistribution grant
- `PIN_UPGRADE_REQUIRES_EXPLICIT_CONFIRMATION` — a new head is
  claimed to move other project pins automatically, a three-way
  conflict is auto-resolved, or this display slice is asked to apply
  the upgrade
- `RIGHTS_REQUIRED` — already admitted: a shared-template embed is
  requested without a redistributable right
- `UNKNOWN_TEMPLATE` — already admitted: upgrade or rebind against
  unrecognized template metadata
- `TEMPLATE_VERSION_CONFLICT` — already admitted: a three-way
  disagreement is treated as already merged
- `GRAPHIC_IN_USE` — already admitted: a pinned version cannot be
  removed while a project still references it

## P3 — tests

1. Official catalog slots present `safeRect` inside the pack canvas;
   kind, required, and fit are shown; an out-of-canvas rect is
   flagged and silent clamping is refused.
2. Selection is not redistribution; a shared embed without a
   redistributable right is `RIGHTS_REQUIRED`; portrait versus
   ordinary is a display label only.
3. After a head `@2` is published, projects P and Q remain at `@1`;
   only an explicit upgrade of Q would move Q; an implicit upgrade
   of P is refused.
4. Three-way base/local/new conflicts require confirmation; this
   slice does not apply the upgrade; unknown template metadata
   refuses upgrade and rebind without inventing operators or writing
   a ProjectDocument.
5. Official families are not a sticker product; no widget tree or
   FoundationApp rewrite; I-004 stays unopened. Frozen I-026
   template and graphics-library suites are re-run and not rewritten.

## P4 — landing

I-026 remains partial and is not marked complete. I-004 attach,
V-003, the Flutter component tree, and s4b `referenceColor` /
`localLight` / `classicComic` operators stay unopened. The I-037
remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is kept.
Counts stay 0/62/12/13.
