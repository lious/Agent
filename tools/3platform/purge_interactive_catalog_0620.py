#!/usr/bin/env python3
"""ADR 0620 — honesty purge of interactive scenario catalog (t426u/t428u/t429u/t430u).

Reclassify every scenario as fullChainDesigned vs demoted. Demoted rows stay in
the file for audit but are removed from designed counts. Salvageable rows get
concrete data/logic/ui/response and honest platform chrome (no generic mobile
suffix paste). Collab prop-catalog index clones collapse to one representative
per distinct action.
"""
from __future__ import annotations

import json
import re
from collections import Counter
from copy import deepcopy
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "tools/3platform/phase40-interactive-scenario-catalog.json"
PLATFORMS = ["ios", "android", "windows", "linux", "macos", "web"]
FLOOR = 10000
TZ = ZoneInfo("Asia/Shanghai")

# Linux pilot scenarioIds that executed full-chain green (ADR 0619).
PILOT_LINUX = {
    "drawer.open.collabConflict",
    "drawer.open.aiExecution",
    "drawer.open.audioLoudness",
    "drawer.open.hdrColor",
    "drawer.open.preview3d",
    "drawer.open.qaErase",
    "settings.open.modelPacks",
    "settings.open.hwCodec",
    "settings.open.subscription",
    "settings.open.cloudQuota",
    "settings.open.localeA11y",
    "settings.open.releaseCompliance",
    "timeline.scrubRuler.nearStart",
    "timeline.scrubRuler.firstQuarter",
    "timeline.scrubRuler.mid",
    "timeline.scrubRuler.thirdQuarter",
    "timeline.scrubRuler.nearEnd",
    "media.insert.incrementsClips",
    "shell.editingBay.open.modelPackManager",
    "settings.a11y.selectLocale.en",
    "settings.a11y.selectLocale.ar",
    "settings.compliance.selectRegion.us",
    "hub.tool.open.captions",
}

# Keep one representative per collab action; demote numbered clones.
COLLAB_KEEP = {
    "collab.conflict.acceptLocal.prop-catalog-01": "collab.conflict.acceptLocal",
    "collab.conflict.acceptRemote.prop-catalog-01": "collab.conflict.acceptRemote",
    "collab.conflict.rebase.prop-catalog-rb-01": "collab.conflict.rebase",
}

DESKTOP_SHELL_NOTE = (
    "sharedDesktopShell: linux/windows/macos all mount desktop-workbench-shell "
    "with showDesktopPointerSplitters + showShortcutBadges "
    "(StudioPlatformUxKind.linuxDesktop / macOSDesktop; windows resolves to "
    "linuxDesktop profile). Identical asserts OK because product shares this shell."
)

MACOS_MODIFIER_NOTE = (
    "macOSDesktop usesMetaModifier=true (⌘ via DesktopInteractionPlatform.macOS); "
    "linux/windows use Ctrl. Pointer splitters still shown."
)

WEB_CHROME = (
    "webDesktop: showWebBrowserDraftBanner + showCrossDeviceHandoff; "
    "draftStorageLabel=浏览器草稿（IndexedDB）; "
    "showLocalDraftDirectory=false; stowNativeOnlyCapabilitiesInSettings=true; "
    "pointer splitters still shown on wide web."
)

MOBILE_CHROME = (
    "mobileCompact (StudioPlatformUxKind.mobileCompact): "
    "creation-hub-bottom-nav when on hub; useLargeTouchCtas=true; "
    "showDesktopPointerSplitters=false; showShortcutBadges=false; "
    "stowNativeOnlyCapabilitiesInSettings=true; draftStorageLabel=本机草稿; "
    "touch primary (no desktop pointer splitters)."
)


def strip_mobile_suffix(text: str) -> str:
    if not text:
        return text
    # Drop pasted "| mobile: ..." tails.
    return re.split(r"\s*\|\s*mobile:\s*", text, maxsplit=1)[0].strip()


