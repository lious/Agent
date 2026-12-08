#!/usr/bin/env python3
"""ADR 0625 — Finish remaining catalog design gaps (t431u). Design only; no tests."""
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
EVIDENCE = ROOT / "docs/implementation/evidence/phase40-interactive-catalog-design-0625"
LIB = ROOT / "packages/studio_editor_ui/lib"
TZ = ZoneInfo("Asia/Shanghai")
NOW = datetime.now(TZ).isoformat(timespec="seconds")
PLATFORMS = ["ios", "android", "windows", "linux", "macos", "web"]

DESKTOP = {"windows", "linux", "macos"}
DESKTOP_WEB = DESKTOP | {"web"}
ALL = set(PLATFORMS)
MOBILE = {"ios", "android"}
MOBILE_LINUX = MOBILE | {"linux"}


def demote(s: dict, classification: str, note: str) -> None:
    s["status"] = "demoted"
    s["classification"] = classification
    s["fullChainRequired"] = False
    s["notes"] = ((s.get("notes") or "") + " | " + note).strip(" |")
    for pv in (s.get("platforms") or {}).values():
        if isinstance(pv, dict):
            pv["executedFullChain"] = False
            pv["executedCreditRevoked"] = note[:140]


def platform_matrix(
    shared: dict,
    applies_to: set[str],
    *,
    desktop_reason: str = "Mounted on desktop workbench / pro phase chrome",
    mobile_reason_if_false: str = "Not mounted on mobileCompact; desktop/pro panel only",
    mobile_overlay: str = "",
    web_reason_if_true: str = "Available on webDesktop shell",
    web_reason_if_false: str = "Not exposed on webDesktop for this control",
    web_overlay: str = "",
) -> dict:
    """Build platforms.* with applies + appliesReason + full-chain UI/response."""
    out = {}
    for p in PLATFORMS:
        applies = p in applies_to
        if not applies:
            if p in MOBILE:
                reason = mobile_reason_if_false
            elif p == "web":
                reason = web_reason_if_false
            else:
                reason = "Not applicable on this platform for current product wiring"
            out[p] = {"applies": False, "appliesReason": reason}
            continue
        ui = shared["uiDisplay"]
        resp = shared["interactionResponse"]
        if p in MOBILE:
            reason = "Reachable via mobileCompact workbench chrome"
            ui += " | " + (
                mobile_overlay
                or "mobileCompact: large touch CTAs; panel may sit behind compact preview/media/inspector tabs"
            )
            resp += " | Compact navigation/session fields match mobileCompact profile"
        elif p == "web":
            reason = web_reason_if_true
            ui += " | " + (
                web_overlay
                or "webDesktop: hub uses creation-hub-web-banner / IndexedDB draft label; no native FS dialogs"
            )
            resp += " | Web profile flags (showWebBrowserDraftBanner/handoff) honored where hub-adjacent"
        elif p == "windows":
            reason = desktop_reason + " (windowsDesktop)"
            ui += " | windowsDesktop; Ctrl chord labels where shortcuts apply"
            resp += " | DesktopInteractionPlatform.windows routing where applicable"
        elif p == "macos":
            reason = desktop_reason + " (macOS desktop)"
            ui += " | macOS desktop; ⌘ chord labels where shortcuts apply"
            resp += " | DesktopInteractionPlatform.macOS routing where applicable"
        else:
            reason = desktop_reason + " (linuxDesktop reference)"
            ui += " | linuxDesktop reference chrome"
            resp += " | DesktopInteractionPlatform.linux routing where applicable"
        out[p] = {
            "applies": True,
            "appliesReason": reason,
            "uiDisplay": ui,
            "interactionResponse": resp,
        }
    return out


def scenario(sid, area, shared, applies_to, distinctness, notes="", **plat_kw) -> dict:
    return {
        "scenarioId": sid,
        "featureArea": area,
        "status": "designed",
        "fullChainRequired": True,
        "distinctness": distinctness,
        "notes": notes or "ADR0625 design",
        "shared": shared,
        "platforms": platform_matrix(shared, applies_to, **plat_kw),
        "appliesTo": [p for p in PLATFORMS if p in applies_to],
        "classification": "fullChainDesigned",
    }


def mine_interactive() -> set[str]:
    key_re = re.compile(r"""Key\(\s*['\"]([^'\"]+)['\"]\s*\)""")
    interactive = set()
    for path in LIB.rglob("*.dart"):
        lines = path.read_text(errors="ignore").splitlines()
        for i, line in enumerate(lines):
            for m in key_re.finditer(line):
                k = m.group(1)
                if "$" in k:
                    continue
                window = "\n".join(lines[max(0, i - 6) : min(len(lines), i + 8)])
                if re.search(
                    r"onPressed|onTap|onChanged|onSelected|onLongPress|onHorizontalDrag|"
                    r"onPanUpdate|onSubmitted|InkWell|GestureDetector|TextButton|OutlinedButton|"
                    r"FilledButton|IconButton|SwitchListTile|CheckboxListTile|ChoiceChip|FilterChip|"
                    r"Slider|TextField|DropdownButton|PopupMenuButton|Checkbox\(|Listener\(",
                    window,
                ):
                    interactive.add(k)
    return interactive


