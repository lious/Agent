# Increment 4.84 reviews

Official I-055 remainingAcceptance stays exactly:
中英/RTL测试无截断关键动作；无拖拽也能split/trim/save/export；200%字号与键盘焦点顺序可用。 Increment 3.82 已在 packages/studio_editor_ui 的 LocaleBundle / AccessibilityActionMap / AccessibilityAuditor 层官方化上述协议（中英与 RTL 夹具关键动作不截断、split/trim/save/export 不必拖拽、200% 字号确认/取消仍可点、键盘焦点顺序可用），但真机读屏与用户可用性仍须人工测试，不宣传未验收语言质量，不据此把 I-055 标 complete。 Increment 4.30 已在 SemanticTree 层补齐 12D 片段/图层替代操作组件接口（不必双指拖即可 select/jump/in-out/nudge/lock 与图层上下移/数值变换/修边），但真机读屏、用户可用性与市场化语言质量仍未验收，不宣称 OS 辅助设备通过，不据此把 I-055 标 complete。

Official V-017 remainingAcceptance stays exactly:
4种用途至少3种人评≥3.5/5；44.1k stereo/时长合法100%；无网络、无OOM；无法完整导出则保持实验。

Official V-025 remainingAcceptance stays exactly:
已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

Official V-024 remainingAcceptance stays exactly:
目标true-peak≤设定ceiling+0.1dB；延迟补偿后相位/长度误差≤1sample；无NaN；同fixture输出误差在冻结容差内。

Official I-060 remainingAcceptance stays exactly:
truepeak/长度达到V-024；同图预览/导出算法一致；preset改变可undo；手调音量不被分析改写。

## 1. Contract / domain

A dedicated `packages/studio_i18n_a11y` package was added so that
frozen LocaleBundle / AccessibilityActionMap (Increment 3.82) and
SemanticTree (Increment 4.30) sources were not rewritten. The new
catalog covers `en`, `zh-Hans`, `ja`, `es`, and `ar` with 36 keys in
parity. Missing locale entries fall back to English; a missing
English key raises `MESSAGE_KEY_MISSING`; the resolver never returns
the raw key. This English-fallback behavior is intentionally
different from LocaleBundle, which still throws
`UNKNOWN_MESSAGE_KEY` with no fallback. Official I-055 stays
`planned`. `i055Claimed`, `marketedLanguageQualityClaimed`, and
`realScreenReaderQualified` stay false. `ReleaseQualifier.startI055()`
is not called.

## 2. Edge-cases / RTL / keyboard / text scale

Arabic and the QA `forceRtlPreview` toggle flip chrome
Directionality to RTL while the timeline time axis stays LTR and
`playbackProgressesForward` remains true. ICU-like placeholders
format numbers and durations per locale (Spanish grouping, Eastern
Arabic numerals) without mutating the source millisecond fact.
Live regions announce play/pause and export status. Shortcuts are
scoped inside `LocaleAccessibilityPanel` (Space, Ctrl+Z,
Ctrl+Shift+Z, F6, Ctrl+Shift+L, Ctrl+Shift+H) so existing text-field
tests are not stolen. Widget tests confirm the honesty badge, Arabic
RTL Directionality, Semantics / live-region labels, keyboard
play/pause and locale cycling, and zero unexpected exceptions at
1.5× and 2.0× text scale. FoundationApp keeps
`ThemeData(colorSchemeSeed: Colors.indigo)` when high contrast is
off; Web keeps `theme: null` until high contrast is enabled.

## 3. Redlines / static-analysis

`dart analyze packages/studio_i18n_a11y` reported 0 issues.
`flutter analyze packages/studio_i18n_a11y packages/studio_editor_ui apps/studio_web apps/studio_demo`
reported 0 issues. `dart test packages/studio_i18n_a11y` passed
8/8. `flutter test` of `locale_accessibility_panel_test.dart`
passed 5/5. Frozen I-055 LocaleBundle and SemanticTree tests
passed 13/13. Related loudness, cloud, collab, compliance, and
subscription panel tests stayed green. The new Python guardrail
covers counts, remainingAcceptance, LICENSE.core, user_version=9,
frozen I-055 / I-053 / I-054 / I-058 / ASR / gateway sources, and
prior guardrails vs base
`073eca98e5cf4333c72b1cc091d7b1258023a1f7`. Official 87-task
counts stay 0/62/12/13. Official XD counts stay 0/8/1/1. I-055
stays planned. Typography, schema v10, and I-004 attach were not
started. Weight files and build outputs were not committed.