def is_key_scrape(s: dict) -> bool:
    dist = str(s.get("distinctness", ""))
    sid = s.get("scenarioId", "")
    if "Distinct Key surface" in dist:
        return True
    if sid.startswith("pro.surface.interact."):
        return True
    if re.search(r"Distinct actionable Key ", dist):
        # shell.interact.* key scrapes
        sh = s.get("shared") or {}
        resp = str(sh.get("interactionResponse", ""))
        if "or control disabled" in resp or "honest unavailable" in resp:
            return True
    return False


def is_escape_hatch(s: dict) -> bool:
    blobs = []
    sh = s.get("shared") or {}
    blobs.append(str(sh.get("interactionResponse", "")))
    blobs.append(str(sh.get("uiDisplay", "")))
    for p in (s.get("platforms") or {}).values():
        if isinstance(p, dict):
            blobs.append(str(p.get("interactionResponse", "")))
            blobs.append(str(p.get("uiDisplay", "")))
    blob = "\n".join(blobs)
    return (
        "or control disabled" in blob
        or "honest unavailable" in blob
        or "or control disabled with honest reason" in blob
    )


def is_display_only_tap(s: dict) -> bool:
    sid = s.get("scenarioId", "")
    logic = str((s.get("shared") or {}).get("logic", ""))
    # Title/note/badge/warning/status Key taps that do not change product state.
    if re.search(
        r"tap [a-z0-9_.$-]*(title|note|badge|warnings?|status)\b",
        logic,
        re.I,
    ):
        return True
    if sid.endswith("-title") or sid.endswith("-note") or sid.endswith("-badge"):
        if "tap" in logic.lower():
            return True
    if re.search(r"p\d+-.*-(title|note|badge|warnings?|status)$", sid):
        return True
    return False


def is_index_clone(s: dict) -> bool:
    sid = s.get("scenarioId", "")
    if re.search(r"prop-catalog-\d+", sid) or re.search(r"prop-catalog-rb-\d+", sid):
        return sid not in COLLAB_KEEP
    return False


def has_generic_mobile_suffix(s: dict) -> bool:
    for p in ("ios", "android"):
        pd = (s.get("platforms") or {}).get(p) or {}
        if "| mobile:" in str(pd.get("uiDisplay", "")) or "| mobile:" in str(
            pd.get("interactionResponse", "")
        ):
            return True
    return False


def demotion_reasons(s: dict) -> list[str]:
    reasons = []
    if is_key_scrape(s):
        reasons.append("key_scrape")
    if is_escape_hatch(s):
        reasons.append("escape_hatch_assert")
    if is_display_only_tap(s):
        reasons.append("display_only_tap")
    if is_index_clone(s):
        reasons.append("param_index_clone")
    # Generic mobile suffix alone is salvageable via rewrite; mark for rewrite
    # but do not demote solely for that.
    return reasons


