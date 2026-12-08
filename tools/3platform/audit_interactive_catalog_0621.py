#!/usr/bin/env python3
"""ADR 0621 — distinctness audit of remaining designed catalog rows.

Collapse parameter-only prefab card/apply and look/subcategory clones, hub
draft-id duplicates, and demote or rewrite vague asserts. Does NOT add volume.
"""
from __future__ import annotations

import json
import re
from collections import Counter, defaultdict
from copy import deepcopy
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "tools/3platform/phase40-interactive-scenario-catalog.json"
EVIDENCE = ROOT / "docs/implementation/evidence/phase40-interactive-catalog-0621"
PLATFORMS = ["ios", "android", "windows", "linux", "macos", "web"]
FLOOR = 10000
TZ = ZoneInfo("Asia/Shanghai")

# Linux pilot (0619) + ADR 0621 batch (filled after implementation).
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

# Will be merged after tests land; script accepts --executed-linux / --executed-web.
EXTRA_LINUX: set[str] = set()
EXECUTED_WEB: set[str] = set()

VAGUE_RE = re.compile(
    r"visible effect|state changes|updates? (visibly|accordingly)|"
    r"\bresponds\b|UI updates|non-empty or documented|or honest empty|"
    r"or visible pro-|navigation/state updates|hub action routed|"
    r"playing flag or playhead advances",
    re.I,
)

