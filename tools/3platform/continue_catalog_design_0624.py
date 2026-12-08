#!/usr/bin/env python3
"""ADR 0624 — Continue interactive catalog DESIGN (t431u). No test execution.

- Demote remaining parameter clones / weak / view-only rows
- Rewrite weak phase runners to success-path contracts (or demote)
- Add missing Keyed interaction surfaces from studio_editor_ui
- Emit full interactive-control inventory → scenario or exclusion
- Do NOT claim design-complete
"""
from __future__ import annotations

import json
import re
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "tools/3platform/phase40-interactive-scenario-catalog.json"
INVENTORY = ROOT / "tools/3platform/phase40-distinct-coverage-inventory.json"
EVIDENCE = ROOT / "docs/implementation/evidence/phase40-interactive-catalog-design-0624"
LIB = ROOT / "packages/studio_editor_ui/lib"
TZ = ZoneInfo("Asia/Shanghai")
NOW = datetime.now(TZ).isoformat(timespec="seconds")
PLATFORMS = ["ios", "android", "windows", "linux", "macos", "web"]

DESKTOP = {p: True for p in ("windows", "linux", "macos")}
DESKTOP_WEB = {**DESKTOP, "web": True}
ALL = {p: True for p in PLATFORMS}
MOBILE = {"ios": True, "android": True, "linux": True}
WEB_ONLY = {"web": True}


def demote(s: dict, classification: str, note: str) -> None:
    s["status"] = "demoted"
    s["classification"] = classification
    s["fullChainRequired"] = False
    s["notes"] = ((s.get("notes") or "") + " | " + note).strip(" |")
    for pv in (s.get("platforms") or {}).values():
        if isinstance(pv, dict):
            pv["executedFullChain"] = False
            pv["executedCreditRevoked"] = note[:140]


def plat_block(applies: dict[str, bool], shared: dict) -> dict:
    out = {}
    for p in PLATFORMS:
        if not applies.get(p, False):
            out[p] = {"applies": False}
            continue
        ui = shared["uiDisplay"]
        resp = shared["interactionResponse"]
        if p in ("ios", "android"):
            ui += (
                " | mobileCompact: large touch targets; desktop-only inspector/rail/cheatsheet "
                "may be absent or behind compact tabs"
            )
            resp += " | Compact profile navigation/session fields match mobileCompact"
        elif p == "web":
            ui += (
                " | webDesktop: creation-hub-web-banner / IndexedDB draft label when on hub; "
                "no native FS dialogs; blob/OPFS paths where export applies"
            )
            resp += " | Web profile flags (showWebBrowserDraftBanner/handoff) honored"
        elif p == "windows":
            ui += " | windowsDesktop chrome; keyboard chord labels may use Ctrl"
            resp += " | DesktopInteractionPlatform.windows shortcut routing where applicable"
        elif p == "macos":
            ui += " | macOS desktop chrome; keyboard chord labels may use ⌘"
            resp += " | DesktopInteractionPlatform.macOS shortcut routing where applicable"
        elif p == "linux":
            ui += " | linuxDesktop reference chrome"
            resp += " | DesktopInteractionPlatform.linux shortcut routing where applicable"
        out[p] = {
            "applies": True,
            "uiDisplay": ui,
            "interactionResponse": resp,
        }
    return out


def scenario(sid, area, shared, applies, distinctness, notes="") -> dict:
    return {
        "scenarioId": sid,
        "featureArea": area,
        "status": "designed",
        "fullChainRequired": True,
        "distinctness": distinctness,
        "notes": notes or "ADR0624 design addition from stable interactive Key",
        "shared": shared,
        "platforms": plat_block(applies, shared),
        "appliesTo": [p for p in PLATFORMS if applies.get(p)],
        "classification": "fullChainDesigned",
    }


def mine_interactive_keys() -> tuple[set[str], set[str], dict[str, str]]:
    key_re = re.compile(r"""Key\(\s*['\"]([^'\"]+)['\"]\s*\)""")
    interactive = set()
    displayish = set()
    key_files: dict[str, str] = {}
    for path in LIB.rglob("*.dart"):
        lines = path.read_text(errors="ignore").splitlines()
        for i, line in enumerate(lines):
            for m in key_re.finditer(line):
                k = m.group(1)
                if "$" in k:
                    continue
                window = "\n".join(lines[max(0, i - 6) : min(len(lines), i + 8)])
                is_int = bool(
                    re.search(
                        r"onPressed|onTap|onChanged|onSelected|onLongPress|onHorizontalDrag|"
                        r"onPanUpdate|onSubmitted|InkWell|GestureDetector|TextButton|OutlinedButton|"
                        r"FilledButton|IconButton|SwitchListTile|CheckboxListTile|ChoiceChip|FilterChip|"
                        r"Slider|TextField|DropdownButton|PopupMenuButton|Checkbox\(|Listener\(",
                        window,
                    )
                )
                key_files.setdefault(k, str(path.relative_to(LIB)))
                if is_int:
                    interactive.add(k)
                else:
                    displayish.add(k)
    displayish -= interactive
    return interactive, displayish, key_files


