#!/usr/bin/env python3
"""ADR 0622 — demote scrub param clones, clear web false credit, align honesty."""
from __future__ import annotations

import json
from collections import Counter
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "tools/3platform/phase40-interactive-scenario-catalog.json"
INVENTORY = ROOT / "tools/3platform/phase40-distinct-coverage-inventory.json"
TZ = ZoneInfo("Asia/Shanghai")
NOW = datetime.now(TZ).isoformat(timespec="seconds")

SCRUB_DEMOTE = {
    "timeline.scrubRuler.nearStart",
    "timeline.scrubRuler.firstQuarter",
    "timeline.scrubRuler.thirdQuarter",
    "timeline.scrubRuler.nearEnd",
}
KEEP_SCRUB = "timeline.scrubRuler.mid"

LINUX_EXECUTED = {
    # 0619 pilot after 0622 scrub demote + rewritten asserts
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
    KEEP_SCRUB,
    "media.insert.incrementsClips",
    "shell.editingBay.open.modelPackManager",
    "settings.a11y.selectLocale.en",
    "settings.a11y.selectLocale.ar",
    "settings.compliance.selectRegion.us",
    "hub.tool.open.captions",
    # 0621
    "hub.openDraft.draft-demo-1",
    "hub.duplicateDraft.draft-demo-1",
    "hub.searchDraft.draft-demo-1",
    "hub.chrome.scenes-toggle",
    "hub.chrome.startBlank",
    "hub.tool.open.audio",
    "hub.tool.open.erase",
    "hub.tool.open.hdr",
    "hub.tool.open.templates",
    "timeline.play.toggle",
    "timeline.frameStep.forward",
    "timeline.frameStep.back",
    "timeline.markIn.atPlayhead",
    "timeline.markOut.atPlayhead",
    # 0622
    "settings.close.after.modelPacks",
    "settings.close.after.hwCodec",
    "settings.close.after.subscription",
    "settings.close.after.cloudQuota",
    "settings.close.after.localeA11y",
    "settings.close.after.releaseCompliance",
    "drawer.switch.collabConflict_to_aiExecution",
    "drawer.switch.aiExecution_to_audioLoudness",
    "drawer.switch.audioLoudness_to_hdrColor",
    "drawer.switch.hdrColor_to_preview3d",
    "drawer.switch.preview3d_to_qaErase",
    "drawer.switch.qaErase_to_collabConflict",
    "hub.renameDraft.draft-demo-1",
    "hub.deleteDraftConfirm.draft-demo-1",
    "hub.chrome.newDraft",
    "settings.a11y.selectLocale.zh-Hans",
    "settings.a11y.selectLocale.ja",
    "settings.a11y.selectLocale.es",
    "settings.compliance.selectRegion.cn",
    "settings.compliance.selectRegion.eu",
    "settings.compliance.selectRegion.uk",
    "settings.compliance.selectRegion.jp",
    "shell.editingBay.open.aiExecution",
    "shell.editingBay.open.collabConflict",
    "shell.editingBay.open.audioLoudness",
    "shell.editingBay.open.hdrColor",
    "shell.editingBay.open.preview3d",
    "shell.editingBay.open.qaErase",
}

WEB_SIMULATION = {
    "hub.openDraft.draft-demo-1",
    "hub.duplicateDraft.draft-demo-1",
    "hub.searchDraft.draft-demo-1",
    "hub.chrome.scenes-toggle",
    "hub.chrome.startBlank",
    "hub.tool.open.audio",
    "timeline.play.toggle",
    "timeline.frameStep.forward",
    "timeline.frameStep.back",
    "timeline.markIn.atPlayhead",
    "timeline.markOut.atPlayhead",
}

STRENGTHENED = {
    "settings.a11y.selectLocale.en",
    "settings.a11y.selectLocale.ar",
    "settings.compliance.selectRegion.us",
    "hub.tool.open.captions",
    "hub.tool.open.audio",
    "hub.tool.open.erase",
    "hub.tool.open.hdr",
}

PLATFORMS = ["ios", "android", "windows", "linux", "macos", "web"]