def rewrite_shared_concrete(s: dict) -> None:
    """Tighten salvageable shared fields; no escape hatches."""
    sid = s["scenarioId"]
    sh = s.setdefault("shared", {})
    # Known concrete patterns by prefix / id.
    if sid.startswith("drawer.open."):
        entry = sid.split(".", 2)[-1]
        sh["data"] = (
            f"Seed DesktopWorkbenchSession with demo clips; route=workbench; "
            f"drawer closed (drawerTool unset)"
        )
        sh["logic"] = (
            f"Tap workbench-drawer-tab-{entry}; session.drawerTool becomes {entry}"
        )
        # keep ui/response if already concrete; else set
        if "or control" in str(sh.get("interactionResponse", "")):
            sh["interactionResponse"] = f"session.drawerTool.name == '{entry}'"
    elif sid.startswith("settings.open."):
        entry = sid.split(".", 2)[-1]
        sh["data"] = (
            "Seed DesktopWorkbenchSession; route=workbench; settingsOpen=false"
        )
        sh["logic"] = (
            f"Tap workbench-settings then settings-entry-{entry}; "
            f"settingsOpen=true and settingsEntry={entry}"
        )
        if "or control" in str(sh.get("interactionResponse", "")):
            sh["interactionResponse"] = (
                f"session.settingsEntry.name == '{entry}'; settings-panel-body visible"
            )
    elif sid.startswith("timeline.scrubRuler."):
        sh["data"] = (
            "Seed DesktopWorkbenchSession with duration>0 and playheadUs known"
        )
        sh["logic"] = (
            "Pointer-down/move/up on workbench-ruler at scenario fraction; "
            "playheadUs changes from before"
        )
        sh["uiDisplay"] = "workbench-ruler + workbench-timecode reflect new playhead"
        sh["interactionResponse"] = (
            "session.playheadUs != before and session.playheadUs > 0"
        )
    elif sid == "media.insert.incrementsClips":
        sh["data"] = "Seed DesktopWorkbenchSession; record clips.length before"
        sh["logic"] = "Tap media-insert"
        sh["uiDisplay"] = "media-insert remains; timeline clip widgets increase"
        sh["interactionResponse"] = "session.clips.length > before"
    elif sid.startswith("shell.editingBay.open."):
        panel = sid.split(".")[-1]
        sh["data"] = (
            "Seed DesktopWorkbenchSession; workbench hosts settings/drawer/editing-bay"
        )
        sh["logic"] = (
            f"Navigate so panel for {panel} is shown "
            f"(settings-entry / drawer tool / inspector binding)"
        )
        sh["uiDisplay"] = f"panel Key for {panel} visible (e.g. model-pack-manager-panel)"
        sh["interactionResponse"] = (
            f"session settingsEntry/drawerTool/inspector binds to {panel}"
        )
    elif sid.startswith("hub.") or sid.startswith("hub.open") or "hub." in sid[:4]:
        if not sh.get("data") or sh.get("data") in ("Workbench",):
            sh["data"] = (
                "Seed CreationDraftsController + DesktopWorkbenchSession; "
                "route may start at hub"
            )
    elif sid.startswith("collab.conflict."):
        action = sid.split(".")[2] if sid.count(".") >= 2 else sid
        sh["data"] = (
            "Acquire collab lease; local UpsertCaptionsIntent; "
            "ingestRemote proposal with same cue id and conflicting text"
        )
        if "acceptLocal" in sid:
            sh["logic"] = (
                "Open drawer collabConflict; expand; tap collab-accept-local for proposal"
            )
            sh["uiDisplay"] = (
                "collab-conflict-row visible before; gone after; Conflicts: 0"
            )
            sh["interactionResponse"] = (
                "conflicts empty; captionsOf shows local text"
            )
        elif "acceptRemote" in sid:
            sh["logic"] = (
                "Open drawer collabConflict; expand; tap collab-accept-remote for proposal"
            )
            sh["uiDisplay"] = (
                "collab-conflict-row visible before; gone after; Conflicts: 0"
            )
            sh["interactionResponse"] = (
                "conflicts empty; captionsOf shows remote text"
            )
        elif "rebase" in sid:
            sh["logic"] = (
                "Open drawer collabConflict; expand; tap collab-rebase for proposal"
            )
            sh["uiDisplay"] = (
                "conflict row resolves via rebase path; Conflicts count drops"
            )
            sh["interactionResponse"] = (
                "proposal rebased into local history; conflicts empty or reduced"
            )
    elif sid.startswith("prefab.apply."):
        asset = sid[len("prefab.apply.") :]
        sh["data"] = (
            f"Open PrefabAssetBrowser with official manifest; select asset {asset}; "
            f"workbench session accepts apply"
        )
        sh["logic"] = (
            f"Tap prefab-apply-{asset} (or prefab-apply-card-{asset})"
        )
        sh["uiDisplay"] = (
            "workbench-applied-prefabs list / honesty badge updates for this asset; "
            "prefab-honesty-badge remains non-claiming"
        )
        sh["interactionResponse"] = (
            f"session applied-prefab binding includes {asset} "
            f"(LUT/transition/caption style/sticker as typed)"
        )
    elif sid.startswith("prefab.card.select."):
        asset = sid[len("prefab.card.select.") :]
        sh["data"] = (
            "Open prefab-asset-library-panel / PrefabAssetBrowser with official manifest"
        )
        sh["logic"] = f"Tap prefab-card-{asset}"
        sh["uiDisplay"] = (
            f"prefab-card-{asset} selected; prefab-asset-detail shows license/sha"
        )
        sh["interactionResponse"] = (
            f"browser selection binds detail pane to asset id {asset}"
        )
    elif sid == "chrome.openCheatsheet":
        sh["data"] = "Seed DesktopWorkbenchSession; cheatsheet closed"
        sh["logic"] = "Tap workbench-cheatsheet-toggle"
        sh["uiDisplay"] = "workbench-cheatsheet visible"
        sh["interactionResponse"] = "cheatsheet open state true"
    elif sid == "chrome.backToHub":
        sh["data"] = "Seed drafts+session; route=workbench"
        sh["logic"] = "Tap workbench-back-to-hub (or equivalent hub nav control)"
        sh["uiDisplay"] = "creation-hub-screen visible after nav"
        sh["interactionResponse"] = "route returns to StudioDesktopRoute.hub"
    elif sid == "chrome.titleEdit":
        sh["data"] = "Seed DesktopWorkbenchSession with editable title"
        sh["logic"] = "Tap workbench-title-field; enter 'Catalog Title 0620'"
        sh["uiDisplay"] = "title field shows 'Catalog Title 0620'"
        sh["interactionResponse"] = "session/draft title == 'Catalog Title 0620'"

    # Final escape scrub on kept rows.
    for key in ("interactionResponse", "uiDisplay"):
        val = str(sh.get(key, ""))
        val = re.sub(
            r",?\s*or control disabled with honest(?: unavailable)? reason",
            "",
            val,
            flags=re.I,
        )
        val = re.sub(r";\s*related status/result widgets update when action applies", "", val)
        val = re.sub(r";\s*related status widgets update when action applies", "", val)
        sh[key] = val.strip(" ;")