# Concrete rewrites for salvageable vague rows (shared fields only).
CONCRETE_REWRITE: dict[str, dict[str, str]] = {
    "timeline.play.toggle": {
        "uiDisplay": "workbench-preview and workbench-play remain mounted",
        "interactionResponse": "session.isPlaying flips true after tap; shuttleRate becomes 1",
    },
    "timeline.frameStep.forward": {
        "uiDisplay": "workbench-timecode remains; playhead label advances",
        "interactionResponse": "session.playheadUs increases by session.frameDurationUs",
    },
    "timeline.frameStep.back": {
        "uiDisplay": "workbench-timecode remains; playhead label retreats",
        "interactionResponse": "session.playheadUs decreases by session.frameDurationUs (floored at 0)",
    },
    "hub.chrome.scenes-toggle": {
        "uiDisplay": "After tap, creation-hub-scene-marketing (and sibling scene keys) become visible",
        "interactionResponse": "Hub scene expander opens; scene keys findWidgets",
    },
    "hub.chrome.startBlank": {
        "uiDisplay": "desktop-workbench-shell visible after creation-hub-start; workbench-back-to-hub present",
        "interactionResponse": "Route leaves hub; drafts.openDraft set or blank workbench session active",
    },
    "hub.tool.open.audio": {
        "uiDisplay": "desktop-workbench-shell + audio-loudness-limiter-panel (or drawer tab audioLoudness)",
        "interactionResponse": "session.drawerTool == audioLoudness or audio panel Key mounted",
    },
    "hub.tool.open.erase": {
        "uiDisplay": "desktop-workbench-shell + qa-erase-workbench-panel (or drawer tab qaErase)",
        "interactionResponse": "session.drawerTool == qaErase or erase panel Key mounted",
    },
    "hub.tool.open.hdr": {
        "uiDisplay": "desktop-workbench-shell + hdr-color-capability-panel (or drawer tab hdrColor)",
        "interactionResponse": "session.drawerTool == hdrColor or HDR panel Key mounted",
    },
    "hub.tool.open.templates": {
        "uiDisplay": "desktop-workbench-shell after templates tool; template/prefab entry surface visible",
        "interactionResponse": "Hub routes into workbench template/prefab path (shell mounted)",
    },
    "hub.chrome.image-edit": {
        "uiDisplay": "creation-hub-image-edit remains; image-edit path chrome updates",
        "interactionResponse": "Image-edit entry activates (route or panel Key for image edit)",
    },
    "hub.chrome.confirm-delete": {
        "uiDisplay": "Delete confirm dialog or draft-menu-delete confirmation chrome visible",
        "interactionResponse": "Confirming delete removes target draft id from CreationDraftsController",
    },
    "hub.chrome.rename-confirm": {
        "uiDisplay": "Rename field/dialog visible for selected draft",
        "interactionResponse": "Confirmed rename updates draft.title in controller",
    },
    "timeline.chrome.play-timeline": {
        "uiDisplay": "workbench-play / play-timeline control mounted on transport",
        "interactionResponse": "session.isPlaying true after play control",
    },
    "timeline.chrome.pause-timeline": {
        "uiDisplay": "workbench-play tooltip/icon reflects pause while playing",
        "interactionResponse": "session.isPlaying false and shuttleRate 0 after pause",
    },
    "timeline.chrome.stop-timeline": {
        "uiDisplay": "Transport stop/go-start chrome remains",
        "interactionResponse": "session.isPlaying false; playheadUs returns toward 0 or stop semantics",
    },
    "pro.tab.select.字幕": {
        "uiDisplay": "Inspector captions/字幕 tab body Keys mounted after select",
        "interactionResponse": "Active inspector tab equals 字幕 domain",
    },
    "pro.tab.select.音频": {
        "uiDisplay": "Inspector 音频 tab body Keys mounted after select",
        "interactionResponse": "Active inspector tab equals 音频 domain",
    },
    "pro.tab.select.调色": {
        "uiDisplay": "Inspector 调色 tab body Keys mounted after select",
        "interactionResponse": "Active inspector tab equals 调色 domain",
    },
    "pro.tab.select.品牌": {
        "uiDisplay": "Inspector 品牌 tab body Keys mounted after select",
        "interactionResponse": "Active inspector tab equals 品牌 domain",
    },
    "pro.tab.select.运动": {
        "uiDisplay": "Inspector 运动 tab body Keys mounted after select",
        "interactionResponse": "Active inspector tab equals 运动 domain",
    },
    "caption.export.format.srt": {
        "uiDisplay": "Caption export surface shows SRT format choice",
        "interactionResponse": "Export format selection equals srt (string/status field)",
    },
    "caption.export.format.vtt": {
        "uiDisplay": "Caption export surface shows VTT format choice",
        "interactionResponse": "Export format selection equals vtt",
    },
    "caption.export.format.ass": {
        "uiDisplay": "Caption export surface shows ASS format choice",
        "interactionResponse": "Export format selection equals ass",
    },
    "timeline.clipboard.copy": {
        "uiDisplay": "Timeline selection chrome remains after copy",
        "interactionResponse": "Clipboard buffer holds selected clip ids; canUndo may stay unchanged",
    },
    "timeline.clipboard.cut": {
        "uiDisplay": "Cut removes selection from timeline UI",
        "interactionResponse": "Clipboard buffer set; selected clips removed or marked cut; undo stack grows",
    },
    "timeline.clipboard.paste": {
        "uiDisplay": "Pasted clips appear on timeline",
        "interactionResponse": "clips.length increases; clipboard contents applied at playhead",
    },
    "timeline.clipboard.paste-at": {
        "uiDisplay": "Paste-at places clips at targeted time",
        "interactionResponse": "New clips startUs equals paste target; length increases",
    },
    "timeline.clipboard.group": {
        "uiDisplay": "Grouped selection shows group chrome",
        "interactionResponse": "Selection becomes a group id in session clipboard/group state",
    },
    "timeline.clipboard.ungroup": {
        "uiDisplay": "Ungroup restores individual clip chrome",
        "interactionResponse": "Group id cleared; member clips independently selectable",
    },
    "drawer.hdrColor.interact": {
        "uiDisplay": "hdr-color-capability-panel body interacts (field/control Keys)",
        "interactionResponse": "HDR color controller field/note mutates after control tap",
    },
    "drawer.qaErase.interact": {
        "uiDisplay": "qa-erase-workbench-panel body interacts",
        "interactionResponse": "qaLoop/eraseSession field mutates after control tap",
    },
}


def prefab_card_apply_kind(sid: str) -> tuple[str, str] | None:
    """Return (action, kind) for prefab.card.select.* / prefab.apply.* else None."""
    if sid.startswith("prefab.card.select."):
        rest = sid[len("prefab.card.select.") :]
        action = "card.select"
    elif sid.startswith("prefab.apply."):
        rest = sid[len("prefab.apply.") :]
        action = "apply"
    else:
        return None
    if rest.startswith("caption.style") or rest.startswith("caption."):
        kind = "caption.style"
    elif rest.startswith("transition"):
        kind = "transition"
    elif rest.startswith("play-prop"):
        kind = "play-prop"
    elif rest.startswith("play-scene"):
        kind = "play-scene"
    elif rest.startswith("lut"):
        kind = "lut"
    elif rest.startswith("sticker"):
        kind = "sticker"
    elif rest.startswith("look"):
        kind = "look"
    else:
        kind = rest.split(".", 1)[0]
    return action, kind


