# s1 workbench editing-bay visual theme v1 (Increment 4.90)

Status: official DEV/interface implementation slice for the already
planned 12D visual language and §1 workbench chrome, applied to the
Increment 4.72–4.89 editor panels. Base
`dbc63c1a6f9bd0e0765568e304fe09db4998c7d1` was clean and matched
`origin/feat/studio-foundation-20261125` before editing.

This increment does not invent a new product surface, does not
rewrite FoundationApp into four-zone product UI, and does not claim
that the Linux command workbench is finished product chrome.

## Sources

- [Workbench visual language constraints (12D)](../../addenda/workbench-visual-language-12d.md)
- [s1 workbench product-chrome component interface v1](s1-workbench-product-chrome-v1.md)
- ADR 0373

## Tokens

`EditingBayTokens` (0xAARRGGBB) — contrast-audited at WCAG AA 4.5:1:

| Role | Token | Value |
| --- | --- | --- |
| Canvas | `canvas` | `#12141A` |
| Surface | `surface` | `#1B1E28` |
| Raised card | `surfaceRaised` | `#242833` |
| Hairline | `hairline` | `#4A5163` |
| Accent | `accent` / `onAccent` | `#8EC0FF` / `#0B1220` |
| Text | `textPrimary` / `textSecondary` | `#F4F6FA` / `#C8CEDA` |
| Status | `ok` / `warn` / `error` / `info` | `#8ED9A4` / `#E8C15A` / `#FF9A94` / `#8EC0FF` |
| Focus ring | `focusRing` | `#C5DCFF` |

Status is never color-only: `EditingBayStatus.label` (and existing
honesty copy) stays visible. Touch targets start at 48 lu. Confirm
and Cancel remain independently hittable at 200% type scale. An
already-applied I-055 high-contrast light theme is not overwritten.

## Official panels

The twelve Increment 4.72–4.89 editor panels, with stable Keys
unchanged:

1. `model-pack-manager-panel`
2. `ai-workbench-action-panel`
3. `collab-edit-panel`
4. `subscription-paywall-panel`
5. `cloud-jobs-quota-panel`
6. `release-compliance-panel`
7. `audio-loudness-limiter-panel`
8. `locale-accessibility-panel`
9. `hdr-color-capability-panel`
10. `preview-3d-panel`
11. `hw-codec-diagnostics-panel`
12. `qa-erase-workbench-panel`

Each panel receives `EditingBayTheme`, a consistent outlined leading
icon, and (where a honesty / simulated / code-layer badge already
existed) an `EditingBayHonestyFrame`. Keys, titles, and honesty text
are preserved.

## Admitted motion language

Keyframe channels: `opacity` (diamond), `transform2d` (square),
`gain` (triangle). Transition kinds: `dissolve` (cross-fade hatch),
`incomingLuma` (lumaWipe threshold bar). Reduced motion zeroes UI
chrome duration and stops autoplay / flicker preview, but does not
remove authored program-motion marks. Other techniques are
`MOTION_TECHNIQUE_UNSUPPORTED`.

## Non-claims

I-025 remainingAcceptance stays 「恢复最后durable编辑；导出通过I-024。」
I-055 and I-061 stay planned. V-026 stays unmet. Counts stay
0/62/12/13. XD counts stay 0/8/1/1. `user_version` stays 9.