def platform_ui_for(s: dict, platform: str, base_ui: str, base_resp: str) -> tuple[str, str, str]:
    """Return (uiDisplay, interactionResponse, platformization) for platform."""
    sid = s["scenarioId"]
    base_ui = strip_mobile_suffix(base_ui)
    base_resp = strip_mobile_suffix(base_resp)
    feature = s.get("featureArea", "")

    if platform in ("linux", "windows", "macos"):
        ui = base_ui
        resp = base_resp
        # Explicit shared-shell honesty.
        if platform == "macos" and (
            "cheatsheet" in sid or "shortcut" in sid.lower() or feature == "shell_chrome"
        ):
            resp = f"{resp}; {MACOS_MODIFIER_NOTE}" if resp else MACOS_MODIFIER_NOTE
        note = "desktopShellShared"
        if platform == "macos":
            note = "desktopShellShared+metaModifier"
        return ui, resp, note

    if platform == "web":
        # Web-specific chrome from StudioPlatformUxProfile.webDesktop.
        if sid.startswith("hub.") or "draft" in sid or feature == "creation_hub":
            ui = (
                f"{base_ui}; web: creation-hub / draft chrome shows "
                f"web browser draft banner (showWebBrowserDraftBanner) and "
                f"IndexedDB draft label — not 本地草稿目录"
            )
            resp = (
                f"{base_resp}; web: draft persistence path is IndexedDB "
                f"(draftStorageLabel=浏览器草稿（IndexedDB）); handoff chrome may show"
            )
        elif sid.startswith("settings.") or "modelPack" in sid or "hwCodec" in sid:
            ui = (
                f"{base_ui}; web: native-only capabilities stowed in settings "
                f"(stowNativeOnlyCapabilitiesInSettings); no local model/hardware strip"
            )
            resp = (
                f"{base_resp}; web: local model/hardware capability tiles hidden "
                f"(showLocalModelAndHardwareCapabilities=false)"
            )
        else:
            ui = f"{base_ui}; web: {WEB_CHROME}"
            resp = f"{base_resp}; web encode/download paths use browser chrome when export"
        return ui, resp, "webDesktop"

    # ios / android — mobileCompact real chrome, not pasted suffix.
    if sid.startswith("hub.") or feature == "creation_hub":
        ui = (
            f"{base_ui}; mobile: creation-hub-bottom-nav visible "
            f"(showBottomNavigation); compact hub tool grid; large touch CTAs"
        )
        resp = (
            f"{base_resp}; mobile: navigation via bottom-nav + route push; "
            f"same CreationDraftsController contract"
        )
        return ui, resp, "mobileCompact"
    if sid.startswith("drawer.") or sid.startswith("settings.") or sid.startswith("shell.editingBay"):
        ui = (
            f"{base_ui}; mobile: drawer/settings presented as compact sheet / "
            f"stacked route (no desktop pointer splitters); large touch CTAs"
        )
        resp = (
            f"{base_resp}; mobile: same session field contract; "
            f"touch hit targets use useLargeTouchCtas"
        )
        return ui, resp, "mobileCompact"
    if sid.startswith("timeline.") or sid.startswith("media."):
        ui = (
            f"{base_ui}; mobile: ruler/timeline use touch drag "
            f"(showDesktopPointerSplitters=false); compact transport chrome"
        )
        resp = (
            f"{base_resp}; mobile: playhead updates from touch gesture on ruler"
        )
        return ui, resp, "mobileCompact"
    if sid.startswith("collab."):
        ui = (
            f"{base_ui}; mobile: collab conflict list in compact drawer/sheet; "
            f"large accept/rebase CTAs"
        )
        resp = f"{base_resp}; mobile: same conflict resolution contract"
        return ui, resp, "mobileCompact"
    # Default mobile
    ui = f"{base_ui}; mobile: {MOBILE_CHROME}"
    resp = f"{base_resp}; mobile: touch primary; same controller contract"
    return ui, resp, "mobileCompact"