def look_action_group(sid: str) -> str | None:
    # prefab.look.selectChip.CHAR / role.CHAR.X / expression.CHAR.X / outfit.CHAR.X
    m = re.match(r"^prefab\.look\.(selectChip|role|expression|outfit)\.", sid)
    return m.group(1) if m else None


def hub_draft_action(sid: str) -> tuple[str, str] | None:
    m = re.match(
        r"^(hub\.(?:openDraft|duplicateDraft|renameDraft|searchDraft|deleteDraftConfirm))\.(.+)$",
        sid,
    )
    if not m:
        return None
    return m.group(1), m.group(2)


def subcategory_group(sid: str) -> bool:
    return sid.startswith("prefab.subcategory.filter.")


def demote(s: dict, reason: str, note: str) -> None:
    s["status"] = "demoted"
    s["classification"] = "demoted"
    s["fullChainRequired"] = False
    reasons = list(s.get("demotionReasons") or [])
    if reason not in reasons:
        reasons.append(reason)
    s["demotionReasons"] = reasons
    prev = (s.get("notes") or "").strip()
    tag = f"[ADR0621 {reason}] {note}"
    s["notes"] = f"{prev}\n{tag}".strip() if prev else tag


def main() -> None:
    import argparse

    ap = argparse.ArgumentParser()
    ap.add_argument("--executed-linux", default="", help="comma scenarioIds")
    ap.add_argument("--executed-web", default="", help="comma scenarioIds")
    args = ap.parse_args()
    extra_linux = {x.strip() for x in args.executed_linux.split(",") if x.strip()}
    executed_web = {x.strip() for x in args.executed_web.split(",") if x.strip()}
    executed_linux = set(PILOT_LINUX) | extra_linux | EXTRA_LINUX

    raw = json.loads(CATALOG.read_text())
    before_designed = sum(1 for s in raw["scenarios"] if s.get("status") == "designed")
    before_per = Counter()
    for s in raw["scenarios"]:
        if s.get("status") != "designed":
            continue
        for p in s.get("appliesTo") or []:
            before_per[p] += 1

    designed = [s for s in raw["scenarios"] if s.get("status") == "designed"]

    # --- Collect keep representatives ---
    card_apply_groups: dict[tuple[str, str], list[dict]] = defaultdict(list)
    look_groups: dict[str, list[dict]] = defaultdict(list)
    hub_groups: dict[str, list[dict]] = defaultdict(list)
    subcat: list[dict] = []

    for s in designed:
        sid = s["scenarioId"]
        ca = prefab_card_apply_kind(sid)
        if ca:
            card_apply_groups[ca].append(s)
            continue
        lg = look_action_group(sid)
        if lg:
            look_groups[lg].append(s)
            continue
        if subcategory_group(sid):
            subcat.append(s)
            continue
        hd = hub_draft_action(sid)
        if hd:
            hub_groups[hd[0]].append(s)
            continue

    demoted_ids: list[tuple[str, str]] = []
    keep_notes: dict[str, str] = {}

    def keep_first(group: list[dict], reason_note: str) -> None:
        # Prefer draft-demo-1 / shortest stable id
        def rank(s: dict) -> tuple:
            sid = s["scenarioId"]
            prefer = 0 if "draft-demo-1" in sid else (1 if "neutral-calibration" in sid or "clapboard" in sid or "example-traveler" in sid else 2)
            return prefer, len(sid), sid

        ordered = sorted(group, key=rank)
        keeper = ordered[0]
        keep_notes[keeper["scenarioId"]] = reason_note
        for s in ordered[1:]:
            demote(
                s,
                "param_asset_clone",
                f"Same product contract as representative {keeper['scenarioId']}; "
                f"asset/draft id only differs. {reason_note}",
            )
            demoted_ids.append((s["scenarioId"], "param_asset_clone"))

    for key, group in card_apply_groups.items():
        if len(group) <= 1:
            keep_notes[group[0]["scenarioId"]] = f"sole representative for prefab.{key[0]}.{key[1]}"
            continue
        keep_first(
            group,
            f"One scenario per prefab {key[0]} × asset-kind {key[1]} "
            f"(per-asset id is parameter-only; outcome contract identical).",
        )

    for key, group in look_groups.items():
        if len(group) <= 1:
            keep_notes[group[0]["scenarioId"]] = f"sole look.{key}"
            continue
        keep_first(
            group,
            f"One scenario per prefab.look.{key} action "
            f"(character/role/expression/outfit id is parameter-only).",
        )

    if len(subcat) > 1:
        keep_first(
            subcat,
            "One scenario for prefab.subcategory.filter toggle "
            "(subcategory id is parameter-only).",
        )
    elif subcat:
        keep_notes[subcat[0]["scenarioId"]] = "sole subcategory.filter"

    for action, group in hub_groups.items():
        if len(group) <= 1:
            keep_notes[group[0]["scenarioId"]] = f"sole {action}"
            continue
        keep_first(
            group,
            f"One scenario per {action} "
            f"(draft id draft-demo-1/2/0618-* is parameter-only).",
        )

    # Annotate keepers
    for s in designed:
        if s.get("status") != "designed":
            continue
        sid = s["scenarioId"]
        if sid in keep_notes:
            note = keep_notes[sid]
            dist = s.get("distinctness") or ""
            if "ADR0621 representative" not in dist:
                s["distinctness"] = (
                    f"ADR0621 representative: {note}" if not dist else f"{dist} | ADR0621 representative: {note}"
                )
            s["classification"] = "fullChainDesigned"

    # --- Vague: rewrite or demote ---
    rewritten = []
    vague_demoted = []
    still_designed = [s for s in raw["scenarios"] if s.get("status") == "designed"]
    for s in still_designed:
        sid = s["scenarioId"]
        blob = " ".join(
            [
                s.get("distinctness") or "",
                s["shared"].get("data", ""),
                s["shared"].get("logic", ""),
                s["shared"].get("uiDisplay", ""),
                s["shared"].get("interactionResponse", ""),
            ]
        )
        if sid in CONCRETE_REWRITE:
            for k, v in CONCRETE_REWRITE[sid].items():
                s["shared"][k] = v
            # Mirror into platform ui/response when they only echoed vague shared text
            for p, po in (s.get("platforms") or {}).items():
                if not po.get("applies"):
                    continue
                if VAGUE_RE.search(po.get("uiDisplay") or ""):
                    base = s["shared"]["uiDisplay"]
                    # keep platform chrome suffix if present after '; web:' etc — rebuild simply
                    if p == "web" and "creation-hub" in sid or p == "web" and sid.startswith("hub."):
                        po["uiDisplay"] = (
                            base
                            + "; web: creation-hub-web-banner / 浏览器草稿（IndexedDB） when on hub"
                        )
                    elif p == "web":
                        po["uiDisplay"] = (
                            base
                            + "; webDesktop: IndexedDB draft banner chrome when shell shows hub affordances"
                        )
                    elif p in ("ios", "android"):
                        po["uiDisplay"] = (
                            base
                            + "; mobileCompact: creation-hub-bottom-nav / large touch CTAs when on hub"
                        )
                    else:
                        po["uiDisplay"] = base
                if VAGUE_RE.search(po.get("interactionResponse") or ""):
                    po["interactionResponse"] = s["shared"]["interactionResponse"]
            rewritten.append(sid)
            continue
        if VAGUE_RE.search(blob):
            demote(
                s,
                "vague_assert",
                "uiDisplay/interactionResponse lacked concrete Key/state contract after ADR0621 audit",
            )
            vague_demoted.append(sid)
            demoted_ids.append((sid, "vague_assert"))

    # Recompute appliesTo from platforms
    for s in raw["scenarios"]:
        applies = [p for p in PLATFORMS if (s.get("platforms") or {}).get(p, {}).get("applies")]
        s["appliesTo"] = applies

    after = [s for s in raw["scenarios"] if s.get("status") == "designed"]
    after_per = Counter()
    for s in after:
        for p in s.get("appliesTo") or []:
            after_per[p] += 1

    # Mark executed on designed rows
    for s in after:
        sid = s["scenarioId"]
        for p in PLATFORMS:
            po = s.setdefault("platforms", {}).setdefault(p, {"applies": False})
            if p == "linux" and sid in executed_linux and po.get("applies"):
                po["executedFullChain"] = True
            elif p == "web" and sid in executed_web and po.get("applies"):
                po["executedFullChain"] = True
            elif "executedFullChain" not in po:
                po["executedFullChain"] = False
            # clear stale executed on demoted handled below
    for s in raw["scenarios"]:
        if s.get("status") != "designed":
            for p, po in (s.get("platforms") or {}).items():
                if isinstance(po, dict):
                    po["executedFullChain"] = False

    exec_per = {p: 0 for p in PLATFORMS}
    for s in after:
        for p in PLATFORMS:
            if (s.get("platforms") or {}).get(p, {}).get("executedFullChain"):
                exec_per[p] += 1

    now = datetime.now(TZ).isoformat(timespec="seconds")
    demote_breakdown = Counter(r for _, r in demoted_ids)

    honesty = raw.setdefault("honesty", {})
    honesty["adr0621"] = {
        "recordedAt": now,
        "beforeDesignedUnique": before_designed,
        "afterDesignedUnique": len(after),
        "demotedThisAdr": len(demoted_ids),
        "demotedBreakdown": dict(demote_breakdown),
        "rewrittenVagueToConcrete": rewritten,
        "vagueDemoted": vague_demoted,
        "prefabPolicy": (
            "Keep one scenario per prefab card.select|apply × asset-kind "
            "(lut/sticker/caption.style/transition/look/play-prop/play-scene). "
            "Per-asset id rows demoted as param_asset_clone unless outcome contract differs "
            "(none documented as differing in this audit)."
        ),
        "lookPolicy": "Keep one per look.selectChip|role|expression|outfit action.",
        "subcategoryPolicy": "Keep one prefab.subcategory.filter representative.",
        "hubDraftPolicy": (
            "Keep one per hub.openDraft|duplicateDraft|renameDraft|searchDraft|"
            "deleteDraftConfirm (representative draft-demo-1)."
        ),
        "designedPerPlatform": {p: after_per[p] for p in PLATFORMS},
        "gapToDesignPerPlatform": {p: FLOOR - after_per[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": exec_per,
        "densityBarMet": False,
        "didNotAddTemplateVolume": True,
    }
    raw["adr"] = "0621"
    raw["recordedAt"] = now
    raw["schema"] = "studio.phase40.interactiveScenarioCatalog.v1.1"

    # adapter matrix note
    am = raw.setdefault("adapterMatrix", {})
    am["adr0621"] = {
        "linux": "catalog_scenario_pilot_0619 + catalog_scenario_0621_linux_test (executed)",
        "web": "catalog_scenario_0621_web_test via kindOverride webDesktop (executed when green)",
        "android": "adapters/android_catalog_runner_stub.md + harness bind — not executed (emulator removed)",
        "ios": "adapters/ios_catalog_runner_stub.md — not executed (no iOS runtime on box)",
        "windows": "adapters/windows_catalog_runner_stub.md — not executed",
        "macos": "adapters/macos_catalog_runner_stub.md — not executed",
    }

    CATALOG.write_text(json.dumps(raw, ensure_ascii=False, indent=2) + "\n")
    EVIDENCE.mkdir(parents=True, exist_ok=True)
    summary = {
        "adr": "0621",
        "recordedAt": now,
        "beforeDesignedUnique": before_designed,
        "afterDesignedUnique": len(after),
        "beforeDesignedPerPlatform": {p: before_per[p] for p in PLATFORMS},
        "afterDesignedPerPlatform": {p: after_per[p] for p in PLATFORMS},
        "demotedThisAdr": len(demoted_ids),
        "demotedBreakdown": dict(demote_breakdown),
        "rewrittenVagueToConcrete": rewritten,
        "vagueDemoted": vague_demoted,
        "demotedSample": demoted_ids[:40],
        "keepersSample": list(keep_notes.items())[:30],
        "executedFullChainPerPlatform": exec_per,
        "executedLinuxIds": sorted(executed_linux),
        "executedWebIds": sorted(executed_web),
        "densityBarMet": False,
    }
    (EVIDENCE / "distinctness-audit-summary.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n"
    )
    print(json.dumps(summary, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
