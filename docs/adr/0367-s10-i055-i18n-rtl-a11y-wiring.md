# ADR 0367 — Localization catalog, RTL direction policy, and accessibility wiring

## Status

Accepted for Increment 4.84 (t213u). Owner grant t170u / t189u / t190u /
t199u / t204u / t205u / t208u and the explicit t213u request to finish
every planning-document item whose code layer can be written now
authorize this increment. Official I-055 stays `planned`. This increment
does not rewrite the frozen Increment 3.82 LocaleBundle /
AccessibilityActionMap sources or the Increment 4.30 SemanticTree
sources and tests, does not call `ReleaseQualifier.startI055()`, does
not advertise marketed language quality, does not claim OS screen-reader
qualification, and does not start typography, XD v1.8, schema v10, or
I-004 attach.

## Context

I-055 (multi-locale / RTL / accessibility alternatives) remains
planned: real-device VoiceOver / TalkBack, user usability, and
marketed language-pack quality have not been accepted. Increments
3.82 and 4.30 already officialized a DEV-PURE LocaleBundle (English
and Simplified Chinese as the first copy set; `ar` as an RTL fixture
only; missing keys throw `UNKNOWN_MESSAGE_KEY` with no English
fallback) and a 12D clip/layer SemanticTree. Those sources and their
tests stay frozen. The editor apps needed a web-safe, widget-wired
catalog that can also serve Japanese, Spanish, and Arabic UI copy,
explicit English fallback, directional chrome, live-region
announcements, and keyboard shortcuts without mutating the frozen
protocol.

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

## Decision

1. Add a new web-safe package `packages/studio_i18n_a11y` (zero
   `dart:io`, Flutter-free core so `dart test` works) rather than
   rewriting `packages/studio_editor_ui/lib/l10n/*`.
2. `MessageCatalog` covers `en`, `zh-Hans`, `ja`, `es`, and `ar` with
   36 keys in parity. Missing locale entries fall back to English;
   a missing English key raises `MESSAGE_KEY_MISSING`. The resolver
   never returns the raw key (`RAW_KEY_LEAKAGE`). ICU-like
   `{name}`, `{value, number}`, and `{position, duration}`
   placeholders are formatted with locale-aware number and duration
   formatters. Duration formatting is display-only and does not
   mutate the source millisecond fact. Spanish uses `.` thousands
   and `,` decimals; Arabic uses Eastern Arabic numerals.
3. `DirectionPolicy` mirrors chrome for Arabic or a manual QA
   `forceRtlPreview` toggle. The timeline time axis stays LTR
   (`playbackProgressesForward: true`) so media time remains
   unambiguous while chrome mirrors cleanly.
4. `A11yPreferences` expose `reduceMotion` and `highContrast`
   (default off) and clamp text scale to `[1.0, 1.5, 2.0]`.
   `LiveRegionAnnouncer` records play/pause, export, and error
   announcements. `EditorShortcutRegistry` binds Space (play/pause),
   Ctrl+Z (undo), Ctrl+Shift+Z (redo), F6 (focus panels),
   Ctrl+Shift+L (cycle locale), and Ctrl+Shift+H (toggle contrast).
   Shortcuts are scoped inside the new panel so existing text-field
   tests are not stolen. Honesty flags `i055Claimed`,
   `marketedLanguageQualityClaimed`, and
   `realScreenReaderQualified` stay false.
5. Wire `EditorLocaleA11yController` and `LocaleAccessibilityPanel`
   (badge: “code-layer i18n/a11y / I-055 remains planned”) into
   FoundationApp and WebStudioApp. Root wrapping uses
   `themeOr(ThemeData(colorSchemeSeed: Colors.indigo))` on Linux
   (high-contrast only when enabled) and leaves the Web `theme`
   null when contrast is off. `builder` applies Directionality,
   text scale, and `disableAnimations`. Directional padding
   (`EdgeInsetsDirectional`, `AlignmentDirectional`) is used in
   the new panel only.

## Consequences

- Locale switching, RTL chrome, live-region announcements, and
  keyboard-only shortcuts can be exercised in Linux and Web builds.
- No I-055 pass, marketed language quality, or OS screen-reader
  qualification is claimed. Frozen LocaleBundle / SemanticTree
  behavior is unchanged (including “no English fallback” on that
  protocol).