def main() -> None:
    catalog = json.loads(CATALOG.read_text())
    by_id = {s["scenarioId"]: s for s in catalog["scenarios"]}
    demote_counts: Counter[str] = Counter()
    additions: list[dict] = []

    # --- 1) Same-control duplicates ---
    for sid in [
        "shell.preview.motion-easing-preset",
        "shell.preview.motion-speed-toggle",
    ]:
        if sid in by_id and by_id[sid].get("status") == "designed":
            demote(
                by_id[sid],
                "demoted_duplicate_same_control",
                "ADR0625: duplicate of motion.easing.selectPreset / motion.speed.toggle — keep motion.* only",
            )
            demote_counts["motion_shell_preview_dupe"] += 1

    existing = {s["scenarioId"] for s in catalog["scenarios"]}
    designed_ids = {
        s["scenarioId"] for s in catalog["scenarios"] if s.get("status") == "designed"
    }

    def add(s: dict) -> None:
        if s["scenarioId"] in existing:
            # revive if demoted? skip
            return
        additions.append(s)
        existing.add(s["scenarioId"])
        designed_ids.add(s["scenarioId"])

    def S(sid, area, data, logic, ui, resp, applies, distinct, notes="", **kw):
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
                **kw,
            )
        )

    # --- 2) Uncovered keys → designed scenarios ---
    # p6 brand/review/filtergraph/word-delete
    S(
        "phase.p6.brand.apply",
        "p6_tools",
        "p6 brand panel mounted with starter brand available",
        "Tap p6-brand-apply",
        "Brand apply confirmation/diff updates; p6-brand-incomplete clears when complete",
        "Brand kit applied to project; incomplete flag false when requirements met",
        DESKTOP,
        "Brand apply distinct from starter seed / incomplete readout",
    )
    S(
        "phase.p6.brand.starter",
        "p6_tools",
        "p6 brand panel mounted",
        "Tap p6-brand-starter",
        "Starter brand fields populate",
        "Brand starter template loaded into editor state",
        DESKTOP,
        "Starter seed distinct from apply",
    )
    S(
        "phase.p6.filtergraph.compile",
        "p6_tools",
        "p6 filtergraph panel with a compilable graph",
        "Tap p6-filtergraph-compile",
        "p6-filtergraph-compiled / complex/unsupported notes update",
        "Compiled filtergraph non-null on success path",
        DESKTOP,
        "Filtergraph compile distinct from brand/silence",
    )
    S(
        "phase.p6.review.open",
        "p6_tools",
        "p6 review panel mounted",
        "Tap p6-review-open",
        "p6-review-body visible",
        "Review body opens with current notes",
        DESKTOP,
        "Open review distinct from add/markdown",
    )
    S(
        "phase.p6.review.add",
        "p6_tools",
        "Review panel open",
        "Tap p6-review-add",
        "New review row in p6-review-body",
        "Review list length +1",
        DESKTOP,
        "Add review note distinct from markdown export",
    )
    S(
        "phase.p6.review.markdown",
        "p6_tools",
        "Review has ≥1 note",
        "Tap p6-review-markdown",
        "Markdown export/status updates",
        "Markdown artifact/status success",
        DESKTOP,
        "Markdown export distinct from add",
    )
    S(
        "phase.p6.word.delete",
        "p6_tools",
        "Seed caption/word tokens in p6 text edit",
        "Tap p6-word-delete",
        "Selected word removed from transcript/timeline coupling UI",
        "Word token deleted from document",
        DESKTOP,
        "Word delete distinct from silence detect",
    )
    # alias incomplete as UI outcome of apply/starter — still design assert scenario via brand.apply
    # We'll map p6-brand-incomplete as alias of brand.apply in inventory

    # p7-p9 runners with SUCCESS contracts
    S(
        "phase.p7.modelRuntime.asr",
        "p7_runtime",
        "p7 model runtime settings mounted; ASR runtime available",
        "Tap p7-model-runtime-asr",
        "ASR runtime selection/status updates",
        "ASR runtime binding becomes active",
        DESKTOP_WEB,
        "ASR runtime select distinct from vision/simulate-peer",
    )
    S(
        "phase.p7.modelRuntime.simulatePeer",
        "p7_runtime",
        "p7 model runtime panel",
        "Tap p7-model-runtime-simulate-peer",
        "Peer simulation status updates",
        "Simulated peer session state mutates",
        DESKTOP_WEB,
        "Simulate peer distinct from ASR runtime",
    )
    S(
        "phase.p7.vision.track.success",
        "p7_runtime",
        "Vision track panel with trackable media",
        "Tap p7-vision-track",
        "p7-vision-track-note shows success/result",
        "Vision track result non-empty on success",
        DESKTOP,
        "Vision track success path",
    )
    S(
        "phase.p8.captionAi.run.success",
        "p8_ai",
        "Caption AI panel; ASR/caption runner available",
        "Tap p8-caption-ai-run",
        "p8-caption-ai-title/note show success with cues",
        "Caption AI produces cues — not refusal",
        DESKTOP,
        "Caption AI success distinct from matting/voice",
    )
    S(
        "phase.p8.matting.run.success",
        "p8_ai",
        "Matting panel; matting runner available",
        "Tap p8-matting-run",
        "p8-matting-title/note show matte result",
        "Matting result produced",
        DESKTOP,
        "Matting success distinct from caption/voice",
    )
    S(
        "phase.p8.voice.run.success",
        "p8_ai",
        "Voice panel; voice runner available",
        "Tap p8-voice-run",
        "p8-voice-title/note show voice result",
        "Voice enhance/result produced",
        DESKTOP,
        "Voice success distinct from caption/matting",
    )
    S(
        "phase.p9.sceneCut.run.success",
        "p9_pipeline",
        "Scene cut panel; detector available",
        "Tap p9-scene-cut-run",
        "p9-scene-cut-title shows cuts",
        "Scene cuts list non-empty on success",
        DESKTOP,
        "Scene cut success",
    )
    S(
        "phase.p9.captionTranslate.run.success",
        "p9_pipeline",
        "Caption translate panel; translator available",
        "Tap p9-caption-translate-run",
        "p9-caption-translate-title shows translated cues",
        "Translated captions produced",
        DESKTOP,
        "Caption translate success",
    )
    S(
        "phase.p9.aiPipeline.compile.success",
        "p9_pipeline",
        "AI pipeline panel with compilable graph",
        "Tap p9-ai-pipeline-compile",
        "p9-ai-pipeline-title shows compiled pipeline",
        "Pipeline compile succeeds",
        DESKTOP,
        "AI pipeline compile success",
    )
    S(
        "phase.p9.handoff.refresh",
        "p9_pipeline",
        "Handoff panel mounted",
        "Tap p9-handoff-refresh",
        "p9-handoff-status refreshes",
        "Handoff status fields update",
        DESKTOP_WEB,
        "Handoff refresh distinct from simulate-peer",
        web_overlay="webDesktop handoff uses showCrossDeviceHandoff chrome",
    )
    S(
        "phase.p9.handoff.simulatePeer",
        "p9_pipeline",
        "Handoff panel mounted",
        "Tap p9-handoff-simulate-peer",
        "p9-handoff-status shows simulated peer",
        "Simulated peer adoption state mutates",
        DESKTOP_WEB,
        "Simulate peer distinct from refresh",
    )

    # peer adopt
    S(
        "peer.adopt.hash",
        "collab_edit",
        "Peer adopt UI with hash field",
        "Enter/confirm peer-adopt-hash",
        "Hash adoption status updates",
        "Peer project adopted by hash",
        DESKTOP_WEB,
        "Adopt by hash distinct from adopt video",
    )
    S(
        "peer.adopt.video",
        "collab_edit",
        "Peer adopt UI with video path",
        "Confirm peer-adopt-video",
        "Video adoption status updates",
        "Peer project adopted from video reference",
        DESKTOP_WEB,
        "Adopt video distinct from hash",
    )

    # pointer timeline
    S(
        "pointer.zoom",
        "pointer_timeline",
        "Pointer timeline mounted",
        "Drag pointer-zoom slider to a new zoom",
        "pointer-surface scale changes; zoom readout updates",
        "Pointer timeline zoom factor mutates",
        DESKTOP_WEB,
        "Pointer zoom distinct from scrollbar/window",
    )
    S(
        "pointer.scrollbar",
        "pointer_timeline",
        "Pointer timeline zoomed so overflow exists",
        "Interact with pointer-scrollbar",
        "Visible window pans along timeline",
        "Scroll offset mutates without changing zoom",
        DESKTOP_WEB,
        "Scrollbar pan distinct from zoom",
    )
    S(
        "pointer.window.apply",
        "pointer_timeline",
        "Adjust pointer-window-frame then apply",
        "Tap pointer-window-apply",
        "Applied window reflected on pointer-surface",
        "Pointer window range commits",
        DESKTOP_WEB,
        "Window apply distinct from frame scrub alone",
    )
    S(
        "pointer.window.frame",
        "pointer_timeline",
        "Pointer window controls visible",
        "Adjust pointer-window-frame control",
        "Frame window preview updates before apply",
        "Pending window frame value mutates",
        DESKTOP_WEB,
        "Frame adjust distinct from apply",
    )
    S(
        "pointer.surface.dragMove",
        "pointer_timeline",
        "Pointer surface with a selectable clip",
        "Drag on pointer-surface to move selection",
        "Clip ghost/position updates on surface",
        "Pending pointer move gesture updates clip start preview",
        DESKTOP_WEB,
        "Surface drag move distinct from zoom/scroll",
    )

    # preview clip opacity (distinct from workbench-param-opacity / gesture slider)
    S(
        "preview.clipOpacity",
        "edit_gestures",
        "Clip selected; preview-clip-opacity control visible",
        "Adjust preview-clip-opacity",
        "Preview reflects opacity change",
        "Preview opacity value mutates for selected clip",
        DESKTOP_WEB,
        "Preview opacity control distinct from inspector param slider",
    )

    # pro chrome
    S(
        "pro.caption.secondary",
        "professional_inspector",
        "Pro caption tools visible",
        "Tap pro-caption-secondary",
        "Secondary caption tool state updates",
        "Secondary caption mode/tool activates",
        DESKTOP_WEB,
        "Secondary caption tool distinct from caption-add",
    )
    S(
        "pro.compactMenu",
        "professional_inspector",
        "Pro chrome with compact menu",
        "Tap pro-compact-menu",
        "Compact menu opens with pro actions",
        "Compact menu visibility true",
        DESKTOP_WEB | MOBILE,
        "Compact menu open is distinct from tab select",
        mobile_overlay="mobileCompact: pro-compact-menu is primary overflow for pro actions",
    )
    S(
        "pro.compound.toggle",
        "professional_inspector",
        "Compound clip available",
        "Tap pro-compound",
        "Compound state reflected in timeline/inspector",
        "Compound open/create state mutates",
        DESKTOP,
        "pro-compound chrome distinct from p12 compound pack",
    )
    S(
        "pro.detach",
        "professional_inspector",
        "Attached AV pair selected",
        "Tap pro-detach",
        "Detach confirmation/status; clips unlink in UI",
        "AV link detached — allowOutOfSync / unlink semantics",
        DESKTOP_WEB,
        "Detach distinct from unlink-persistent-audio",
    )
    S(
        "pro.detectBeats",
        "professional_inspector",
        "Audio clip selected; beat detect available",
        "Tap pro-detect-beats",
        "Beat markers/status update",
        "Detected beats written to timeline markers/plan",
        DESKTOP_WEB,
        "Detect beats distinct from p16-beat-detect panel",
    )
    S(
        "pro.mix.evaluate",
        "professional_inspector",
        "Mix tools visible",
        "Tap pro-mix-evaluate",
        "Mix evaluate readout updates",
        "Mix evaluation metrics mutate",
        DESKTOP_WEB,
        "Mix evaluate distinct from loudness measure",
    )
    S(
        "pro.readPixels",
        "professional_inspector",
        "Preview monitor mounted",
        "Tap pro-read-pixels",
        "Pixel readback result/note updates",
        "Read-pixels sample captured from preview",
        DESKTOP_WEB,
        "Read pixels distinct from scopes",
    )
    S(
        "pro.step",
        "timeline_transport",
        "Pro transport visible",
        "Tap pro-step",
        "Playhead advances one step; timecode updates",
        "PlayheadUs changes by step amount",
        DESKTOP_WEB | MOBILE,
        "pro-step distinct from workbench-frame-forward if different step semantics; assert step delta",
        mobile_overlay="mobileCompact transport chrome",
    )
    S(
        "pro.sync",
        "professional_inspector",
        "Multi-clip sync candidates selected",
        "Tap pro-sync",
        "Sync result/status updates",
        "Sync offsets applied to selection",
        DESKTOP_WEB,
        "pro-sync distinct from p12 multicam sync",
    )
    # pro-timeline-editor is container — will exclude as mount container

    # QA
    S(
        "qa.evaluate",
        "qa_erase",
        "QA panel mounted with evaluable content",
        "Tap qa-evaluate",
        "QA findings/status update",
        "QA evaluation report mutates",
        DESKTOP_WEB,
        "qa-evaluate distinct from erase propose/accept",
    )
    S(
        "qa.undo",
        "qa_erase",
        "QA action available to undo",
        "Tap qa-undo",
        "QA state reverts",
        "Last QA mutation undone",
        DESKTOP_WEB,
        "qa-undo distinct from erase-undo",
    )

    # rebind / storage refresh
    S(
        "timeline.rebind",
        "media_bin",
        "Offline/missing media banner conditions",
        "Tap rebind-timeline",
        "Rebind UI/status updates; offline banner may clear",
        "Timeline media rebound to new sources",
        DESKTOP_WEB,
        "Rebind timeline distinct from import",
    )
    S(
        "storage.refreshInventory",
        "shell_chrome",
        "Storage inventory panel",
        "Tap refresh-storage-inventory",
        "storage-inventory list refreshes",
        "Inventory entries reload",
        DESKTOP_WEB,
        "Refresh inventory distinct from budget/limit",
    )

    # transitions set/remove
    S(
        "transition.setDissolve",
        "timeline_transport",
        "Two adjacent clips selected",
        "Tap set-dissolve",
        "Dissolve transition appears between clips",
        "Dissolve transition created on timeline",
        DESKTOP_WEB,
        "Set dissolve distinct from set luma wipe",
    )
    S(
        "transition.removeDissolve",
        "timeline_transport",
        "Dissolve exists between clips",
        "Tap remove-dissolve",
        "Dissolve removed from timeline UI",
        "Dissolve transition deleted",
        DESKTOP_WEB,
        "Remove dissolve distinct from set",
    )
    S(
        "transition.setLumaWipe",
        "timeline_transport",
        "Two adjacent clips selected",
        "Tap set-luma-wipe",
        "Luma wipe transition appears",
        "Luma wipe transition created",
        DESKTOP_WEB,
        "Set luma wipe distinct from dissolve",
    )
    S(
        "transition.removeLumaWipe",
        "timeline_transport",
        "Luma wipe exists",
        "Tap remove-luma-wipe",
        "Luma wipe removed",
        "Luma wipe deleted",
        DESKTOP_WEB,
        "Remove luma wipe distinct from set",
    )

    # keyframes set/remove/hold
    S(
        "keyframe.opacity.set",
        "keyframe_curves",
        "Clip selected at playhead",
        "Tap set-opacity-keyframe",
        "Opacity keyframe marker appears",
        "Opacity keyframe added at playhead",
        DESKTOP_WEB,
        "Set opacity keyframe distinct from remove/hold",
    )
    S(
        "keyframe.opacity.remove",
        "keyframe_curves",
        "Opacity keyframe selected",
        "Tap remove-opacity-keyframe",
        "Opacity keyframe marker gone",
        "Opacity keyframe removed",
        DESKTOP_WEB,
        "Remove opacity keyframe distinct from set",
    )
    S(
        "keyframe.transform.set",
        "keyframe_curves",
        "Clip selected at playhead",
        "Tap set-transform-keyframe",
        "Transform keyframe marker appears",
        "Transform keyframe added",
        DESKTOP_WEB,
        "Set transform keyframe distinct from opacity keyframe",
    )
    S(
        "keyframe.transform.remove",
        "keyframe_curves",
        "Transform keyframe selected",
        "Tap remove-transform-keyframe",
        "Transform keyframe gone",
        "Transform keyframe removed",
        DESKTOP_WEB,
        "Remove transform keyframe distinct from set",
    )
    S(
        "keyframe.transform.hold",
        "keyframe_curves",
        "Transform keyframe selected",
        "Tap transform-keyframe-hold",
        "Hold interpolation state on transform key",
        "Transform key interpolation=hold",
        DESKTOP_WEB,
        "Transform hold distinct from opacity-keyframe-hold",
    )

    # resource attach/fork/etc
    S(
        "resource.attach",
        "shell_chrome",
        "Resource panel; file available",
        "Use resource-file-input / tap resource-attach",
        "Attachment listed in resource UI",
        "Resource attached to project",
        DESKTOP,
        "Attach distinct from fork/adopt",
        web_reason_if_false="Web uses blob/OPFS attach paths not this desktop file-input control",
    )
    S(
        "resource.fork",
        "shell_chrome",
        "Attached resource present",
        "Tap resource-fork",
        "Forked resource appears",
        "Writable fork created",
        DESKTOP,
        "Fork distinct from attach",
        web_reason_if_false="Desktop resource fork control not on webDesktop",
    )
    S(
        "resource.adoptWritable",
        "shell_chrome",
        "Fork/adopt UI available",
        "Tap resource-adopt-writable",
        "Writable adoption status updates",
        "Writable resource adopted",
        DESKTOP,
        "Adopt writable distinct from fork",
        web_reason_if_false="Desktop-only resource adopt control",
    )
    S(
        "resource.collectConsent",
        "shell_chrome",
        "Resource consent gate visible",
        "Tap resource-collect-consent",
        "Consent recorded UI",
        "Resource collection consent true",
        DESKTOP_WEB,
        "Collect consent distinct from GC consent",
    )
    S(
        "resource.projectInput",
        "shell_chrome",
        "Resource project input visible",
        "Set resource-project-input then confirm",
        "Project input path/name reflected",
        "Project input binding updates",
        DESKTOP,
        "Project input distinct from file-input attach",
        web_reason_if_false="Desktop path input; web uses IndexedDB/OPFS",
    )
    S(
        "resource.output",
        "shell_chrome",
        "Resource output control visible",
        "Set/confirm resource-output",
        "Output target reflected",
        "Output destination updates",
        DESKTOP,
        "Output target distinct from project input",
        web_reason_if_false="Desktop output path control",
    )
    S(
        "resource.report",
        "shell_chrome",
        "Resources present",
        "Tap resource-report",
        "Resource report view updates",
        "Report generated/shown",
        DESKTOP_WEB,
        "Resource report distinct from attach",
    )

    # resume timeline
    S(
        "timeline.resume",
        "timeline_transport",
        "Playback paused with resume affordance",
        "Tap resume-timeline",
        "Transport shows playing",
        "session.isPlaying true after resume",
        DESKTOP_WEB | MOBILE,
        "Resume distinct from play toggle from stopped",
        mobile_overlay="mobileCompact transport",
    )

    # ripple / slip
    S(
        "ripple.closeRange",
        "timeline_transport",
        "Timeline with a gap; set ripple-close-start/duration if needed",
        "Tap ripple-close-range",
        "Gap closes; neighboring clips reflow",
        "Ripple close applied across range",
        DESKTOP_WEB,
        "Close range distinct from ripple-delete/trim",
    )
    S(
        "ripple.closeStart",
        "timeline_transport",
        "Ripple close controls visible",
        "Adjust ripple-close-start",
        "Start field updates",
        "Pending close-start value mutates",
        DESKTOP_WEB,
        "Close-start param field for close-range — kept because it changes range bounds before apply",
    )
    S(
        "ripple.closeDuration",
        "timeline_transport",
        "Ripple close controls visible",
        "Adjust ripple-close-duration",
        "Duration field updates",
        "Pending close-duration mutates — distinct bound from start",
        DESKTOP_WEB,
        "Close-duration distinct from start",
    )
    S(
        "ripple.delete",
        "timeline_transport",
        "Clip selected",
        "Tap ripple-delete",
        "Clip removed and gap closed",
        "Ripple delete removes clip and closes hole",
        DESKTOP_WEB,
        "Ripple delete distinct from extract/lift delete",
    )
    S(
        "ripple.trim",
        "timeline_transport",
        "Clip selected; trim amount set",
        "Tap ripple-trim",
        "Clip edge moves; neighbors ripple",
        "Ripple trim mutates clip duration/start with ripple",
        DESKTOP_WEB,
        "Ripple trim distinct from ripple-trim-in/out variants",
    )
    S(
        "ripple.trimIn",
        "timeline_transport",
        "Clip selected",
        "Tap ripple-trim-in",
        "In-point trim applied with ripple",
        "Trim-in shortens from head with ripple",
        DESKTOP_WEB,
        "Trim-in distinct from trim-out lengthen / generic trim",
    )
    S(
        "ripple.trimInLengthen",
        "timeline_transport",
        "Clip selected with head room",
        "Tap ripple-trim-in-lengthen",
        "In-point lengthens with ripple",
        "Trim-in lengthen grows head — opposite of trim-in shorten",
        DESKTOP_WEB,
        "Trim-in lengthen opposite outcome from trim-in",
    )
    S(
        "ripple.trimOutLengthen",
        "timeline_transport",
        "Clip selected with tail room",
        "Tap ripple-trim-out-lengthen",
        "Out-point lengthens with ripple",
        "Trim-out lengthen grows tail",
        DESKTOP_WEB,
        "Trim-out lengthen distinct from trim-in lengthen",
    )
    S(
        "timeline.slip",
        "timeline_transport",
        "Clip selected with source handles",
        "Tap slip",
        "Source window slips; timeline span unchanged",
        "Slip shifts sourceIn without changing timeline start/duration",
        DESKTOP_WEB,
        "Slip distinct from ripple trim/move",
    )

    # seek
    S(
        "timeline.seekTimeline",
        "timeline_transport",
        "Workbench transport visible",
        "Use seek-timeline control to a new time",
        "workbench-timecode / playhead update",
        "playheadUs seeks on timeline",
        DESKTOP_WEB | MOBILE,
        "Seek timeline distinct from scrub ruler tap",
        mobile_overlay="mobileCompact seek control",
    )
    S(
        "timeline.seekSourceFrame",
        "timeline_transport",
        "Clip selected with source frames",
        "Use seek-source-frame",
        "Source frame monitor updates",
        "Source frame index seeks independently of timeline playhead when applicable",
        DESKTOP_WEB,
        "Seek source frame distinct from timeline seek",
    )

    # settings web boundary
    S(
        "settings.webBoundary",
        "settings_capability",
        "Settings open on webDesktop",
        "Interact with settings-web-boundary control",
        "Web boundary notice/controls update",
        "Web boundary acknowledgment/state mutates",
        {"web"},
        "Web-only settings boundary chrome",
        web_overlay="webDesktop-only settings boundary",
    )

    # storage budget
    S(
        "storage.budgetPanel",
        "shell_chrome",
        "Storage budget UI",
        "Open/focus storage-budget-panel",
        "storage-budget-panel visible with limits",
        "Budget panel active",
        DESKTOP_WEB,
        "Budget panel distinct from inventory refresh",
    )
    S(
        "storage.byteLimit",
        "shell_chrome",
        "Storage budget panel open",
        "Adjust storage-byte-limit",
        "Byte limit value updates",
        "Storage byte limit mutates",
        DESKTOP_WEB,
        "Byte limit distinct from opening budget panel",
    )
    S(
        "storage.inventoryView",
        "shell_chrome",
        "Storage UI",
        "Focus storage-inventory list",
        "storage-inventory entries visible",
        "Inventory view populated",
        DESKTOP_WEB,
        "Inventory view distinct from refresh action",
    )

    # timeline video enabled / unlink audio
    S(
        "timeline.videoEnabled",
        "timeline_transport",
        "Video track present",
        "Toggle timeline-video-enabled",
        "Video enable state reflected on track",
        "Video track enabled flag flips",
        DESKTOP_WEB,
        "Video enabled toggle distinct from mute",
    )
    S(
        "audio.unlinkPersistent",
        "media_bin",
        "Clip with persistent linked audio",
        "Tap unlink-persistent-audio",
        "Persistent audio unlink status",
        "Persistent audio link removed — distinct from pro-detach",
        DESKTOP_WEB,
        "Unlink persistent audio distinct from detach",
    )

    # workbench chrome
    S(
        "workbench.export",
        "export_render",
        "Workbench chrome",
        "Tap workbench-export",
        "Export UI opens/status updates",
        "Export flow entered from workbench chrome",
        DESKTOP_WEB | MOBILE,
        "workbench-export distinct from export-video / pro-render-queue",
        mobile_overlay="mobileCompact export entry",
    )
    S(
        "workbench.keyframesExpand",
        "keyframe_curves",
        "Workbench inspector",
        "Tap workbench-keyframes-expand",
        "Keyframe section expands",
        "Keyframe editor visibility true",
        DESKTOP_WEB,
        "Expand keyframes distinct from set keyframe",
    )
    S(
        "workbench.monitorZoom",
        "shell_chrome",
        "Preview monitor visible",
        "Adjust workbench-monitor-zoom",
        "Monitor zoom level changes",
        "Monitor zoom factor mutates — distinct from timeline zoom",
        DESKTOP_WEB,
        "Monitor zoom distinct from timeline zoom / pointer zoom",
    )
    S(
        "workbench.openCaptions",
        "captions",
        "Workbench chrome",
        "Tap workbench-open-captions",
        "Caption tools/panel become primary",
        "Captions surface opened from workbench",
        DESKTOP_WEB | MOBILE,
        "Open captions chrome distinct from caption-add",
        mobile_overlay="mobileCompact may route via inspector tab",
    )
    S(
        "workbench.openFilters",
        "live_preview",
        "Workbench chrome",
        "Tap workbench-open-filters",
        "Filters/LUT tools visible",
        "Filters surface opened",
        DESKTOP_WEB,
        "Open filters distinct from live-filter-compare",
    )
    S(
        "workbench.openLoudness",
        "audio_loudness",
        "Workbench chrome",
        "Tap workbench-open-loudness",
        "Loudness panel/drawer visible",
        "Loudness surface opened — may set drawerTool audioLoudness",
        DESKTOP_WEB,
        "Open loudness chrome distinct from measure",
    )
    for param, label in [
        ("gain", "Clip gain"),
        ("opacity", "Clip opacity"),
        ("position-x", "Position X"),
        ("position-y", "Position Y"),
        ("rotation", "Rotation"),
        ("scale", "Scale"),
    ]:
        S(
            f"workbench.param.{param}",
            "professional_inspector",
            "Clip selected; inspector stepped slider visible",
            f"Adjust workbench-param-{param}",
            f"{label} slider/value updates on inspector",
            f"Selected clip {param} parameter mutates",
            DESKTOP_WEB,
            f"Inspector param {param} is a distinct channel from other params",
        )
    S(
        "workbench.railContent",
        "media_bin",
        "Media rail visible",
        "Interact with workbench-rail-content (scroll/select entry)",
        "Rail content selection/scroll updates",
        "Rail selection or scroll offset mutates",
        DESKTOP_WEB,
        "Rail content interact distinct from rail search",
    )
    S(
        "workbench.safeAction",
        "shell_chrome",
        "Safe action overlay control visible",
        "Toggle workbench-safe-action",
        "Safe-action overlay visibility changes",
        "Safe-action overlay flag flips",
        DESKTOP_WEB,
        "Safe action overlay distinct from monitor zoom",
    )
    S(
        "workbench.snapToggle",
        "snap_move",
        "Workbench snap control visible",
        "Toggle workbench-snap",
        "Snap enable state on workbench updates",
        "session.snapping or equivalent flips — may alias snap.settings but workbench chrome toggle is the entry",
        DESKTOP_WEB,
        "Workbench snap toggle entry; if identical to snap.settings.toggle keep one — this is the workbench chrome key",
    )
    S(
        "workbench.statusColorspace",
        "shell_chrome",
        "Workbench status chrome",
        "Interact with workbench-status-colorspace if selectable, else open colorspace status",
        "Colorspace status display updates/selected",
        "Colorspace status binding mutates or details expand",
        DESKTOP_WEB,
        "Colorspace status chrome distinct from HDR panel",
    )
    S(
        "workbench.timelineZoom",
        "timeline_transport",
        "Timeline visible",
        "Adjust workbench-timeline-zoom",
        "Timeline horizontal zoom changes",
        "Timeline zoom factor mutates — distinct from monitor/pointer zoom",
        DESKTOP_WEB,
        "Timeline zoom distinct from monitor zoom",
    )
    S(
        "workbench.titleField",
        "shell_chrome",
        "Workbench title edit active",
        "Type into workbench-title-field and commit",
        "Title field shows new text; chrome title updates",
        "Open draft/project title mutates",
        DESKTOP_WEB | MOBILE,
        "Title field edit distinct from hub rename",
        mobile_overlay="mobileCompact title edit",
    )

    # --- 3) p20–p29 phase families: plan (+ distinct secondary), NO preset matrices ---
    phase_tools = {
        20: [
            ("cleanup", "p20-cleanup-plan", "p20-cleanup-title", None),
            ("cut", "p20-cut-plan", "p20-cut-title", None),
            ("health", "p20-health-plan", "p20-health-title", "p20-health-score"),
            ("matrix", "p20-matrix-plan", "p20-matrix-title", None),
        ],
        21: [
            ("broll", "p21-broll-plan", "p21-broll-title", None),
            ("conform", "p21-conform-plan", "p21-conform-title", None),
            ("look", "p21-look-plan", "p21-look-title", None),
            ("review", "p21-review-plan", "p21-review-title", None),
        ],
        22: [
            ("caption", "p22-caption-plan", "p22-caption-title", None),
            ("chroma", "p22-chroma-plan", "p22-chroma-title", None),
            ("filler", "p22-filler-plan", "p22-filler-title", None),
            ("room", "p22-room-plan", "p22-room-title", None),
        ],
        23: [
            ("bumper", "p23-bumper-plan", "p23-bumper-title", None),
            ("chapter", "p23-chapter-plan", "p23-chapter-title", None),
            ("dub", "p23-dub-plan", "p23-dub-title", None),
            ("switch", "p23-switch-plan", "p23-switch-title", None),
        ],
        24: [
            ("handle", "p24-handle-plan", "p24-handle-title", None),
            ("join", "p24-join-plan", "p24-join-title", None),
            ("legalize", "p24-legalize-plan", "p24-legalize-title", None),
            ("xfade", "p24-xfade-plan", "p24-xfade-title", None),
        ],
        25: [
            ("declick", "p25-declick-plan", "p25-declick-title", None),
            ("deflicker", "p25-deflicker-plan", "p25-deflicker-title", None),
            ("fit", "p25-fit-plan", "p25-fit-title", None),
            ("privacy", "p25-privacy-plan", "p25-privacy-title", None),
        ],
        26: [
            ("adeclip", "p26-adeclip-plan", "p26-adeclip-title", None),
            ("crop", "p26-crop-plan", "p26-crop-title", None),
            ("deint", "p26-deint-plan", "p26-deint-title", None),
            ("denoise", "p26-denoise-plan", "p26-denoise-title", None),
        ],
        27: [
            ("afade", "p27-afade-plan", "p27-afade-title", None),
            ("fade", "p27-fade-plan", "p27-fade-title", None),
            ("wb", "p27-wb-plan", "p27-wb-title", None),
            ("wm", "p27-wm-plan", "p27-wm-title", None),
        ],
        28: [
            ("avd", "p28-avd-plan", "p28-avd-title", None),
            ("hold", "p28-hold-plan", "p28-hold-title", None),
            ("orient", "p28-orient-plan", "p28-orient-title", None),
            ("sharpen", "p28-sharpen-plan", "p28-sharpen-title", None),
        ],
        29: [
            ("deband", "p29-deband-plan", "p29-deband-title", None),
            ("deskew", "p29-deskew-plan", "p29-deskew-title", None),
            ("flip", "p29-flip-plan", "p29-flip-title", None),
            ("rumble", "p29-rumble-plan", "p29-rumble-title", None),
        ],
    }

    for phase, tools in phase_tools.items():
        area = f"p{phase}_tools"
        for tool, plan_key, title_key, secondary in tools:
            S(
                f"phase.p{phase}.{tool}.plan",
                area,
                f"Workbench phase p{phase} {tool} panel mounted; seed media so plan can succeed",
                f"Tap {plan_key}",
                f"{title_key} visible; plan result rows/status update (success path)",
                f"{tool} plan produced non-empty result/status on success",
                DESKTOP,
                f"p{phase} {tool} plan run is the primary distinct action for this family",
                notes="Presets under this family are parameter variants of selecting a plan flavor — not expanded",
            )
            if secondary:
                S(
                    f"phase.p{phase}.{tool}.readScore",
                    area,
                    f"After a successful {tool} plan",
                    f"Read/interact {secondary}",
                    f"{secondary} shows numeric/score outcome from plan",
                    "Score readout reflects plan metrics",
                    DESKTOP,
                    f"{secondary} exposes plan metrics — distinct from tapping plan",
                )

    # Distinct secondaries (not preset matrices)
    secondaries = [
        (
            "phase.p21.look.strength",
            "p21_tools",
            "Look panel after plan",
            "Tap p21-look-strength-50 (or switch between 50 and 100)",
            "Look strength control shows 50 vs 100",
            "Look strength value mutates between 50 and 100 — behavioral intensity change, one scenario covers both chips",
            "Strength adjust distinct from look.plan; chips 50/100 are variants of this control",
        ),
        (
            "phase.p22.chroma.export",
            "p22_tools",
            "After chroma plan success",
            "Tap p22-chroma-export",
            "Chroma export status/artifact updates",
            "Chroma export produced — distinct from plan",
            "Export distinct from chroma.plan",
        ),
        (
            "phase.p22.filler.missing",
            "p22_tools",
            "Filler panel without required media",
            "Tap p22-filler-plan then observe p22-filler-missing",
            "p22-filler-missing visible with missing guidance",
            "Missing-state UI shown — distinct product path from successful filler.plan",
            "Missing path distinct from success plan",
        ),
        (
            "phase.p23.chapter.missing",
            "p23_tools",
            "Chapter panel without source chapters",
            "Invoke chapter plan under missing conditions; observe p23-chapter-missing",
            "p23-chapter-missing visible",
            "Missing chapters UI — distinct from successful chapter.plan",
            "Missing path distinct from success",
        ),
        (
            "phase.p23.dub.missing",
            "p23_tools",
            "Dub panel without VO source",
            "Invoke dub plan under missing conditions; observe p23-dub-missing",
            "p23-dub-missing visible",
            "Missing dub UI — distinct from successful dub.plan",
            "Missing path distinct from success",
        ),
        (
            "phase.p24.handle.requireWords",
            "p24_tools",
            "Handle panel",
            "Tap p24-handle-plan-require-words",
            "Require-words plan mode reflected",
            "Handle plan mode=require-words — distinct constraint from default handle.plan",
            "Require-words mode distinct from default plan",
        ),
        (
            "phase.p25.privacy.missing",
            "p25_tools",
            "Privacy panel without regions",
            "Invoke privacy plan under missing; observe p25-privacy-missing",
            "p25-privacy-missing visible",
            "Missing privacy regions UI — distinct from successful privacy.plan",
            "Missing path distinct from success",
        ),
        (
            "phase.p25.privacy.planEmpty",
            "p25_tools",
            "Privacy panel empty plan path",
            "Tap p25-privacy-plan-empty",
            "Empty-plan outcome/status shown",
            "Empty privacy plan path — distinct from missing UI and from filled plan",
            "Empty plan distinct from missing/success",
        ),
        (
            "phase.p26.crop.missing",
            "p26_tools",
            "Crop panel without cropable media",
            "Observe/trigger p26-crop-missing",
            "p26-crop-missing visible",
            "Missing crop UI distinct from crop.plan success",
            "Missing path distinct from success",
        ),
        (
            "phase.p26.crop.planEmpty",
            "p26_tools",
            "Crop panel",
            "Tap p26-crop-plan-empty",
            "Empty crop plan outcome shown",
            "Empty crop plan distinct from success/missing",
            "Empty plan distinct",
        ),
        (
            "phase.p27.wm.missing",
            "p27_tools",
            "Watermark panel without asset",
            "Observe/trigger p27-wm-missing",
            "p27-wm-missing visible",
            "Missing watermark UI distinct from wm.plan",
            "Missing path distinct from success",
        ),
        (
            "phase.p27.wm.planEmpty",
            "p27_tools",
            "Watermark panel",
            "Tap p27-wm-plan-empty",
            "Empty wm plan outcome",
            "Empty wm plan distinct from success/missing",
            "Empty plan distinct",
        ),
        (
            "phase.p28.orient.planEmpty",
            "p28_tools",
            "Orient panel",
            "Tap p28-orient-plan-empty",
            "Empty orient plan outcome",
            "Empty orient plan distinct from orient.plan success",
            "Empty plan distinct from success",
        ),
        (
            "phase.p29.flip.missing",
            "p29_tools",
            "Flip panel without media",
            "Observe/trigger p29-flip-missing",
            "p29-flip-missing visible",
            "Missing flip UI distinct from flip.plan",
            "Missing path distinct from success",
        ),
        (
            "phase.p29.flip.planEmpty",
            "p29_tools",
            "Flip panel",
            "Tap p29-flip-plan-empty",
            "Empty flip plan outcome",
            "Empty flip plan distinct from success/missing",
            "Empty plan distinct",
        ),
    ]
    for sid, area, data, logic, ui, resp, distinct in secondaries:
        S(sid, area, data, logic, ui, resp, DESKTOP, distinct)

    # Ensure mobile compact scenarios have reasons (rewrite platforms if needed)
    for sid in [
        "mobile.compactTab.preview",
        "mobile.compactTab.media",
        "mobile.compactTab.inspector",
    ]:
        if sid in by_id and by_id[sid].get("status") == "designed":
            s = by_id[sid]
            shared = s["shared"]
            s["platforms"] = platform_matrix(
                shared,
                MOBILE_LINUX,
                desktop_reason="Also exercised on linux width under mobileCompact breakpoint",
                mobile_reason_if_false="",
                mobile_overlay="mobileCompact primary tab chrome",
                web_reason_if_false="mobileCompact tabs are not the webDesktop IA",
            )
            s["appliesTo"] = [p for p in PLATFORMS if p in MOBILE_LINUX]

    catalog["scenarios"].extend(additions)

    # Refresh ALL designed scenarios' platform blocks that lack appliesReason
    for s in catalog["scenarios"]:
        if s.get("status") != "designed":
            continue
        plats = s.get("platforms") or {}
        shared = s.get("shared") or {}
        applies_to = {
            p
            for p, pv in plats.items()
            if isinstance(pv, dict) and pv.get("applies")
        }
        # If no applies flags, use appliesTo list
        if not applies_to:
            applies_to = set(s.get("appliesTo") or [])
        # Detect if any missing appliesReason
        needs = False
        for p in PLATFORMS:
            pv = plats.get(p) or {}
            if "appliesReason" not in pv:
                needs = True
                break
        if needs and shared.get("uiDisplay") and shared.get("interactionResponse"):
            # Preserve applies_to; for false platforms keep prior false
            s["platforms"] = platform_matrix(shared, applies_to)
            s["appliesTo"] = [p for p in PLATFORMS if p in applies_to]

    # --- 4) Rebuild inventory: no deferred, no uncovered ---
    interactive = mine_interactive()
    designed = [s for s in catalog["scenarios"] if s.get("status") == "designed"]
    mapped: dict[str, list[str]] = defaultdict(list)
    for s in designed:
        blob = json.dumps(s, ensure_ascii=False)
        for k in interactive:
            if k in blob:
                mapped[k].append(s["scenarioId"])

    # Explicit alias / param / display / container exclusions
    ALIAS = {
        "p6-brand-incomplete": "phase.p6.brand.apply",
        "p6-review-body": "phase.p6.review.open",
        "pro-timeline-editor": "timeline.play.toggle",
        "workbench-rail-content": "workbench.railContent",
        # motion dupes already demoted shell.preview.*
        "shell.preview.motion-easing-preset": "motion.easing.selectPreset",
        "shell.preview.motion-speed-toggle": "motion.speed.toggle",
        "resource-file-input": "resource.attach",
        "p20-cut-note": "phase.p20.cut.plan",
        "p21-broll-note": "phase.p21.broll.plan",
        "p21-look-strength-100": "phase.p21.look.strength",
        "p21-look-strength-50": "phase.p21.look.strength",
        "p22-filler-missing": "phase.p22.filler.missing",
        "p23-chapter-missing": "phase.p23.chapter.missing",
        "p23-dub-missing": "phase.p23.dub.missing",
        "p24-handle-plan-require-words": "phase.p24.handle.requireWords",
        "p25-privacy-missing": "phase.p25.privacy.missing",
        "p25-privacy-plan-empty": "phase.p25.privacy.planEmpty",
        "p26-crop-missing": "phase.p26.crop.missing",
        "p26-crop-plan-empty": "phase.p26.crop.planEmpty",
        "p27-wm-missing": "phase.p27.wm.missing",
        "p27-wm-plan-empty": "phase.p27.wm.planEmpty",
        "p28-orient-plan-empty": "phase.p28.orient.planEmpty",
        "p29-flip-missing": "phase.p29.flip.missing",
        "p29-flip-plan-empty": "phase.p29.flip.planEmpty",
        "p20-health-score": "phase.p20.health.readScore",
        "p20-cleanup-title": "phase.p20.cleanup.plan",
        "p20-cut-title": "phase.p20.cut.plan",
        "p20-health-title": "phase.p20.health.plan",
        "p20-matrix-title": "phase.p20.matrix.plan",
    }
    # Auto-alias pXX-*-title and pXX-*-plan keys to designed plan scenarios
    for phase, tools in phase_tools.items():
        for tool, plan_key, title_key, secondary in tools:
            ALIAS[plan_key] = f"phase.p{phase}.{tool}.plan"
            ALIAS[title_key] = f"phase.p{phase}.{tool}.plan"
            if secondary:
                ALIAS[secondary] = f"phase.p{phase}.{tool}.readScore"

    fam_rules = [
        (re.compile(r"^playback-perf-hud-fps-\d+$"), "playbackHud.setTargetFps"),
        (re.compile(r"^playback-perf-hud-rate-"), "playbackHud.setShuttleRate"),
        (re.compile(r"^cast-expression-"), "cast.expression.select"),
        (re.compile(r"^keyframe-curve-channel-"), "keyframe.curve.selectChannel"),
        (re.compile(r"^keyframe-curve-param-"), "keyframe.curve.selectParam"),
        (re.compile(r"^keyframe-interp-"), "keyframe.curve.selectInterp"),
        (re.compile(r"^multi-select-"), "multiMove.preview.right"),
        (re.compile(r"^i055-locale-"), "settings.a11y.selectLocale.en"),
        (re.compile(r"^compliance-region-"), "settings.compliance.selectRegion.us"),
        (re.compile(r"^subscription-(plan|purchase)-sku-"), "settings.subscription.viewPlan.sku-free"),
        (re.compile(r"^loudness-(preset|ceiling)-"), "drawer.audioLoudness.selectCeiling"),
        (re.compile(r"^hdr-(operator|target)-"), "drawer.hdrColor.selectTarget203"),
        (re.compile(r"^pro-tab-"), "pro.tab.select.调色"),
        (re.compile(r"^workbench-drawer-tab-"), "drawer.open.aiExecution"),
        (re.compile(r"^settings-entry-"), "settings.open.modelPacks"),
        (re.compile(r"^ai-action-run-"), "ai.action.run.asrSubtitles.success"),
        (re.compile(r"^p\d+-.*preset"), "preset_param"),
        (re.compile(r"^p1[7-9]-.*hero"), "phase.p17.batch.apply"),
        (re.compile(r"^p18-jump-preset-"), "phase.p18.jump.preview"),
        (re.compile(r"^p19-(budget|hl|proxy-policy)-"), "phase.p19.proxy.plan"),
        (re.compile(r"^model-pack-"), "modelPack.transfer.pauseWhileDownloading.mobilesam-vit-t@1.0.0"),
        (re.compile(r"^workbench-clip-"), "media.insert.incrementsClips"),
        (re.compile(r"^workbench-rail-hit-"), "media.railSearch.hitKnownAsset"),
        (re.compile(r"^creation-hub-draft-"), "hub.openDraft.draft-demo-1"),
        (re.compile(r"^creation-hub-scene-"), "hub.scene.open.marketing"),
        (re.compile(r"^prefab-"), "prefab.chrome.categoryAll"),
        (re.compile(r"^pro-queue-"), "export.queue.run"),
        (re.compile(r"^collab-(accept|rebase|manual)-"), "collab.conflict.acceptLocal"),
        (re.compile(r"^erase-propose-"), "drawer.qaErase.propose.brush"),
        (re.compile(r"^preview-3d-(yaw|pitch|zoom)-"), "drawer.preview3d.yawRight"),
        (re.compile(r"^p\d+-.*-(note|badge)$"), "adjacent_readout"),
        # p20-p29 presets only — plans mapped via ALIAS
        (re.compile(r"^p2\d+-.*preset"), "preset_param"),
        (re.compile(r"^p3[0-6]-.*preset"), "preset_param"),
    ]

    exclusions: dict[str, dict] = {}
    uncovered: list[str] = []
    deferred_left: list[str] = []

    for k in sorted(interactive):
        if k in mapped:
            continue
        if k in ALIAS:
            exclusions[k] = {
                "reason": "alias_of_designed_scenario",
                "representativeScenarioId": ALIAS[k],
            }
            continue
        hit = None
        for cre, rep in fam_rules:
            if cre.search(k):
                hit = rep
                break
        if hit == "preset_param":
            exclusions[k] = {
                "reason": "parameter_variant_of_scenario",
                "detail": "Preset-id chip; family covered by phase.pXX.<tool>.plan",
            }
            continue
        if hit == "adjacent_readout":
            exclusions[k] = {
                "reason": "display_or_status_readout",
                "detail": "Adjacent note/badge asserted via plan scenario UI",
            }
            continue
        if hit:
            exclusions[k] = {
                "reason": "parameter_variant_of_scenario",
                "representativeScenarioId": hit,
            }
            continue
        if any(
            k.endswith(sfx)
            for sfx in (
                "-badge",
                "-note",
                "-title",
                "-label",
                "-readout",
                "-honesty",
                "-status",
                "-banner",
                "-error",
                "-subtitle",
            )
        ):
            exclusions[k] = {"reason": "display_or_status_readout"}
            continue
        # container mounts
        if k in {"pro-timeline-editor", "desktop-workbench-shell", "creation-hub-screen"}:
            exclusions[k] = {
                "reason": "container_mount_key",
                "detail": "Structural mount Key asserted by route/open scenarios",
            }
            continue
        uncovered.append(k)

    # Fail loud if deferred reason still used
    if any(v.get("reason") == "phase_family_deferred" for v in exclusions.values()):
        deferred_left = [
            k for k, v in exclusions.items() if v.get("reason") == "phase_family_deferred"
        ]

    # Freeze executed flags — recount only, no new runs
    for s in catalog["scenarios"]:
        for p, pv in (s.get("platforms") or {}).items():
            if not isinstance(pv, dict):
                continue
            if p != "linux":
                pv["executedFullChain"] = False
            else:
                # keep only if still designed and previously credited — drop demoted
                if s.get("status") != "designed":
                    pv["executedFullChain"] = False
                # do not invent new credit
                elif pv.get("executedFullChain") and s["scenarioId"] in {
                    "shell.preview.motion-easing-preset",
                    "shell.preview.motion-speed-toggle",
                }:
                    pv["executedFullChain"] = False

    status = Counter(s.get("status") for s in catalog["scenarios"])
    designed_counts = {p: 0 for p in PLATFORMS}
    executed_counts = {p: 0 for p in PLATFORMS}
    feature = Counter()
    missing_reason = 0
    for s in catalog["scenarios"]:
        if s.get("status") != "designed":
            continue
        feature[s.get("featureArea") or "unknown"] += 1
        for p in PLATFORMS:
            pv = (s.get("platforms") or {}).get(p) or {}
            if "appliesReason" not in pv:
                missing_reason += 1
            if pv.get("applies"):
                designed_counts[p] += 1
                if pv.get("executedFullChain"):
                    executed_counts[p] += 1

    honesty = catalog.setdefault("honesty", {})
    honesty.update(
        {
            "adr": "0625",
            "recordedAt": NOW,
            "designCompleteForCurrentSurfaces": len(uncovered) == 0
            and len(deferred_left) == 0,
            "executionResumed": False,
            "designedScenarioCount": status["designed"],
            "designedScenarioCountUnique": status["designed"],
            "designedPerPlatform": designed_counts,
            "designedFullChainPerPlatform": designed_counts,
            "gapToDesignPerPlatform": {p: 10000 - designed_counts[p] for p in PLATFORMS},
            "executedFullChainCount": executed_counts["linux"],
            "executedFullChainPerPlatform": executed_counts,
            "densityBarMet": False,
            "featureAreaCoverage": dict(feature),
            "uncoveredInteractiveKeyCount": len(uncovered),
            "deferredPhaseFamilyCount": len(deferred_left),
            "platformAppliesReasonMissingCount": missing_reason,
            "hardCeilingNote": (
                f"ADR0625: designed={status['designed']}; uncovered={len(uncovered)}; "
                f"deferred={len(deferred_left)}; appliesReasonMissing={missing_reason}; "
                "execution not resumed. Not padded to 10000."
            ),
        }
    )
    honesty["adr0625"] = {
        "recordedAt": NOW,
        "baselineTip": "933062b5",
        "mode": "design_only",
        "executionResumed": False,
        "demoteCounts": dict(demote_counts),
        "additionsCount": len(additions),
        "additionIds": [s["scenarioId"] for s in additions],
        "designedAfter": status["designed"],
        "designedPerPlatform": designed_counts,
        "uncoveredInteractiveKeys": uncovered,
        "deferredRemaining": deferred_left,
        "duplicatesRemoved": dict(demote_counts),
        "designCompleteForCurrentSurfaces": honesty["designCompleteForCurrentSurfaces"],
        "didNotRunFlutterTests": True,
    }
    if "adr0624" in honesty:
        honesty["adr0624"]["supersededBy"] = "0625"

    catalog["adr"] = "0625"
    catalog["recordedAt"] = NOW
    catalog.setdefault("policy", {})["executionResumed"] = False
    catalog["policy"]["designCompleteForCurrentSurfaces"] = honesty[
        "designCompleteForCurrentSurfaces"
    ]
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")

    inv = json.loads(INVENTORY.read_text())
    inv["adr"] = "0625"
    inv["priorAdr"] = "0624"
    inv["baselineTip"] = "933062b5"
    inv["recordedAt"] = NOW
    inv["slice0625"] = {
        "mode": "design_only",
        "executionResumed": False,
        "designCompleteForCurrentSurfaces": honesty["designCompleteForCurrentSurfaces"],
        "designedUnique": status["designed"],
        "designedPerPlatform": designed_counts,
        "gapToDesignPerPlatform": {p: 10000 - designed_counts[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed_counts,
        "uncoveredInteractiveKeyCount": len(uncovered),
        "deferredPhaseFamilyCount": len(deferred_left),
        "demoteCounts": dict(demote_counts),
        "additionsCount": len(additions),
        "platformAppliesReasonMissingCount": missing_reason,
    }
    for p in PLATFORMS:
        slot = inv.setdefault("perPlatform", {}).setdefault(p, {})
        slot["catalogDesignedFullChain"] = designed_counts[p]
        slot["catalogExecutedFullChain"] = executed_counts[p]
        slot["catalogGapToDesignFloor"] = 10000 - designed_counts[p]
    INVENTORY.write_text(json.dumps(inv, ensure_ascii=False, indent=2) + "\n")

    EVIDENCE.mkdir(parents=True, exist_ok=True)
    review = {
        "adr": "0625",
        "mode": "design_only",
        "executionResumed": False,
        "designCompleteForCurrentSurfaces": honesty["designCompleteForCurrentSurfaces"],
        "designedUnique": status["designed"],
        "designedPerPlatform": designed_counts,
        "gapToDesignFloorPerPlatform": {p: 10000 - designed_counts[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed_counts,
        "duplicatesRemoved": dict(demote_counts),
        "surfacesAdded": [s["scenarioId"] for s in additions],
        "uncoveredRemaining": uncovered,
        "deferredRemaining": deferred_left,
        "platformAppliesReasonMissingCount": missing_reason,
        "inventory": {
            "interactiveKeys": len(interactive),
            "mapped": len(mapped),
            "excluded": len(exclusions),
            "uncovered": len(uncovered),
        },
        "featureAreaCoverage": dict(feature),
    }
    (EVIDENCE / "design-review.json").write_text(
        json.dumps(review, ensure_ascii=False, indent=2) + "\n"
    )
    (EVIDENCE / "interactive-control-inventory.json").write_text(
        json.dumps(
            {
                "adr": "0625",
                "recordedAt": NOW,
                "stableInteractiveKeyCount": len(interactive),
                "mappedCount": len(mapped),
                "excludedInteractiveCount": len(exclusions),
                "uncoveredCount": len(uncovered),
                "uncoveredInteractiveKeys": uncovered,
                "deferredRemaining": deferred_left,
                "exclusionReasonCounts": dict(
                    Counter(v.get("reason") for v in exclusions.values())
                ),
                "designCompleteForCurrentSurfaces": honesty[
                    "designCompleteForCurrentSurfaces"
                ],
                "duplicatesRemoved": dict(demote_counts),
                "surfacesAdded": [s["scenarioId"] for s in additions],
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n"
    )
    (EVIDENCE / "interactive-control-exclusions.json").write_text(
        json.dumps(exclusions, ensure_ascii=False, indent=2) + "\n"
    )
    lines = [
        "# Evidence — ADR 0625 catalog design continuation (t431u)",
        "",
        f"- Recorded: `{NOW}` (Asia/Shanghai)",
        f"- Design-complete: **{honesty['designCompleteForCurrentSurfaces']}**",
        "- Execution resumed: **NO**",
        "",
        f"- Designed unique: **{status['designed']}**",
        f"- Uncovered: **{len(uncovered)}**",
        f"- Deferred phase families: **{len(deferred_left)}**",
        f"- appliesReason missing slots: **{missing_reason}**",
        "",
        "| Platform | Designed | Gap | Executed |",
        "| --- | ---: | ---: | ---: |",
    ]
    for p in PLATFORMS:
        lines.append(
            f"| {p} | {designed_counts[p]} | {10000 - designed_counts[p]} | {executed_counts[p]} |"
        )
    lines += ["", "## Duplicates removed"]
    for k, v in sorted(demote_counts.items()):
        lines.append(f"- `{k}`: {v}")
    lines += ["", f"## Surfaces added ({len(additions)})"]
    for s in additions:
        lines.append(f"- `{s['scenarioId']}`")
    lines += ["", "## Uncovered remaining"]
    for k in uncovered:
        lines.append(f"- `{k}`")
    if not uncovered:
        lines.append("- (none)")
    lines += ["", "No flutter tests. No test implementations.", ""]
    (EVIDENCE / "README.md").write_text("\n".join(lines))
    print(json.dumps(review, ensure_ascii=False, indent=2)[:5000])
    print("UNCOVERED", len(uncovered), uncovered[:30])
    print("DEFERRED", deferred_left)
    print("MISSING_REASON", missing_reason)


if __name__ == "__main__":
    main()