def main() -> None:
    catalog = json.loads(CATALOG.read_text())
    by_id = {s["scenarioId"]: s for s in catalog["scenarios"]}
    demote_counts: Counter[str] = Counter()
    rewrites = []

    # --- 1) Parameter clones ---
    # Locales: keep en (LTR) + ar (RTL) only
    for sid in list(by_id):
        if sid.startswith("settings.a11y.selectLocale.") and sid not in {
            "settings.a11y.selectLocale.en",
            "settings.a11y.selectLocale.ar",
        }:
            if by_id[sid].get("status") == "designed":
                demote(
                    by_id[sid],
                    "demoted_param_locale_ltr_clone",
                    "ADR0624: LTR locale id variant of selectLocale.en; keep en + ar (RTL) only",
                )
                demote_counts["locale_ltr_clone"] += 1

    # Strengthen en/ar distinctness text
    if "settings.a11y.selectLocale.en" in by_id:
        s = by_id["settings.a11y.selectLocale.en"]
        if s.get("status") == "designed":
            s["shared"] = {
                "data": "Open settings localeA11y; start from ar (RTL) so selecting en is a round-trip",
                "logic": "Tap i055-locale-ar then i055-locale-en",
                "uiDisplay": "i055-rtl-indicator shows LTR; English panel strings (Language and accessibility); Directionality.ltr under LocaleAccessibilityPanel",
                "interactionResponse": "Directionality flips RTL→LTR; visible copy becomes English — distinct from ar RTL outcome",
            }
            s["platforms"] = plat_block(
                {p: ((s.get("platforms") or {}).get(p) or {}).get("applies", False) for p in PLATFORMS}
                if any(((s.get("platforms") or {}).get(p) or {}).get("applies") for p in PLATFORMS)
                else ALL,
                s["shared"],
            )
            # preserve applies from before
            applies = {
                p: bool(((by_id["settings.a11y.selectLocale.en"].get("platforms") or {}).get(p) or {}).get("applies"))
                for p in PLATFORMS
            }
            # fix: we overwrote — rebuild from original applies
    # Re-read and fix en/ar properly
    for sid, shared in [
        (
            "settings.a11y.selectLocale.en",
            {
                "data": "Open settings localeA11y; force ar first so en selection is observable",
                "logic": "Tap i055-locale-ar then i055-locale-en",
                "uiDisplay": "i055-rtl-indicator=LTR; English strings; Directionality.ltr",
                "interactionResponse": "RTL→LTR flip with English copy — behavioral opposite of selectLocale.ar",
            },
        ),
        (
            "settings.a11y.selectLocale.ar",
            {
                "data": "Open settings localeA11y on default LTR (en)",
                "logic": "Tap i055-locale-ar",
                "uiDisplay": "i055-rtl-indicator=RTL; Arabic strings; Directionality.rtl",
                "interactionResponse": "LTR→RTL flip with Arabic copy — behavioral opposite of selectLocale.en",
            },
        ),
    ]:
        if sid in by_id and by_id[sid].get("status") == "designed":
            applies = {
                p: bool(((by_id[sid].get("platforms") or {}).get(p) or {}).get("applies"))
                for p in PLATFORMS
            }
            by_id[sid]["shared"] = shared
            by_id[sid]["platforms"] = plat_block(applies, shared)
            by_id[sid]["distinctness"] = (
                "LTR vs RTL layout+copy+Directionality are distinct UI/response outcomes"
            )
            rewrites.append(sid)

    # Regions: keep us vs cn (policy flags differ); demote eu/uk/jp
    for sid in [
        "settings.compliance.selectRegion.eu",
        "settings.compliance.selectRegion.uk",
        "settings.compliance.selectRegion.jp",
    ]:
        if sid in by_id and by_id[sid].get("status") == "designed":
            demote(
                by_id[sid],
                "demoted_param_region_id",
                "ADR0624: region id variant; keep us vs cn where storeRestricted/cloudAi outcomes differ",
            )
            demote_counts["region_id_clone"] += 1
    for sid, shared, distinct in [
        (
            "settings.compliance.selectRegion.us",
            {
                "data": "Open releaseCompliance; select cn first so us is a round-trip",
                "logic": "Tap compliance-region-cn then compliance-region-us",
                "uiDisplay": "compliance-region-policy shows Region: United States; storeRestricted=false; cloudAi=true",
                "interactionResponse": "Policy flips from China-restricted to US open cloud — opposite of selectRegion.cn",
            },
            "US policy flags differ from CN",
        ),
        (
            "settings.compliance.selectRegion.cn",
            {
                "data": "Open releaseCompliance on default US",
                "logic": "Tap compliance-region-cn",
                "uiDisplay": "compliance-region-policy shows Region: China; storeRestricted=true; cloudAi=false",
                "interactionResponse": "Policy becomes store-restricted / cloudAi off — opposite of selectRegion.us",
            },
            "CN policy flags differ from US",
        ),
    ]:
        if sid in by_id and by_id[sid].get("status") == "designed":
            applies = {
                p: bool(((by_id[sid].get("platforms") or {}).get(p) or {}).get("applies"))
                for p in PLATFORMS
            }
            by_id[sid]["shared"] = shared
            by_id[sid]["platforms"] = plat_block(applies, shared)
            by_id[sid]["distinctness"] = distinct
            rewrites.append(sid)

    # Subscription SKU params: keep manage/plan-comparison/restore/revocation;
    # keep viewPlan+purchase for sku-free vs sku-pro-monthly only (entitlement differs);
    # demote annual + cloud-credits clones of the paid/credits pattern unless we rewrite —
    # parent: if outcomes differ must state difference. cloud-credits is credits SKU vs subscription —
    # keep free view/purchase, pro-monthly view/purchase, cloud-credits view/purchase as three outcome classes;
    # demote pro-annual as clone of pro-monthly.
    for sid in [
        "settings.subscription.viewPlan.sku-pro-annual",
        "settings.subscription.purchase.sku-pro-annual",
    ]:
        if sid in by_id and by_id[sid].get("status") == "designed":
            demote(
                by_id[sid],
                "demoted_param_subscription_sku",
                "ADR0624: annual SKU is billing-period param of pro subscription; keep pro-monthly representative",
            )
            demote_counts["subscription_sku_clone"] += 1
    # Rewrite kept SKU scenarios with explicit outcome differences
    sku_rewrites = {
        "settings.subscription.viewPlan.sku-free": {
            "data": "Open subscription paywall with official catalog",
            "logic": "Reveal subscription-plan-sku-free",
            "uiDisplay": "subscription-plan-sku-free row; tier/quota show free entitlement labels",
            "interactionResponse": "Selected plan productId=sku-free; local free features available semantics",
        },
        "settings.subscription.purchase.sku-free": {
            "data": "Open subscription paywall",
            "logic": "Tap subscription-purchase-sku-free",
            "uiDisplay": "subscription-state / subscription-tier reflect free plan after purchase path",
            "interactionResponse": "snapshot.productId becomes sku-free (simulated); distinct from paid pro purchase",
        },
        "settings.subscription.viewPlan.sku-pro-monthly": {
            "data": "Open subscription paywall",
            "logic": "Reveal subscription-plan-sku-pro-monthly",
            "uiDisplay": "subscription-plan-sku-pro-monthly row with paid list price labels",
            "interactionResponse": "Plan row bound to sku-pro-monthly — paid entitlement, not free",
        },
        "settings.subscription.purchase.sku-pro-monthly": {
            "data": "Open subscription paywall on free tier",
            "logic": "Tap subscription-purchase-sku-pro-monthly",
            "uiDisplay": "subscription-state updates to pro; quota/tier leave free",
            "interactionResponse": "snapshot.productId=sku-pro-monthly; paid entitlement — distinct from free purchase",
        },
        "settings.subscription.viewPlan.sku-cloud-credits": {
            "data": "Open subscription paywall",
            "logic": "Reveal subscription-plan-sku-cloud-credits",
            "uiDisplay": "subscription-plan-sku-cloud-credits row shows credits pack (not seat subscription)",
            "interactionResponse": "Plan bound to credits SKU — distinct product class from free/pro seat",
        },
        "settings.subscription.purchase.sku-cloud-credits": {
            "data": "Open subscription paywall",
            "logic": "Tap subscription-purchase-sku-cloud-credits",
            "uiDisplay": "subscription-quota / state reflects credits balance change",
            "interactionResponse": "Credits balance/productId reflects cloud-credits — distinct from seat pro purchase",
        },
    }
    for sid, shared in sku_rewrites.items():
        if sid in by_id and by_id[sid].get("status") == "designed":
            applies = {
                p: bool(((by_id[sid].get("platforms") or {}).get(p) or {}).get("applies"))
                for p in PLATFORMS
            }
            by_id[sid]["shared"] = shared
            by_id[sid]["platforms"] = plat_block(applies, shared)
            rewrites.append(sid)

    # pro.preset.select: demote all family preset selects (same control); keep plan.run as the action
    for s in catalog["scenarios"]:
        if s.get("status") != "designed":
            continue
        sid = s["scenarioId"]
        if re.match(r"pro\.preset\.select\.p\d+-", sid) or sid.startswith(
            "pro.preset.select.p36-bake-"
        ):
            demote(
                s,
                "demoted_param_pro_preset_select",
                "ADR0624: selecting a preset chip is param of the same select-preset control; keep pro.plan.run.* for execution outcome",
            )
            demote_counts["pro_preset_select"] += 1

    # mobile compact duplicates
    for sid in [
        "mobile.compactTab.preview.focus",
        "mobile.compactTab.media.focus",
        "mobile.compactTab.inspector.focus",
    ]:
        if sid in by_id and by_id[sid].get("status") == "designed":
            demote(
                by_id[sid],
                "demoted_duplicate_compact_tab",
                "ADR0624: duplicates mobile.compactTab.{preview|media|inspector}",
            )
            demote_counts["compact_tab_dupe"] += 1

    # ai.action.runUnavailable.* — demote capability clones; add one clean unavailable + keep none of escape-hatch set
    for s in catalog["scenarios"]:
        if s.get("status") == "designed" and s["scenarioId"].startswith(
            "ai.action.runUnavailable."
        ):
            demote(
                s,
                "demoted_weak_unavailable_escape",
                "ADR0624: 'tap if enabled else assert disabled' is not full-chain; replaced by explicit success/unavailable pair",
            )
            demote_counts["ai_unavailable_weak"] += 1

    # modelPack.capability.preflight.* view-only
    for s in catalog["scenarios"]:
        if s.get("status") == "designed" and s["scenarioId"].startswith(
            "modelPack.capability.preflight."
        ):
            demote(
                s,
                "demoted_view_only_preflight",
                "ADR0624: view-only preflight subtitle is not an interaction",
            )
            demote_counts["preflight_view_only"] += 1

    # p6-p16 weak runners — demote (success path not specified product-truthfully in prior pass)
    for s in catalog["scenarios"]:
        if s.get("status") != "designed":
            continue
        sid = s["scenarioId"]
        blob = json.dumps(s.get("shared") or {}, ensure_ascii=False).lower()
        if sid.startswith(
            ("p6.", "p7.", "p8.", "p9.", "p10.", "p11.", "p12.", "p13.", "p14.", "p15.", "p16.")
        ) and (
            "unavailable note allowed" in blob
            or "honest unavailable" in blob
            or "may" in (s.get("shared") or {}).get("interactionResponse", "").lower()
            and "unavailable" in blob
        ):
            demote(
                s,
                "demoted_weak_phase_runner",
                "ADR0624: success path must be specified; unavailable is a separate scenario if product has distinct UI",
            )
            demote_counts["weak_phase_runner"] += 1
        # also catch drawer.audioLoudness.measure if weak
        if sid == "drawer.audioLoudness.measure" and "unavailable" in blob:
            # rewrite instead of demote
            shared = {
                "data": "Open audioLoudness drawer; expand panel; seed PCM/meter input so measure can succeed",
                "logic": "Tap loudness-measure",
                "uiDisplay": "loudness-meter-readout shows Integrated/Short-term/Momentary numeric LUFS (not em-dash placeholders)",
                "interactionResponse": "EditorLoudnessMeterController.lastReading non-null with finite integratedLufs",
            }
            applies = {
                p: bool(((s.get("platforms") or {}).get(p) or {}).get("applies"))
                for p in PLATFORMS
            }
            s["shared"] = shared
            s["platforms"] = plat_block(applies, shared)
            rewrites.append(sid)

    # Re-demote measure if still designed with unavailable — already rewritten above when matched
    # Fix measure even if not demoted:
    if "drawer.audioLoudness.measure" in by_id and by_id["drawer.audioLoudness.measure"].get("status") == "designed":
        s = by_id["drawer.audioLoudness.measure"]
        if "unavailable" in json.dumps(s.get("shared"), ensure_ascii=False).lower():
            shared = {
                "data": "Open audioLoudness drawer; expand panel; seed meter input so measure succeeds",
                "logic": "Tap loudness-measure",
                "uiDisplay": "loudness-meter-readout shows numeric I/S/M LUFS (not — placeholders)",
                "interactionResponse": "lastReading non-null with finite integratedLufs",
            }
            applies = {
                p: bool(((s.get("platforms") or {}).get(p) or {}).get("applies"))
                for p in PLATFORMS
            }
            s["shared"] = shared
            s["platforms"] = plat_block(applies, shared)
            rewrites.append(sid)

    # --- 2) Additions: missing surfaces + clean AI pair + rewritten phase success examples ---
    additions: list[dict] = []
    existing = {s["scenarioId"] for s in catalog["scenarios"]}
    designed_now = {
        s["scenarioId"] for s in catalog["scenarios"] if s.get("status") == "designed"
    }

    def add(s: dict) -> None:
        if s["scenarioId"] in existing:
            return
        if s["scenarioId"] in designed_now:
            return
        additions.append(s)
        existing.add(s["scenarioId"])

    def S(sid, area, data, logic, ui, resp, applies, distinct, notes=""):
        add(
            scenario(
                sid,
                area,
                {
                    "data": data,
                    "logic": logic,
                    "uiDisplay": ui,
                    "interactionResponse": resp,
                },
                applies,
                distinct,
                notes=notes,
            )
        )

    # AI success + unavailable as distinct behaviors (one capability representative)
    S(
        "ai.action.run.asrSubtitles.success",
        "ai_execution",
        "Open drawer aiExecution; inject available ASR runner stub that returns cues",
        "Tap ai-action-run-asrSubtitles",
        "ai-action-status / banner shows success; caption/result list gains cues",
        "Controller lastOutcome success; captions or result payload non-empty — not refusal",
        DESKTOP_WEB,
        "Successful ASR run is distinct from unavailable refusal",
    )
    S(
        "ai.action.run.asrSubtitles.unavailable",
        "ai_execution",
        "Open drawer aiExecution; UnavailableLocalAsrTranscriber (or equivalent) wired",
        "Tap ai-action-run-asrSubtitles",
        "ai-action-status / banner shows unavailable/refusal copy; no success checkmark",
        "lastOutcome refusal/unavailable code; manual-edit remains available; no false success",
        DESKTOP_WEB,
        "Unavailable refusal UI is a distinct product behavior from success",
    )

    # Motion / bezier
    S(
        "motion.easing.selectPreset",
        "motion_curves",
        "Open bezier curve editor with ≥2 keys on track so easing dropdown enabled",
        "Change motion-easing-preset dropdown to a non-default EasingPreset",
        "motion-easing-preset shows new preset name; motion-curve-canvas redraws handles",
        "Segment outHandle/inHandle match CubicBezierEasing.preset; track commit notifies",
        DESKTOP_WEB,
        "Easing preset changes bezier handles — distinct from interpolation enum",
    )
    S(
        "motion.interpolation.select",
        "motion_curves",
        "Open bezier curve editor with a selected segment",
        "Change motion-interpolation dropdown",
        "motion-interpolation shows new KeyframeInterpolation name",
        "Selected key.interpolation mutates; canvas reflects mode",
        DESKTOP_WEB,
        "Interpolation mode is distinct from easing preset / speed toggle",
    )
    S(
        "motion.speed.toggle",
        "motion_curves",
        "Open bezier curve editor",
        "Tap motion-speed-toggle",
        "Button label flips between 显示速度曲线 and 显示数值曲线; canvas mode changes",
        "_speed flag toggles; curve display mode changes",
        DESKTOP_WEB,
        "Speed vs value curve display toggle is distinct from undo/redo",
    )
    S(
        "motion.curve.dragHandle",
        "motion_curves",
        "Open bezier editor; motion-curve-canvas visible with handles",
        "Drag a handle on motion-curve-canvas (pointer down+move+up)",
        "motion-curve-canvas updates handle position; preview follows unless cancelled",
        "Track key handles commit on pointer up; undo stack gains entry",
        DESKTOP_WEB,
        "Canvas handle drag is distinct from dropdown preset changes",
    )
    S(
        "motion.undo",
        "motion_curves",
        "Perform a curve edit so motion-undo enabled",
        "Tap motion-undo",
        "Canvas restores prior curve; motion-redo becomes enabled",
        "Undo stack pops; track equals previous revision",
        DESKTOP_WEB,
        "Undo is distinct from redo and from new edits",
    )
    S(
        "motion.redo",
        "motion_curves",
        "Undo a curve edit so motion-redo enabled",
        "Tap motion-redo",
        "Canvas restores undone edit; motion-undo enabled again",
        "Redo stack applies; track matches pre-undo revision",
        DESKTOP_WEB,
        "Redo is distinct from undo",
    )

    # Keyframe mini graph
    S(
        "keyframe.curve.selectChannel",
        "keyframe_curves",
        "Open keyframe curve mini-graph with multiple channels",
        "Tap keyframe-curve-channel-<id> for a non-selected channel",
        "keyframe-curve-mini-graph / keyframe-curve-readout reflect selected channel",
        "Selected channel id changes; readout values bind to that channel",
        DESKTOP_WEB,
        "Channel selection is distinct from param/interp selection",
        notes="Use a concrete channel id present in the mounted graph (not a template mega)",
    )
    S(
        "keyframe.curve.selectInterp",
        "keyframe_curves",
        "Open keyframe curve mini-graph with a selected key",
        "Tap keyframe-interp-<id> for a different interpolation",
        "Selected interp chip updates; mini-graph curve shape changes",
        "Key interpolation field mutates to selected interp",
        DESKTOP_WEB,
        "Interp chip is distinct from channel/param pickers",
    )
    S(
        "keyframe.curve.selectParam",
        "keyframe_curves",
        "Open keyframe curve mini-graph with params list",
        "Tap keyframe-curve-param-<id>",
        "keyframe-curve-readout binds to selected param",
        "Selected param id changes readout binding",
        DESKTOP_WEB,
        "Param selection is distinct from channel/interp",
    )

    # Opacity / gesture
    S(
        "edit.gesture.opacitySlider",
        "edit_gestures",
        "Select a clip; open opacity gesture controls",
        "Drag opacity-gesture-slider to a new value",
        "Slider thumb moves; gesture-preview / opacity readout updates",
        "Pending opacity gesture value changes; apply path available",
        DESKTOP_WEB,
        "Opacity slider gesture is distinct from cancel-edit-gesture",
    )
    S(
        "edit.gesture.cancel",
        "edit_gestures",
        "Start an opacity/transform edit gesture so cancel enabled",
        "Tap cancel-edit-gesture",
        "gesture-preview clears; cancel control returns to idle",
        "Pending gesture discarded; clip opacity/transform unchanged from pre-gesture",
        DESKTOP_WEB,
        "Cancel aborts gesture — distinct from apply",
    )

    # Multi-move
    S(
        "multiMove.ignoreLinks.toggle",
        "multi_move",
        "Open multi-move controls; selection non-empty; no active gesture",
        "Toggle move-ignore-links checkbox",
        "Checkbox reflects new value; help text remains",
        "_ignoreLinksThisMove mutates — affects later preview/commit closure",
        DESKTOP_WEB,
        "Ignore-links flag is distinct from preview/commit/cancel",
    )
    S(
        "multiMove.preview.left",
        "multi_move",
        "Select ≥1 clip in multi-select-*; set frame count > 0",
        "Tap preview-multi-left",
        "multi-gesture-active appears; preview delta negative",
        "Pending multi gesture base+delta created without committing timeline",
        DESKTOP_WEB,
        "Preview left is distinct from preview right / commit",
    )
    S(
        "multiMove.preview.right",
        "multi_move",
        "Select ≥1 clip; set frame count > 0",
        "Tap preview-multi-right",
        "multi-gesture-active appears; preview delta positive",
        "Pending multi gesture with positive delta — opposite direction of preview.left",
        DESKTOP_WEB,
        "Preview right direction is distinct from preview left",
    )
    S(
        "multiMove.commit",
        "multi_move",
        "Have a valid pending multi gesture (preview succeeded, no error)",
        "Tap commit-multi-move",
        "multi-gesture-active clears; clip start times updated on timeline",
        "Timeline revision advances; pending gesture consumed once",
        DESKTOP_WEB,
        "Commit applies move — distinct from cancel",
    )
    S(
        "multiMove.cancel",
        "multi_move",
        "Have a pending multi gesture",
        "Tap cancel-multi-move",
        "multi-gesture-active gone; timeline clip starts unchanged vs pre-preview",
        "Pending gesture discarded without commit",
        DESKTOP_WEB,
        "Cancel is distinct from commit",
    )

    # Snap
    S(
        "snap.settings.toggle",
        "snap_move",
        "Open snap controls",
        "Interact with snap-settings control to change snap mode/enablement",
        "snap-settings reflects new mode; snap-decision/snap-ruler update when relevant",
        "Snap configuration state mutates for subsequent moves",
        DESKTOP_WEB,
        "Snap settings change is distinct from preview-snap-move",
    )
    S(
        "snap.move.preview",
        "snap_move",
        "Enable snapping; select clip for snap move",
        "Tap preview-snap-move",
        "snap-decision shows planned snap; preview feedback visible",
        "Snap plan computed without committing final positions",
        DESKTOP_WEB,
        "Snap move preview is distinct from settings toggle",
    )

    # Mounted cast
    S(
        "cast.expression.select",
        "mounted_cast",
        "Open mounted cast panel with ≥1 expression",
        "Tap cast-expression-<id> for a concrete expression",
        "Selected expression chrome highlighted; view updates",
        "Mounted cast selection binds to expression id — one representative, not per-id megas",
        DESKTOP_WEB,
        "Selecting a cast expression is a distinct interaction",
        notes="Representative expression id only; further ids are param clones",
    )

    # Keymaps
    S(
        "pro.keymap.openPresets",
        "professional_keymaps",
        "Open settings/pro keymap panel",
        "Tap pro-keymap-presets",
        "Keymap preset list/editor visible under pro-keymap-presets",
        "Keymap preset selection UI becomes active",
        DESKTOP_WEB,
        "Opening keymap presets is distinct from conflicts list",
    )
    S(
        "pro.keymap.viewConflicts",
        "professional_keymaps",
        "Open keymap panel with at least one chord conflict seeded or present",
        "Tap pro-keymap-conflicts",
        "pro-keymap-conflicts shows conflict rows",
        "Conflict list becomes visible/selected — distinct from preset picker",
        DESKTOP_WEB,
        "Conflicts view is distinct from presets",
    )

    # Live filter compare
    S(
        "liveFilter.compareOriginal",
        "live_preview",
        "Open live filter preview with a LUT/filter applied",
        "Toggle live-filter-compare-original",
        "Preview shows original vs filtered compare state change",
        "Compare-original flag mutates; canvas reflects bypass/compare",
        DESKTOP_WEB,
        "Compare original is distinct from LUT label readout",
    )

    # Playback perf HUD interactive chips (one FPS + one rate representative)
    S(
        "playbackHud.setTargetFps",
        "playback_perf",
        "Workbench with playback-perf-hud-strip mounted; note current previewTargetFps",
        "Tap a different playback-perf-hud-fps-<n> chip (e.g. 30 if current is 24)",
        "playback-perf-hud-fps text shows new target; selected chip updates",
        "session.previewTargetFps equals selected n — other fps chips are param variants of this scenario",
        DESKTOP_WEB,
        "Changing target FPS is a distinct HUD interaction",
        notes="Single representative scenario covers all fps chip ids",
    )
    S(
        "playbackHud.setShuttleRate",
        "playback_perf",
        "Workbench HUD mounted; note shuttleRate",
        "Tap a different playback-perf-hud-rate-<rate> chip",
        "playback-perf-hud-rate-status shows new rate label",
        "session.shuttleRate updates to selected rate — other rate chips are param variants",
        DESKTOP_WEB,
        "HUD shuttle rate chip is distinct from workbench-play toggle",
    )

    # Additional high-value missing interactive keys (sampled distinct actions)
    more = [
        (
            "proxy.buildTimeline",
            "shell_chrome",
            "Workbench with media that needs proxies",
            "Tap build-timeline-proxies",
            "Proxy build status/progress UI updates",
            "Proxy build job enqueued or status note changes from idle",
            DESKTOP_WEB,
            "Build timeline proxies is distinct from cancel-timeline-proxies",
        ),
        (
            "proxy.cancelTimeline",
            "shell_chrome",
            "Start or have an in-flight timeline proxy build",
            "Tap cancel-timeline-proxies",
            "In-flight proxy UI returns to cancelled/idle",
            "Proxy build cancelled; pending work cleared",
            DESKTOP_WEB,
            "Cancel proxies is distinct from build",
        ),
        (
            "proxy.discardSelected",
            "shell_chrome",
            "Select a clip/media with an existing proxy",
            "Tap discard-selected-proxy",
            "Proxy badge/state for selection clears",
            "Selected proxy discarded from cache/session",
            DESKTOP_WEB,
            "Discard selected proxy is distinct from global mode toggle",
        ),
        (
            "export.video",
            "export_render",
            "Workbench with exportable timeline",
            "Tap export-video",
            "Export progress/status UI appears (not cancel-export idle)",
            "Export job starts; status leaves idle",
            DESKTOP_WEB,
            "Export video is distinct from cancel-export and render-queue open",
        ),
        (
            "export.cancel",
            "export_render",
            "Start an export so cancel-export enabled",
            "Tap cancel-export",
            "Export UI returns to cancelled/idle",
            "In-flight export cancelled",
            DESKTOP_WEB,
            "Cancel export is distinct from starting export",
        ),
        (
            "caption.followSource",
            "captions",
            "Seed caption cue; open caption panel",
            "Tap caption-follow-source",
            "Caption follow-source state visible",
            "Cue follow-source binding mutates — distinct from follow-clip",
            DESKTOP_WEB,
            "Follow-source distinct from follow-clip / make-absolute",
        ),
        (
            "caption.makeAbsolute",
            "captions",
            "Seed follow-bound cue",
            "Tap caption-make-absolute",
            "Cue shows absolute timing state",
            "Cue becomes absolute — distinct from follow modes",
            DESKTOP_WEB,
            "Make-absolute distinct from follow-clip/source",
        ),
        (
            "marker.followClip",
            "media_bin",
            "Seed marker; open marker panel",
            "Tap marker-follow-clip",
            "Marker follow state updates",
            "Marker follow-clip binding mutates",
            DESKTOP_WEB,
            "Marker follow-clip distinct from make-absolute/ripple",
        ),
        (
            "marker.makeAbsolute",
            "media_bin",
            "Seed follow-bound marker",
            "Tap marker-make-absolute",
            "Marker absolute state visible",
            "Marker becomes absolute",
            DESKTOP_WEB,
            "Marker make-absolute distinct from follow-clip",
        ),
        (
            "erase.lock",
            "qa_erase",
            "Open qaErase panel",
            "Tap erase-lock",
            "Lock region state/tiles update",
            "eraseSession lockDemoTiles path mutates locked set",
            DESKTOP_WEB,
            "Lock is distinct from propose/review/accept",
        ),
        (
            "erase.undo",
            "qa_erase",
            "Accept or stage an erase so undo enabled",
            "Tap erase-undo",
            "erase-staged/committed UI reverts",
            "eraseSession.undo restores prior erase engine state",
            DESKTOP_WEB,
            "Erase undo distinct from reject/accept",
        ),
        (
            "hdr.previewSdr",
            "hdr_color",
            "Open hdrColor panel with tonemap configured",
            "Tap hdr-preview-sdr",
            "SDR preview readout/canvas updates",
            "HDR controller preview-SDR path mutates preview state",
            DESKTOP_WEB,
            "Preview SDR distinct from target peak / operator / confirm",
        ),
        (
            "a11y.highContrast",
            "settings_capability",
            "Open localeA11y panel",
            "Toggle i055-high-contrast",
            "High-contrast preference UI updates; a11y live region may announce",
            "LocaleA11y high-contrast preference mutates",
            DESKTOP_WEB,
            "High contrast toggle distinct from locale select / cheatsheet",
        ),
        (
            "a11y.reduceMotion",
            "settings_capability",
            "Open localeA11y panel",
            "Toggle i055-reduce-motion",
            "Reduce-motion preference UI updates",
            "LocaleA11y reduce-motion preference mutates",
            DESKTOP_WEB,
            "Reduce motion distinct from high contrast / locale",
        ),
        (
            "hub.chrome.aiScript",
            "creation_hub",
            "Hub route",
            "Tap creation-hub-ai-script",
            "Hub action opens workbench / AI script flow",
            "handleHubAction(aiScriptToFilm) creates draft and opens workbench",
            ALL,
            "AI script CTA distinct from startBlank/newDraft/scenes",
        ),
        (
            "loudness.previewSingle",
            "audio_loudness",
            "Open audioLoudness; expand panel",
            "Tap loudness-preview-single",
            "Meter/report updates for single-pass preview path",
            "Controller preview-single path mutates reading/report distinctly from two-pass normalize",
            DESKTOP_WEB,
            "Single-pass preview distinct from measure/normalize",
        ),
        (
            "phase.p6.silence.detect.success",
            "p6_tools",
            "Workbench phase6 silence panel mounted; seed audio that yields ≥1 silence interval",
            "Tap p6-silence-detect",
            "p6-silence-count shows count ≥ 1 (not empty/error-only)",
            "Silence detect succeeds with non-zero intervals listed",
            DESKTOP,
            "Successful silence detect — unavailable would be a separate scenario if product shows distinct refusal UI",
        ),
        (
            "phase.p6.snapshot.save.success",
            "p6_tools",
            "Workbench phase6 snapshot panel mounted with editable project state",
            "Tap p6-snapshot-save",
            "Snapshot save confirmation/diff entry appears",
            "Snapshot list gains a new revision entry",
            DESKTOP,
            "Successful snapshot save distinct from rollback",
        ),
        (
            "phase.p10.bgScheduler.togglePlaying.success",
            "p10_delivery",
            "BG scheduler panel mounted; scheduler initialized",
            "Tap p10-bg-scheduler-playing-toggle",
            "p10-bg-scheduler-status-bar text flips between playing-paused and idle-runnable semantics",
            "backgroundSchedulerSimPlaying boolean flips",
            DESKTOP,
            "Toggle playing is a boolean chrome control with visible status change",
        ),
    ]
    for row in more:
        S(*row)

    catalog["scenarios"].extend(additions)

    # --- 3) Freeze executed flags (no new runs); drop demoted from linux credit ---
    # Keep prior honest linux set minus anything demoted now
    prior_linux = set(
        ((catalog.get("honesty") or {}).get("adr0623") or {}).get(
            "linuxExecutedAfterDesignDedupe"
        )
        or []
    )
    if not prior_linux:
        # fallback from platforms flags before we rewrite
        prior_linux = {
            s["scenarioId"]
            for s in catalog["scenarios"]
            if ((s.get("platforms") or {}).get("linux") or {}).get("executedFullChain")
        }
    designed_ids = {
        s["scenarioId"] for s in catalog["scenarios"] if s.get("status") == "designed"
    }
    linux_executed = {sid for sid in prior_linux if sid in designed_ids}
    # Also remove locales/regions we demoted from executed credit
    for s in catalog["scenarios"]:
        sid = s["scenarioId"]
        for p in PLATFORMS:
            pv = (s.get("platforms") or {}).setdefault(p, {"applies": False})
            if not isinstance(pv, dict):
                continue
            if p == "linux":
                pv["executedFullChain"] = (
                    s.get("status") == "designed" and sid in linux_executed
                )
            else:
                if pv.get("executedFullChain"):
                    pv["executedFullChain"] = False

    # --- 4) Inventory all interactive keys ---
    interactive, displayish, key_files = mine_interactive_keys()
    designed = [s for s in catalog["scenarios"] if s.get("status") == "designed"]
    designed_blob = "\n".join(json.dumps(s, ensure_ascii=False) for s in designed)

    # Build scenario key mentions
    key_to_scenarios: dict[str, list[str]] = defaultdict(list)
    for s in designed:
        blob = json.dumps(s, ensure_ascii=False)
        for k in interactive:
            if k in blob:
                key_to_scenarios[k].append(s["scenarioId"])

    # Param chip families covered by representative scenarios
    param_family_rules = [
        (re.compile(r"^playback-perf-hud-fps-\d+$"), "playbackHud.setTargetFps"),
        (re.compile(r"^playback-perf-hud-rate-"), "playbackHud.setShuttleRate"),
        (re.compile(r"^cast-expression-"), "cast.expression.select"),
        (re.compile(r"^keyframe-curve-channel-"), "keyframe.curve.selectChannel"),
        (re.compile(r"^keyframe-curve-param-"), "keyframe.curve.selectParam"),
        (re.compile(r"^keyframe-interp-"), "keyframe.curve.selectInterp"),
        (re.compile(r"^multi-select-"), "multiMove.preview.right"),
        (re.compile(r"^i055-locale-"), "settings.a11y.selectLocale.en"),
        (re.compile(r"^compliance-region-"), "settings.compliance.selectRegion.us"),
        (re.compile(r"^subscription-plan-sku-"), "settings.subscription.viewPlan.sku-free"),
        (re.compile(r"^subscription-purchase-sku-"), "settings.subscription.purchase.sku-free"),
        (re.compile(r"^loudness-preset-"), "drawer.audioLoudness.selectCeiling"),
        (re.compile(r"^loudness-ceiling-"), "drawer.audioLoudness.selectCeiling"),
        (re.compile(r"^hdr-operator-"), "drawer.hdrColor.selectOperator.hable"),
        (re.compile(r"^hdr-target-"), "drawer.hdrColor.selectTarget203"),
        (re.compile(r"^pro-tab-"), "pro.tab.select.调色"),
        (re.compile(r"^workbench-drawer-tab-"), "drawer.open.aiExecution"),
        (re.compile(r"^settings-entry-"), "settings.open.modelPacks"),
        (re.compile(r"^ai-action-run-"), "ai.action.run.asrSubtitles.success"),
        (re.compile(r"^p\d+-.*-preset-"), "EXCLUDED_preset_param"),
        (re.compile(r"^model-pack-(pause|cancel|resume)-"), "modelPack.transfer.pauseWhileDownloading.mobilesam-vit-t@1.0.0"),
    ]

    exclusions: dict[str, dict] = {}
    uncovered: list[str] = []
    mapped: dict[str, list[str]] = {}

    display_suffixes = (
        "-badge",
        "-note",
        "-title",
        "-honesty",
        "-status",
        "-label",
        "-readout",
        "-error",
        "-banner",
        "-subtitle",
    )

    for k in sorted(interactive):
        if k in key_to_scenarios:
            mapped[k] = key_to_scenarios[k]
            continue
        # family rules
        hit = None
        for cre, rep in param_family_rules:
            if cre.search(k):
                hit = rep
                break
        if hit == "EXCLUDED_preset_param":
            exclusions[k] = {
                "reason": "parameter_preset_chip",
                "detail": "Preset id chip; covered by pro.plan.run.* / not distinct select-preset megas (ADR0624)",
            }
            continue
        if hit and hit in designed_ids.union({s["scenarioId"] for s in additions}):
            exclusions[k] = {
                "reason": "parameter_variant_of_scenario",
                "representativeScenarioId": hit,
            }
            continue
        if hit:
            exclusions[k] = {
                "reason": "parameter_variant_of_scenario",
                "representativeScenarioId": hit,
                "note": "representative may be designed or pending",
            }
            continue
        # display-ish names that slipped into interactive_ctx
        if k.endswith(display_suffixes) or any(
            x in k for x in ("honesty", "badge", "note-only")
        ):
            exclusions[k] = {
                "reason": "display_or_status_readout",
                "detail": "Not a primary user action; asserted as UI outcome inside other scenarios",
            }
            continue
        uncovered.append(k)

    for k in sorted(displayish):
        exclusions.setdefault(
            k,
            {
                "reason": "non_interactive_or_display_key",
                "detail": "Key lacked interactive handler context in ±6 lines",
                "file": key_files.get(k),
            },
        )

    # --- 5) Recount honesty ---
    status = Counter(s.get("status") for s in catalog["scenarios"])
    designed_counts = {p: 0 for p in PLATFORMS}
    executed_counts = {p: 0 for p in PLATFORMS}
    feature = Counter()
    for s in catalog["scenarios"]:
        if s.get("status") != "designed":
            continue
        feature[s.get("featureArea") or "unknown"] += 1
        for p in PLATFORMS:
            pv = (s.get("platforms") or {}).get(p) or {}
            if pv.get("applies"):
                designed_counts[p] += 1
                if pv.get("executedFullChain"):
                    executed_counts[p] += 1

    honesty = catalog.setdefault("honesty", {})
    honesty.update(
        {
            "adr": "0624",
            "recordedAt": NOW,
            "designCompleteForCurrentSurfaces": False,
            "executionResumed": False,
            "executionNotResumedReason": "t431u: catalog design unfinished — inventory still has uncovered interactive Keys",
            "designedScenarioCount": status["designed"],
            "designedScenarioCountUnique": status["designed"],
            "designedPerPlatform": designed_counts,
            "designedFullChainPerPlatform": designed_counts,
            "gapToDesignPerPlatform": {p: 10000 - designed_counts[p] for p in PLATFORMS},
            "executedFullChainCount": executed_counts["linux"],
            "executedFullChainPerPlatform": executed_counts,
            "densityBarMet": False,
            "floorPerPlatform": 10000,
            "hardCeilingNote": (
                f"ADR0624 design continuation: designed={status['designed']}. "
                f"Uncovered interactive Keys remain={len(uncovered)}. "
                "NOT design-complete. Execution not resumed."
            ),
            "featureAreaCoverage": dict(feature),
            "uncoveredInteractiveKeyCount": len(uncovered),
        }
    )
    honesty["adr0624"] = {
        "recordedAt": NOW,
        "baselineTip": "6b2eb44e",
        "mode": "design_only",
        "executionResumed": False,
        "designCompleteForCurrentSurfaces": False,
        "demoteCounts": dict(demote_counts),
        "rewrites": sorted(set(rewrites)),
        "additionsCount": len(additions),
        "additionIds": [s["scenarioId"] for s in additions],
        "designedAfter": status["designed"],
        "designedPerPlatform": designed_counts,
        "gapToDesignPerPlatform": {p: 10000 - designed_counts[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed_counts,
        "interactiveKeysTotal": len(interactive),
        "interactiveKeysMappedToScenario": len(mapped),
        "interactiveKeysExcluded": len([k for k in exclusions if k in interactive]),
        "interactiveKeysUncovered": len(uncovered),
        "didNotRunFlutterTests": True,
        "didNotCommitNewTestImplementations": True,
    }
    if "adr0623" in honesty:
        honesty["adr0623"]["designCompleteClaimRevoked"] = (
            "Parent rejected design-complete; superseded by ADR0624 inventory continuation"
        )
        honesty["adr0623"]["supersededBy"] = "0624"

    catalog["adr"] = "0624"
    catalog["recordedAt"] = NOW
    catalog.setdefault("policy", {})["designCompleteBeforeExecution"] = True
    catalog["policy"]["executionResumed"] = False
    catalog["policy"]["designCompleteForCurrentSurfaces"] = False
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")

    # inventory json for coverage tool
    inv = json.loads(INVENTORY.read_text())
    inv["adr"] = "0624"
    inv["priorAdr"] = "0623"
    inv["baselineTip"] = "6b2eb44e"
    inv["recordedAt"] = NOW
    inv["slice0624"] = {
        "mode": "design_only",
        "executionResumed": False,
        "designCompleteForCurrentSurfaces": False,
        "designedUnique": status["designed"],
        "designedPerPlatform": designed_counts,
        "gapToDesignPerPlatform": {p: 10000 - designed_counts[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed_counts,
        "demoteCounts": dict(demote_counts),
        "additionsCount": len(additions),
        "uncoveredInteractiveKeyCount": len(uncovered),
        "didNotRunFlutterTests": True,
    }
    pp = inv.setdefault("perPlatform", {})
    for p in PLATFORMS:
        slot = pp.setdefault(p, {})
        if isinstance(slot, dict):
            slot["catalogDesignedFullChain"] = designed_counts[p]
            slot["catalogExecutedFullChain"] = executed_counts[p]
            slot["catalogGapToDesignFloor"] = 10000 - designed_counts[p]
    INVENTORY.write_text(json.dumps(inv, ensure_ascii=False, indent=2) + "\n")

    EVIDENCE.mkdir(parents=True, exist_ok=True)
    control_inv = {
        "adr": "0624",
        "recordedAt": NOW,
        "stableInteractiveKeyCount": len(interactive),
        "mappedToDesignedScenario": {k: v for k, v in sorted(mapped.items())},
        "excluded": {k: exclusions[k] for k in sorted(exclusions) if k in interactive or k in displayish},
        "uncoveredInteractiveKeys": uncovered,
        "uncoveredCount": len(uncovered),
        "designCompleteForCurrentSurfaces": False,
        "statement": (
            "Inventory maps each stable interactive Key to a designed scenario, an explicit exclusion, "
            "or uncovered. Design is NOT complete while uncoveredInteractiveKeys is non-empty."
        ),
    }
    # exclude blob is huge — keep uncovered + summary stats + sample exclusions
    control_inv_light = {
        "adr": "0624",
        "recordedAt": NOW,
        "stableInteractiveKeyCount": len(interactive),
        "mappedCount": len(mapped),
        "excludedInteractiveCount": len([k for k in interactive if k in exclusions]),
        "displayKeyCount": len(displayish),
        "uncoveredCount": len(uncovered),
        "uncoveredInteractiveKeys": uncovered,
        "exclusionReasonCounts": dict(
            Counter(
                (exclusions[k].get("reason") for k in interactive if k in exclusions)
            )
        ),
        "mappedSample": {k: mapped[k] for k in list(sorted(mapped))[:40]},
        "designCompleteForCurrentSurfaces": False,
        "demoteCounts": dict(demote_counts),
        "additionsCount": len(additions),
        "additionIds": [s["scenarioId"] for s in additions],
        "clonesRemoved": dict(demote_counts),
        "surfacesAdded": [s["scenarioId"] for s in additions],
        "statement": control_inv["statement"],
    }
    (EVIDENCE / "interactive-control-inventory.json").write_text(
        json.dumps(control_inv_light, ensure_ascii=False, indent=2) + "\n"
    )
    # full uncovered list already inside; also write full exclusion map separately if needed
    (EVIDENCE / "interactive-control-exclusions.json").write_text(
        json.dumps(
            {k: exclusions[k] for k in sorted(exclusions) if k in interactive},
            ensure_ascii=False,
            indent=2,
        )
        + "\n"
    )

    review = {
        "adr": "0624",
        "mode": "design_only",
        "executionResumed": False,
        "designCompleteForCurrentSurfaces": False,
        "designedUnique": status["designed"],
        "designedPerPlatform": designed_counts,
        "gapToDesignFloorPerPlatform": {p: 10000 - designed_counts[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed_counts,
        "clonesRemoved": dict(demote_counts),
        "surfacesAdded": [s["scenarioId"] for s in additions],
        "remainingUncoveredInteractiveKeys": len(uncovered),
        "uncoveredSample": uncovered[:80],
        "featureAreaCoverage": dict(feature),
    }
    (EVIDENCE / "design-review.json").write_text(
        json.dumps(review, ensure_ascii=False, indent=2) + "\n"
    )
    md = [
        "# Evidence — ADR 0624 catalog design continuation (t431u)",
        "",
        f"- Recorded: `{NOW}` (Asia/Shanghai)",
        "- **Design-complete: NO**",
        "- **Execution resumed: NO**",
        "",
        f"- Designed unique: **{status['designed']}**",
        f"- Interactive Keys mined: **{len(interactive)}**",
        f"- Mapped to designed scenarios: **{len(mapped)}**",
        f"- Excluded (param/display/etc.): **{len([k for k in interactive if k in exclusions])}**",
        f"- **Still uncovered: {len(uncovered)}**",
        "",
        "## Designed per platform",
        "",
        "| Platform | Designed | Gap | Executed |",
        "| --- | ---: | ---: | ---: |",
    ]
    for p in PLATFORMS:
        md.append(
            f"| {p} | {designed_counts[p]} | {10000 - designed_counts[p]} | {executed_counts[p]} |"
        )
    md += ["", "## Clones / weak removed", ""]
    for k, v in sorted(demote_counts.items()):
        md.append(f"- `{k}`: {v}")
    md += ["", f"## Surfaces added ({len(additions)})", ""]
    for sid in [s["scenarioId"] for s in additions]:
        md.append(f"- `{sid}`")
    md += ["", "## Uncovered interactive Keys (remaining)", ""]
    for k in uncovered[:120]:
        md.append(f"- `{k}`" + (f" ({key_files.get(k)})" if k in key_files else ""))
    if len(uncovered) > 120:
        md.append(f"- … +{len(uncovered) - 120} more in interactive-control-inventory.json")
    md += [
        "",
        "## Statement",
        "",
        "Not design-complete: uncovered interactive product Keys remain.",
        "No flutter tests run; no test implementations committed.",
        "",
    ]
    (EVIDENCE / "README.md").write_text("\n".join(md))
    print(json.dumps(review, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