def rewrite_platforms(s: dict) -> None:
    sh = s.get("shared") or {}
    base_ui = str(sh.get("uiDisplay", ""))
    base_resp = str(sh.get("interactionResponse", ""))
    plats = s.setdefault("platforms", {})
    for p in PLATFORMS:
        pd = plats.get(p)
        if not isinstance(pd, dict):
            pd = {"applies": False}
            plats[p] = pd
        if not pd.get("applies"):
            # Keep applies:false only — drop stale pasted fields.
            plats[p] = {"applies": False}
            continue
        ui, resp, platzn = platform_ui_for(s, p, base_ui, base_resp)
        new_pd = {
            "applies": True,
            "uiDisplay": ui,
            "interactionResponse": resp,
            "platformization": platzn,
        }
        if p in ("linux", "windows", "macos"):
            new_pd["sharedDesktopShellNote"] = DESKTOP_SHELL_NOTE
        # Preserve optional data/logic overrides if present and non-generic.
        for opt in ("data", "logic"):
            if opt in pd and pd[opt] and "| mobile:" not in str(pd[opt]):
                new_pd[opt] = pd[opt]
        plats[p] = new_pd


def rename_collab_keep(s: dict) -> None:
    sid = s["scenarioId"]
    if sid in COLLAB_KEEP:
        new_id = COLLAB_KEEP[sid]
        s["scenarioId"] = new_id
        s["distinctness"] = (
            f"Representative collab action {new_id.split('.')[-1]} "
            f"(numbered prop-catalog clones demoted — same product contract)"
        )
        s["notes"] = (
            "ADR 0620: kept one representative per distinct action "
            "(acceptLocal / acceptRemote / rebase); index variants demoted."
        )


