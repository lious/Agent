# ADR 0373 — Dark editing-bay visual theme for Increment 4.72–4.89 panels

## Status

Accepted for Increment 4.90 (t174u / t213u visual follow-up). This
increment unifies the already-admitted Increment 4.72–4.89 editor
panels onto a professional dark editing-bay ThemeData and component
spec. It does not rewrite FoundationApp into a four-zone product UI,
does not amend the frozen Increment 2.22 / 4.30 visual-language or
product-chrome contracts, does not mark I-055 or I-061 complete, does
not claim V-026, real-device screen-reader, paid-API, or store-release
acceptance, and does not open NeRF/3DGS, I-007, maskWipe, assetLuma,
assetAlpha, colorBasic animation, or a new render backend.

## Context

Increments 4.72–4.89 landed twelve editor panels (model pack
management, AI execution, collaborative conflict, subscription
paywall, cloud quota, compliance preflight, audio loudness limiter,
locale/RTL/accessibility, HDR color, 3D preview, hardware codec
diagnostics, and QA / local erase) as ExpansionTile command-workbench
surfaces. Their Keys, honesty copy, and Semantics were official, but
they still used the ambient Material indigo / default theme rather
than the already-planned 12D workbench visual language and §1
product-chrome hierarchy.

Increment 2.22 `WorkbenchVisualAuditor` and Increment 4.30
`WorkbenchProductChrome` remain constraint / component-interface
contracts. They are not rewritten. This increment adds the missing
implementable dark-bay token, ThemeData, and widget layer, then wraps
the twelve panels without changing test-visible Keys, titles, or
honesty text.

## Decision

1. `EditingBayTokens` and `EditingBayTheme` in
   `packages/studio_editor_ui/lib/workbench_editing_bay_theme.dart`
   define a professional dark editing-bay palette (canvas / surface /
   raised / hairline / accent / text hierarchy / ok-warn-error-info)
   whose official contrast pairings meet WCAG AA 4.5:1 via the
   existing auditor. High-contrast I-055 app themes (white surface /
   black ink) are not overwritten. OS `MediaQuery.highContrast`
   selects a starker dark variant. Touch targets stay ≥ 48 lu.
   Focus, hover, press, and disabled states are expressed through
   Theme button overlay and a 2 px focus ring. Status color is never
   the only channel; every status has a visible `label` / `messageKey`.

2. `EditingBayPanelIcon`, `EditingBayHonestyFrame`,
   `EditingBaySectionTitle`, `EditingBayParameterRow`,
   `EditingBayMetricBar`, and `EditingBayActionButton` officialize
   the shared chrome. Each of the twelve panels is wrapped in
   `EditingBayTheme` and given a consistent outlined leading icon.
   Existing honesty / simulated / code-layer badges are framed, not
   replaced, hidden, or reworded.

3. `AdmittedMotionLane`, `EditingBayStatusFeedback`, and
   `MotionLanguagePolicy` officialize the visual language for
   already-admitted opacity / transform2d / gain keyframes and
   dissolve / incomingLuma (lumaWipe) transitions, plus
   reduced-motion-safe panel chrome feedback. Reduced motion zeroes
   chrome duration and stops autoplay / flicker, but must not strip
   authored program-motion marks. Unsupported techniques
   (`maskWipe`, `assetLuma`, `assetAlpha`, `colorBasic`, NeRF,
   3DGS) are refused with `MOTION_TECHNIQUE_UNSUPPORTED`. This does
   not invent edit algebra or a render graph.

4. All new libraries are web-safe and do not import `dart:io`.
   FoundationApp / WebStudioApp barrels are not used as the theme
   export path. Frozen tests, including
   `foundation_app_test.dart` and the Increment 2.22 / 3.82 / 4.30
   visual-language, I-055, and chrome suites, are not rewritten.

## Non-claims and frozen leftovers

Official I-025 remainingAcceptance stays exactly:
恢复最后durable编辑；导出通过I-024。

Official I-055 remainingAcceptance stays exactly:
中英/RTL测试无截断关键动作；无拖拽也能split/trim/save/export；200%字号与键盘焦点顺序可用。 Increment 3.82 已在 packages/studio_editor_ui 的 LocaleBundle / AccessibilityActionMap / AccessibilityAuditor 层官方化上述协议（中英与 RTL 夹具关键动作不截断、split/trim/save/export 不必拖拽、200% 字号确认/取消仍可点、键盘焦点顺序可用），但真机读屏与用户可用性仍须人工测试，不宣传未验收语言质量，不据此把 I-055 标 complete。 Increment 4.30 已在 SemanticTree 层补齐 12D 片段/图层替代操作组件接口（不必双指拖即可 select/jump/in-out/nudge/lock 与图层上下移/数值变换/修边），但真机读屏、用户可用性与市场化语言质量仍未验收，不宣称 OS 辅助设备通过，不据此把 I-055 标 complete。

Official I-061 remainingAcceptance stays exactly:
V-026安全/预览fixture通过；未支持扩展不静默丢；归档不拉外链；未纳入版本则任务保持planned而非写ADR充实现。 Increment 3.83 已在 packages/studio_graphics_3d 的 Preview3DPort 层官方化受限预览/变换/图层引用与冻结归档协议（外链自动请求=0、未支持扩展不静默丢弃、归档不拉外链、NeRF/3DGS 关闭），但门禁 V-026=gltf-preview 仍未满足，真实运行时与预览一致性夹具仍未打开，不据此把 I-061 标 complete。

I-008 leftover remainingAcceptance (缺handles拒；关键帧边界连续；一次提案原子undo恢复hash) is not cleared by this visual increment. I-005, I-055, and I-061 stay at their current official statuses. Counts stay 0/62/12/13. XD counts stay 0/8/1/1. `user_version` stays 9. InversePatch kind stays `restoreSnapshot`. `LICENSE.core` is not modified. FoundationApp is not rewritten into four-zone product chrome.

## Consequences

Linux/Web unit tests can audit tokens, wrap the twelve panels, and
exercise the admitted motion-lane legend without a real device, a
GPU preview, or a store submission. Marketing language quality and
OS assistive-device qualification remain out of scope.