def main() -> None:
    catalog = json.loads(CATALOG.read_text())
    demoted_scrub = []
    for s in catalog["scenarios"]:
        sid = s["scenarioId"]
        platforms = s.setdefault("platforms", {})
        # demote scrub fraction clones
        if sid in SCRUB_DEMOTE:
            if s.get("status") != "demoted":
                s["status"] = "demoted"
                s["classification"] = "demoted_param_scrub_fraction"
                s["fullChainRequired"] = False
                s["notes"] = (
                    (s.get("notes") or "")
                    + " | ADR0622: scrub fraction variant of timeline.scrubRuler.mid — parameter-only (t421u); demoted from designed+executed"
                ).strip(" |")
                demoted_scrub.append(sid)
            for p, pv in platforms.items():
                if isinstance(pv, dict):
                    pv["executedFullChain"] = False
                    pv["executedCreditRevoked"] = "ADR0622 scrub fraction param clone"
        # clear ALL web executedFullChain (VM kindOverride ≠ Web runtime)
        web = platforms.get("web")
        if isinstance(web, dict) and web.get("executedFullChain"):
            web["executedFullChain"] = False
            web["webChromeWidgetSimulation"] = sid in WEB_SIMULATION
            web["executedCreditRevoked"] = (
                "ADR0622: VM webDesktop kindOverride is widget simulation, not --platform chrome"
            )
        # set linux executed flags from honest set
        linux = platforms.get("linux")
        if isinstance(linux, dict) and linux.get("applies"):
            linux["executedFullChain"] = sid in LINUX_EXECUTED and s.get("status") == "designed"
        # strengthen shared asserts text for rewritten scenarios
        if sid in STRENGTHENED and s.get("status") == "designed":
            shared = s.setdefault("shared", {})
            if sid.startswith("settings.a11y.selectLocale"):
                shared["uiDisplay"] = (
                    "After tap: i055-rtl-indicator + panel.title strings match selected locale; "
                    "LocaleAccessibilityPanel Directionality matches RTL/LTR"
                )
                shared["interactionResponse"] = (
                    "Visible selected-locale UI strings change; Directionality under LocaleAccessibilityPanel updates"
                )
            elif sid.startswith("settings.compliance.selectRegion"):
                shared["uiDisplay"] = (
                    "compliance-region-policy title Region: <policy.label> updates; "
                    "storeRestricted/cloudAi flags match RegionPolicyCatalog"
                )
                shared["interactionResponse"] = (
                    "Selecting a different region first then target proves policy readout change (not key-still-present)"
                )
            elif sid.startswith("hub.tool.open."):
                shared["uiDisplay"] = (
                    "desktop-workbench-shell + concrete drawer panel Key visible "
                    "(no OR escape-hatch)"
                )
                shared["interactionResponse"] = (
                    "session.drawerTool equals mapped StudioFeatureEntry AND panel Key findsWidgets"
                )
        if sid == "hub.chrome.newDraft" and s.get("status") == "designed":
            s["shared"] = {
                "data": "Start at hub route with seeded drafts; record length/ids",
                "logic": "Tap creation-hub-new-draft → handleHubAction(newVideoProject) creates draft and openWorkbench",
                "uiDisplay": "desktop-workbench-shell + workbench-back-to-hub after create",
                "interactionResponse": "drafts.length +1; openDraft.id is the new id",
            }

    # recount
    status = Counter(s.get("status") for s in catalog["scenarios"])
    designed = {p: 0 for p in PLATFORMS}
    executed = {p: 0 for p in PLATFORMS}
    designed_ids = []
    linux_ex = []
    for s in catalog["scenarios"]:
        if s.get("status") != "designed":
            continue
        designed_ids.append(s["scenarioId"])
        for p in PLATFORMS:
            pv = (s.get("platforms") or {}).get(p) or {}
            if pv.get("applies"):
                designed[p] += 1
                if pv.get("executedFullChain"):
                    executed[p] += 1
                    if p == "linux":
                        linux_ex.append(s["scenarioId"])

    assert executed["linux"] == len(LINUX_EXECUTED), (
        executed["linux"],
        len(LINUX_EXECUTED),
        sorted(set(LINUX_EXECUTED) - set(linux_ex)),
        sorted(set(linux_ex) - set(LINUX_EXECUTED)),
    )
    assert executed["web"] == 0
    assert status["designed"] == 484, status  # 488 - 4 scrub

    honesty = catalog.setdefault("honesty", {})
    honesty.update(
        {
            "adr": "0622",
            "recordedAt": NOW,
            "designedScenarioCount": status["designed"],
            "designedScenarioCountUnique": status["designed"],
            "designedPerPlatform": designed,
            "designedFullChainPerPlatform": designed,
            "gapToDesignPerPlatform": {p: 10000 - designed[p] for p in PLATFORMS},
            "executedFullChainCount": executed["linux"],
            "executedFullChainPerPlatform": executed,
            "densityBarMet": False,
            "hardCeilingNote": (
                f"After ADR 0622: unique fullChainDesigned={status['designed']} "
                f"(0621 was 488; demoted {len(demoted_scrub)} scrub fraction clones). "
                f"Executed linux={executed['linux']}; web runtime executed=0 "
                f"(11 VM webDesktop simulations labeled, not counted). "
                "Cannot hit 10000/platform without new product surfaces."
            ),
        }
    )
    honesty["adr0622"] = {
        "recordedAt": NOW,
        "baselineTip": "6247b350",
        "demotedScrubFractionClones": sorted(demoted_scrub),
        "keptScrubScenarioId": KEEP_SCRUB,
        "rewrittenWeakAsserts": sorted(STRENGTHENED),
        "webRuntimeExecuted": 0,
        "webChromeWidgetSimulationCount": len(WEB_SIMULATION),
        "webChromeWidgetSimulationIds": sorted(WEB_SIMULATION),
        "webCreditPolicy": "VM StudioPlatformUxKind.webDesktop ≠ Web runtime; require flutter test --platform chrome",
        "hubToolAssertPolicy": "require both session.drawerTool AND panel Key (no OR)",
        "designedAfter": status["designed"],
        "designedPerPlatform": designed,
        "gapToDesignPerPlatform": {p: 10000 - designed[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed,
        "executedLinuxIds": sorted(linux_ex),
        "linuxPilotAfterRework": 19,
        "linux0621Rerun": 14,
        "linux0622New": 28,
        "linuxTotalExecuted": executed["linux"],
        "flutterCommands": {
            "pilot": "flutter test test/commercial/catalog_scenario_pilot_0619_linux_test.dart → 19/19",
            "linux0621": "flutter test test/commercial/catalog_scenario_0621_linux_test.dart → 14/14",
            "linux0622": "flutter test test/commercial/catalog_scenario_0622_linux_test.dart → 28/28",
        },
        "densityBarMet": False,
        "didNotAddTemplateVolume": True,
        "didNotReinstallAndroidEmulator": True,
    }
    # keep adr0621 block but annotate superseded executed web claim
    if "adr0621" in honesty:
        honesty["adr0621"]["supersededBy"] = "0622"
        honesty["adr0621"]["webExecutedClaimRevoked"] = (
            "11 were VM webDesktop simulation; not Web runtime"
        )

    catalog["adr"] = "0622"
    catalog["recordedAt"] = NOW
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")

    inv = json.loads(INVENTORY.read_text())
    inv["adr"] = "0622"
    inv["priorAdr"] = "0621"
    inv["baselineTip"] = "6247b350"
    inv["recordedAt"] = NOW
    inv["slice0622"] = {
        "counting": "v5 + full-chain + t430u + ADR0622 honesty rework",
        "ownerSteer": ["t421u", "t425u", "t426u", "t428u", "t430u"],
        "densityBarMet": False,
        "formalGatesMarked": False,
        "catalogPath": "tools/3platform/phase40-interactive-scenario-catalog.json",
        "designedUnique": status["designed"],
        "designedPerPlatform": designed,
        "gapToDesignPerPlatform": {p: 10000 - designed[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed,
        "demotedScrubFractionClones": sorted(demoted_scrub),
        "webRuntimeExecuted": 0,
        "webChromeWidgetSimulation": len(WEB_SIMULATION),
        "linuxPilotAfterRework": 19,
        "linux0621Rerun": 14,
        "linux0622New": 28,
        "linuxTotalExecutedFullChain": executed["linux"],
        "rewrittenWeakAsserts": sorted(STRENGTHENED),
        "didNotAddTemplateVolume": True,
    }
    # align perPlatform interactive counts if present
    pp = inv.setdefault("perPlatform", {})
    for p in PLATFORMS:
        slot = pp.setdefault(p, {})
        if isinstance(slot, dict):
            slot["catalogDesignedFullChain"] = designed[p]
            slot["catalogExecutedFullChain"] = executed[p]
            slot["catalogGapToDesignFloor"] = 10000 - designed[p]
    INVENTORY.write_text(json.dumps(inv, ensure_ascii=False, indent=2) + "\n")

    summary = {
        "designedUnique": status["designed"],
        "designedPerPlatform": designed,
        "executedFullChainPerPlatform": executed,
        "demotedScrub": sorted(demoted_scrub),
        "linuxExecutedCount": len(linux_ex),
        "webSimulation": len(WEB_SIMULATION),
    }
    out = ROOT / "docs/implementation/evidence/phase40-interactive-catalog-0622/rework-summary.json"
    out.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