def main() -> None:
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    scenarios = catalog["scenarios"]
    before_unique = len(scenarios)
    before_per = Counter()
    for s in scenarios:
        for p in PLATFORMS:
            if ((s.get("platforms") or {}).get(p) or {}).get("applies"):
                before_per[p] += 1

    demoted_breakdown: Counter = Counter()
    kept = []
    demoted = []
    reason_samples: dict[str, list[str]] = {}

    for s in scenarios:
        s = deepcopy(s)
        reasons = demotion_reasons(s)
        # Collab keep representatives: strip index-clone reason if in KEEP map
        if s["scenarioId"] in COLLAB_KEEP:
            reasons = [r for r in reasons if r != "param_index_clone"]
            # Also clear escape if any (these are concrete)
            reasons = [r for r in reasons if r != "escape_hatch_assert"]

        if reasons:
            for r in reasons:
                demoted_breakdown[r] += 1
                reason_samples.setdefault(r, [])
                if len(reason_samples[r]) < 5:
                    reason_samples[r].append(s["scenarioId"])
            s["classification"] = "demoted"
            s["status"] = "demoted"
            s["fullChainRequired"] = False
            s["demotionReasons"] = reasons
            s["demotedBy"] = "ADR0620"
            # Keep platforms applies for audit but designed count ignores demoted.
            demoted.append(s)
            continue

        # Salvage / keep as full-chain designed.
        rename_collab_keep(s)
        rewrite_shared_concrete(s)
        # If still escape after rewrite, demote.
        if is_escape_hatch(s):
            demoted_breakdown["escape_hatch_assert_post_rewrite"] += 1
            s["classification"] = "demoted"
            s["status"] = "demoted"
            s["fullChainRequired"] = False
            s["demotionReasons"] = ["escape_hatch_assert"]
            s["demotedBy"] = "ADR0620"
            demoted.append(s)
            continue

        rewrite_platforms(s)
        s["classification"] = "fullChainDesigned"
        s["status"] = "designed"
        s["fullChainRequired"] = True
        s.pop("demotionReasons", None)
        if has_generic_mobile_suffix(s):
            # Should be gone after rewrite_platforms; assert scrub.
            rewrite_platforms(s)
        kept.append(s)

    # Deduplicate scenarioIds after rename (safety).
    seen = set()
    uniq_kept = []
    for s in kept:
        if s["scenarioId"] in seen:
            demoted_breakdown["duplicate_after_rename"] += 1
            s = deepcopy(s)
            s["classification"] = "demoted"
            s["status"] = "demoted"
            s["demotionReasons"] = ["duplicate_after_rename"]
            demoted.append(s)
            continue
        seen.add(s["scenarioId"])
        uniq_kept.append(s)

    all_scenarios = uniq_kept + demoted
    designed_per = Counter()
    for s in uniq_kept:
        for p in PLATFORMS:
            if ((s.get("platforms") or {}).get(p) or {}).get("applies"):
                designed_per[p] += 1

    # Verify pilots still designed.
    designed_ids = {s["scenarioId"] for s in uniq_kept}
    missing_pilots = sorted(PILOT_LINUX - designed_ids)
    if missing_pilots:
        raise SystemExit(f"Pilot scenarioIds demoted by mistake: {missing_pilots}")

    now = datetime.now(TZ).strftime("%Y-%m-%dT%H:%M:%S%z")
    now = now[:-2] + ":" + now[-2:]

    honesty = catalog.get("honesty") or {}
    honesty.update(
        {
            "adr": "0620",
            "purge": {
                "beforeUniqueClaimed": before_unique,
                "beforeDesignedPerPlatform": dict(before_per),
                "afterFullChainDesignedUnique": len(uniq_kept),
                "demotedCount": len(demoted),
                "demotedBreakdown": dict(demoted_breakdown),
                "demotionReasonSamples": reason_samples,
                "collabClonePolicy": (
                    "Keep one representative per distinct action: "
                    "acceptLocal / acceptRemote / rebase. Numbered "
                    "prop-catalog-NN / prop-catalog-rb-NN clones demoted "
                    "(same product contract)."
                ),
                "genericMobileSuffix": (
                    "Removed pasted '| mobile:' tails; mobile/web overrides "
                    "name real chrome from StudioPlatformUxProfile "
                    "(creation-hub-bottom-nav, IndexedDB banner, Meta vs Ctrl, "
                    "pointer splitters, large touch CTAs)."
                ),
                "sharedDesktopShell": DESKTOP_SHELL_NOTE,
            },
            "designedScenarioCount": len(uniq_kept),
            "designedScenarioCountUnique": len(uniq_kept),
            "designedFullChainPerPlatform": {p: designed_per[p] for p in PLATFORMS},
            "designedPerPlatform": {p: designed_per[p] for p in PLATFORMS},
            "demotedCount": len(demoted),
            "demotedBreakdown": dict(demoted_breakdown),
            "floorPerPlatform": FLOOR,
            "gapToDesignPerPlatform": {
                p: max(0, FLOOR - designed_per[p]) for p in PLATFORMS
            },
            "executedFullChainCount": 23,
            "executedFullChainPerPlatform": {
                "ios": 0,
                "android": 0,
                "windows": 0,
                "linux": 23,
                "macos": 0,
                "web": 0,
            },
            "pilot0619": honesty.get("pilot0619"),
            "cannotInventFluffToHit10000": True,
            "densityBarMet": False,
            "hardCeilingNote": (
                f"After ADR 0620 honesty purge: unique fullChainDesigned="
                f"{len(uniq_kept)} (was claimed {before_unique}). "
                f"Demoted={len(demoted)}. Per-platform designed="
                f"{dict(designed_per)}. Cannot hit 10000/platform without new "
                f"product surfaces — do not mint template/escape-hatch rows."
            ),
        }
    )
    # Keep useful product surface notes if present.
    catalog["honesty"] = honesty
    catalog["adr"] = "0620"
    catalog["recordedAt"] = now
    catalog["policy"] = catalog.get("policy") or {}
    catalog["policy"]["densityBarMet"] = False
    catalog["policy"]["formalGatesMarked"] = False
    catalog["policy"]["counting"] = "v5+fullChain+t430u+ADR0620honesty"
    catalog["policy"]["coveredInteractiveUiMeans"] = (
        "executed full-chain catalog scenarios per platform only; "
        "scenario must be classification=fullChainDesigned; "
        "adapters assert that platform's uiDisplay/interactionResponse"
    )
    catalog["scenarios"] = all_scenarios
    catalog["legacyAudit"] = catalog.get("legacyAudit") or {}
    catalog["legacyAudit"]["adr0620Purge"] = {
        "beforeUnique": before_unique,
        "afterFullChainDesigned": len(uniq_kept),
        "demoted": len(demoted),
        "breakdown": dict(demoted_breakdown),
    }

    CATALOG.write_text(
        json.dumps(catalog, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )

    summary = {
        "beforeUnique": before_unique,
        "beforePerPlatform": dict(before_per),
        "afterFullChainDesigned": len(uniq_kept),
        "afterPerPlatform": {p: designed_per[p] for p in PLATFORMS},
        "demoted": len(demoted),
        "demotedBreakdown": dict(demoted_breakdown),
        "executed": {"linux": 23},
        "gapTo10000": {p: max(0, FLOOR - designed_per[p]) for p in PLATFORMS},
        "missingPilots": missing_pilots,
    }
    out = ROOT / "docs/implementation/evidence/phase40-interactive-catalog-0620"
    out.mkdir(parents=True, exist_ok=True)
    (out / "purge-summary.json").write_text(
        json.dumps(summary, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(summary, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
