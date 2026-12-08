#!/usr/bin/env python3
"""ADR 0623 — Design-complete pass for the interactive scenario catalog (t431u).

NO test execution. Catalog + honesty + inventory + design review only.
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
EVIDENCE = ROOT / "docs/implementation/evidence/phase40-interactive-catalog-design-0623"
TZ = ZoneInfo("Asia/Shanghai")
NOW = datetime.now(TZ).isoformat(timespec="seconds")
PLATFORMS = ["ios", "android", "windows", "linux", "macos", "web"]

EDITING_BAY_DRAWER_DUPES = {
    "shell.editingBay.open.aiExecution",
    "shell.editingBay.open.collabConflict",
    "shell.editingBay.open.audioLoudness",
    "shell.editingBay.open.hdrColor",
    "shell.editingBay.open.preview3d",
    "shell.editingBay.open.qaErase",
}
# Settings-entry bay opens duplicate settings.open.* contracts.
EDITING_BAY_SETTINGS_DUPES = {
    "shell.editingBay.open.modelPackManager",  # == settings.open.modelPacks
    "shell.editingBay.open.subscriptionPaywall",  # == settings.open.subscription
    "shell.editingBay.open.cloudQuota",  # == settings.open.cloudQuota
    "shell.editingBay.open.compliancePreflight",  # == settings.open.releaseCompliance
    "shell.editingBay.open.localeAccessibility",  # == settings.open.localeA11y
    "shell.editingBay.open.hwCodec",  # == settings.open.hwCodec
}
SETTINGS_CLOSE_KEEP = "settings.close.after.modelPacks"
SETTINGS_CLOSE_DEMOTE = {
    "settings.close.after.hwCodec",
    "settings.close.after.subscription",
    "settings.close.after.cloudQuota",
    "settings.close.after.localeA11y",
    "settings.close.after.releaseCompliance",
}
DRAWER_SWITCH_KEEP = {
    "drawer.switch.collabConflict_to_aiExecution",
    "drawer.switch.aiExecution_to_audioLoudness",
    "drawer.switch.audioLoudness_to_hdrColor",
    "drawer.switch.hdrColor_to_preview3d",
    "drawer.switch.preview3d_to_qaErase",
    "drawer.switch.qaErase_to_collabConflict",
}
MODEL_PACK_KEEP_ID = "mobilesam-vit-t@1.0.0"
MEDIA_SELECT_KEEP = {
    "media.selectEntry.p40-ui-0618-a",
    "media.selectEntry.p40-ui-0618-audio",
}
PRO_TAB_MISMATCH = {
    "pro.tab.select.字幕",  # product key is pro-tab-动态字幕
    "pro.tab.select.音频",  # product key is pro-tab-混音
    "pro.tab.select.运动",  # product key is pro-tab-动效
}

# Linux executed ids after design demotes (no new execution). From ADR 0622 set minus demotes.
LINUX_EXECUTED_AFTER_DEMOTE = {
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
    "timeline.scrubRuler.mid",
    "media.insert.incrementsClips",
    # shell.editingBay.open.modelPackManager demoted as settings.open duplicate
    "settings.a11y.selectLocale.en",
    "settings.a11y.selectLocale.ar",
    "settings.compliance.selectRegion.us",
    "hub.tool.open.captions",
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
    SETTINGS_CLOSE_KEEP,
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
}


def plat_block(
    applies: dict[str, bool],
    shared: dict,
    *,
    mobile_extra: str = "",
    web_extra: str = "",
    desktop_extra: str = "",
) -> dict:
    out = {}
    for p in PLATFORMS:
        if not applies.get(p, False):
            out[p] = {"applies": False}
            continue
        ui = shared["uiDisplay"]
        resp = shared["interactionResponse"]
        extra_ui = ""
        extra_resp = ""
        if p in ("ios", "android"):
            extra_ui = mobile_extra or (
                " mobileCompact: large touch CTAs / compact chrome; "
                "desktop-only rail or cheatsheet controls may be absent"
            )
            extra_resp = " Compact shell route/session fields match mobile profile"
        elif p == "web":
            extra_ui = web_extra or (
                " webDesktop: creation-hub-web-banner / showWebBrowserDraftBanner when on hub; "
                "IndexedDB draft label; no native FS dialogs"
            )
            extra_resp = " Web profile flags (showWebBrowserDraftBanner/handoff) honored"
        elif p in ("windows", "macos") and desktop_extra:
            extra_ui = " " + desktop_extra
        out[p] = {
            "applies": True,
            "uiDisplay": (ui + extra_ui).strip(),
            "interactionResponse": (resp + extra_resp).strip(),
        }
    return out


def new_scenario(
    scenario_id: str,
    feature_area: str,
    shared: dict,
    applies: dict[str, bool],
    distinctness: str,
    **kwargs,
) -> dict:
    return {
        "scenarioId": scenario_id,
        "featureArea": feature_area,
        "status": "designed",
        "fullChainRequired": True,
        "distinctness": distinctness,
        "notes": kwargs.get("notes", "ADR0623 design-complete addition from real studio_editor_ui Keys"),
        "shared": shared,
        "platforms": plat_block(
            applies,
            shared,
            mobile_extra=kwargs.get("mobile_extra", ""),
            web_extra=kwargs.get("web_extra", ""),
            desktop_extra=kwargs.get("desktop_extra", ""),
        ),
        "appliesTo": [p for p in PLATFORMS if applies.get(p)],
        "classification": "fullChainDesigned",
    }


DESKTOP = {p: True for p in ("windows", "linux", "macos")}
DESKTOP_WEB = {**DESKTOP, "web": True}
ALL = {p: True for p in PLATFORMS}
MOBILE_LINUX = {"ios": True, "android": True, "linux": True}


def build_additions() -> list[dict]:
    """Curated distinct full-chain designs grounded in stable Keys — not preset megas."""
    add: list[dict] = []

    def add_one(sid, area, data, logic, ui, resp, applies, distinct, **kw):
        add.append(
            new_scenario(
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
                **kw,
            )
        )

    # --- Real pro tabs matching product ChoiceChip labels ---
    for tab, domain in [
        ("基础", "empty-string base inspector"),
        ("动效", "motion/FX inspector"),
        ("调色", "color grading inspector"),
        ("混音", "audio mix inspector"),
        ("动态字幕", "live captions inspector"),
        ("品牌", "brand kit inspector"),
    ]:
        # 调色/品牌 already designed under Chinese names; still add corrected ids for mismatches
        sid = f"pro.tab.select.{tab}"
        add_one(
            sid,
            "professional_inspector",
            "Workbench with seeded clips; inspector chips mounted",
            f"Tap pro-tab-{tab}",
            f"ChoiceChip pro-tab-{tab} selected; inspector body for {domain} mounted",
            f"session.professional.inspectorTab equals '' if 基础 else '{tab}'",
            DESKTOP_WEB,
            f"Selecting inspector tab {tab} is a distinct domain chrome contract",
        )

    # --- Loudness drawer interactions beyond open ---
    add_one(
        "drawer.audioLoudness.measure",
        "audio_loudness",
        "Open audioLoudness drawer; expand panel",
        "Tap loudness-measure",
        "loudness-meter-readout updates; optional loudness-last-error if DSP unavailable",
        "EditorLoudnessMeterController.lastReading or lastError mutates after measure",
        DESKTOP_WEB,
        "Measure is distinct from open/preset/normalize",
    )
    add_one(
        "drawer.audioLoudness.normalize",
        "audio_loudness",
        "Open audioLoudness drawer; expand panel",
        "Tap loudness-normalize",
        "loudness-normalize-report or honesty/error readout visible after normalize",
        "Controller normalize path mutates lastReport and/or lastError",
        DESKTOP_WEB,
        "Two-pass normalize is distinct from measure",
    )
    add_one(
        "drawer.audioLoudness.selectCeiling",
        "audio_loudness",
        "Open audioLoudness drawer; expand panel",
        "Tap loudness-ceiling--1.0",
        "loudness-meter-readout ceiling text reflects -1.0 dBTP",
        "controller.ceilingDbTp == -1.0",
        DESKTOP_WEB,
        "Ceiling control is distinct from preset LUFS catalog taps",
    )

    # --- Erase proposes ---
    for kind, key in [
        ("brush", "erase-propose-brush"),
        ("polygon", "erase-propose-polygon"),
        ("smartMask", "erase-propose-smart"),
    ]:
        add_one(
            f"drawer.qaErase.propose.{kind}",
            "qa_erase",
            "Open qaErase drawer; expand qa-erase-workbench-panel",
            f"Tap {key}",
            f"{key} + erase-staged visible after propose",
            "eraseSession.engine.staged.kind matches propose kind",
            DESKTOP_WEB,
            f"Propose {kind} stages a distinct EraseRegionKind",
        )
    add_one(
        "drawer.qaErase.review",
        "qa_erase",
        "Open qaErase; propose brush so staged exists",
        "Tap erase-review",
        "erase-staged subtitle shows side-by-side reviewed",
        "engine.reviewedSideBySide becomes true",
        DESKTOP_WEB,
        "Review before accept is distinct from propose/accept",
    )

    # --- HDR interact beyond tonemap confirm ---
    add_one(
        "drawer.hdrColor.selectTarget203",
        "hdr_color",
        "Open hdrColor drawer; expand panel",
        "Tap hdr-target-203",
        "hdr-host-capability remains; target peak control selected",
        "hdrColor.targetSdrPeakNits == 203",
        DESKTOP_WEB,
        "Target peak 203 is distinct from operator select / confirm switch",
    )
    add_one(
        "drawer.hdrColor.selectOperator.hable",
        "hdr_color",
        "Open hdrColor drawer; expand panel",
        "Tap hdr-operator-hable",
        "Operator chip hdr-operator-hable pressed state / panel reflects Hable",
        "hdrColor.operator == ToneMapOperator.hable",
        DESKTOP_WEB,
        "Hable operator is distinct from Reinhard/BT.2390 and from confirm",
    )

    # --- Preview3D camera / load ---
    add_one(
        "drawer.preview3d.yawRight",
        "preview_3d",
        "Open preview3d; load unit cube first",
        "Tap preview-3d-load-cube then preview-3d-yaw-right",
        "preview-3d-viewport + preview-3d-stats visible; undo enabled",
        "preview3d.canUndo true after yaw; lastLoad non-null",
        DESKTOP_WEB,
        "Yaw camera is distinct from load-cube/extension/external",
    )

    # --- Compliance ---
    add_one(
        "settings.compliance.runPreflight",
        "settings_capability",
        "Open settings releaseCompliance; expand panel",
        "Tap compliance-run-preflight",
        "compliance-preflight-result / compliance-preflight-badge updates",
        "compliance controller preflight result mutates",
        DESKTOP_WEB,
        "Run preflight is distinct from selectRegion",
    )
    add_one(
        "settings.compliance.markStorePass",
        "settings_capability",
        "Open releaseCompliance after a preflight attempt",
        "Tap compliance-mark-store-pass",
        "Store-pass marker / badge UI updates",
        "compliance store-pass state mutates",
        DESKTOP_WEB,
        "Store pass mark is distinct from region select / preflight",
    )
    add_one(
        "settings.compliance.previewRedaction",
        "settings_capability",
        "Open releaseCompliance",
        "Tap compliance-preview-redaction",
        "compliance-redaction-preview visible",
        "Redaction preview payload/state becomes available",
        DESKTOP_WEB,
        "Redaction preview is distinct from region/preflight",
    )

    # --- Media bin ---
    add_one(
        "media.bin.import",
        "media_bin",
        "Open media-bin-tab so media-bin-panel visible",
        "Tap media-bin-import",
        "media-bin-message or import affordance responds",
        "Import path invoked; panel remains media-bin-panel",
        DESKTOP_WEB,
        "Import is distinct from bin tab open / rail search",
    )
    add_one(
        "media.bin.search",
        "media_bin",
        "Open media-bin-tab with seeded media",
        "Type into media-bin-search a needle matching seeded asset",
        "media-bin-search field retains query; filtered entries update",
        "Bin search query filters visible entries (not rail search)",
        DESKTOP_WEB,
        "Bin search is a distinct surface from workbench-rail-search",
    )

    # --- Captions extras ---
    add_one(
        "caption.edit.trim",
        "captions",
        "Seed captions track with ≥1 cue; open caption panel",
        "Tap caption-trim",
        "Caption list/editor reflects trim",
        "Captions controller cue range mutates",
        DESKTOP_WEB,
        "Trim is distinct from add/delete/edit/split",
    )
    add_one(
        "caption.edit.followClip",
        "captions",
        "Seed cue + selected clip",
        "Tap caption-follow-clip",
        "Caption follow state visible in panel",
        "Cue follow-clip binding mutates",
        DESKTOP_WEB,
        "Follow-clip binding is distinct from absolute make / edit text",
    )

    # --- Markers extras ---
    add_one(
        "media.marker.ripple",
        "media_bin",
        "Seed markers; open marker panel",
        "Tap marker-ripple",
        "marker-ripple control responds; marker list remains",
        "Ripple edit mode/state mutates marker timeline coupling",
        DESKTOP_WEB,
        "Ripple is distinct from add/edit/delete/sidecar",
    )

    # --- Hub web handoff ---
    add_one(
        "hub.chrome.handoff",
        "creation_hub",
        "Hub route under webDesktop profile",
        "Tap creation-hub-handoff",
        "creation-hub-web-banner visible; handoff control creation-hub-handoff",
        "Cross-device handoff UI opens / handoff status updates",
        {"web": True},
        "Web-only handoff chrome — not present on desktop FS draft profile",
        web_extra=" requires showCrossDeviceHandoff",
    )

    # --- HW codec ---
    add_one(
        "settings.hwCodec.probeHost",
        "settings_capability",
        "Open settings hwCodec panel",
        "Tap hw-codec-probe-host",
        "hw-codec-diagnostics-panel + probe readout/honesty badge update",
        "hwCodec controller host probe result mutates",
        DESKTOP_WEB,
        "Probe host is distinct from merely opening hwCodec settings",
    )
    add_one(
        "settings.hwCodec.selectPolicy",
        "settings_capability",
        "Open hwCodec panel",
        "Tap hw-codec-selection then hw-codec-apply-policy",
        "Selection + apply-policy controls visible; policy error or applied note",
        "hwCodec policy selection mutates",
        DESKTOP_WEB,
        "Policy apply is distinct from probe",
    )

    # --- Export ---
    add_one(
        "export.queue.run",
        "export_render",
        "Open pro-render-queue so capability visible",
        "Tap pro-queue-run",
        "pro-queue-results or job rows update",
        "Queue run mutates job list / results note",
        DESKTOP,
        "Running queue is distinct from merely opening render queue",
    )

    # --- Phase primary runners (one run + title assert each; not preset megas) ---
    phase_runs = [
        ("p6.silence.detect", "p6_tools", "p6-silence-detect", "p6-silence-count", "Silence detect is distinct from brand/filtergraph runners"),
        ("p6.snapshot.save", "p6_tools", "p6-snapshot-save", "p6-snapshot-diff", "Snapshot save is distinct from rollback"),
        ("p6.whisper.asr", "p6_tools", "p6-whisper-asr", "p6-whisper-asr-note", "Whisper ASR runner is distinct from silence detect"),
        ("p7.vision.track", "p7_runtime", "p7-vision-track", "p7-vision-track-note", "Vision track runner is distinct from model-runtime settings"),
        ("p8.captionAi.run", "p8_ai", "p8-caption-ai-run", "p8-caption-ai-title", "Caption AI run is distinct from matting/voice"),
        ("p8.matting.run", "p8_ai", "p8-matting-run", "p8-matting-title", "Matting run is distinct from caption AI / voice"),
        ("p8.voice.run", "p8_ai", "p8-voice-run", "p8-voice-title", "Voice run is distinct from caption AI / matting"),
        ("p9.sceneCut.run", "p9_pipeline", "p9-scene-cut-run", "p9-scene-cut-title", "Scene cut run is distinct from caption translate"),
        ("p9.captionTranslate.run", "p9_pipeline", "p9-caption-translate-run", "p9-caption-translate-title", "Caption translate run is distinct from scene cut"),
        ("p9.aiPipeline.compile", "p9_pipeline", "p9-ai-pipeline-compile", "p9-ai-pipeline-title", "AI pipeline compile is distinct from scene/translate runners"),
        ("p10.beatSync.run", "p10_delivery", "p10-beat-sync-run", "p10-beat-sync-title", "Beat sync run is distinct from delivery matrix / archive"),
        ("p10.deliveryMatrix.run", "p10_delivery", "p10-delivery-matrix-run", "p10-delivery-matrix-title", "Delivery matrix run is distinct from beat sync"),
        ("p10.projectArchive.run", "p10_delivery", "p10-project-archive-run", "p10-project-archive-title", "Project archive run is distinct from delivery matrix"),
        ("p10.bgScheduler.togglePlaying", "p10_delivery", "p10-bg-scheduler-playing-toggle", "p10-bg-scheduler-status-bar", "BG scheduler playing toggle is distinct from seed/refresh"),
        ("p11.captionQa.inspect", "p11_qa_color", "p11-caption-qa-inspect", "p11-caption-qa-title", "Caption QA inspect is distinct from autofix"),
        ("p11.captionQa.autofix", "p11_qa_color", "p11-caption-qa-autofix", "p11-caption-qa-note", "Caption QA autofix is distinct from inspect"),
        ("p11.colorMatch.run", "p11_qa_color", "p11-color-match-run", "p11-color-match-note", "Color match run is distinct from caption QA"),
        ("p12.busMix.run", "p12_audio_comp", "p12-bus-mix-run", "p12-bus-note", "Bus mix run is distinct from multicam/compound"),
        ("p12.multicam.sync", "p12_audio_comp", "p12-multicam-sync", "p12-multicam-title", "Multicam sync is distinct from bus mix"),
        ("p12.compound.pack", "p12_audio_comp", "p12-compound-pack", "p12-compound-title", "Compound pack is distinct from multicam"),
        ("p13.fx.compile", "p13_fx_mask", "p13-fx-compile", "p13-fx-title", "FX compile is distinct from mask preview"),
        ("p13.mask.preview", "p13_fx_mask", "p13-mask-preview", "p13-mask-title", "Mask preview is distinct from FX compile"),
        ("p13.recovery.plan", "p13_fx_mask", "p13-recovery-plan", "p13-recovery-title", "Recovery plan is distinct from FX/mask"),
        ("p14.grade.preview", "p14_grade_review", "p14-grade-preview", "p14-grade-title", "Grade preview is distinct from review seed"),
        ("p14.review.seed", "p14_grade_review", "p14-review-seed", "p14-review-title", "Review seed is distinct from export markdown/csv"),
        ("p14.review.exportMarkdown", "p14_grade_review", "p14-review-export-markdown", "p14-review-note", "Review markdown export is distinct from seed/add"),
        ("p15.look.preview", "p15_look_sub", "p15-look-preview", "p15-look-title", "Look preview is distinct from sub export"),
        ("p15.sub.exportSrt", "p15_look_sub", "p15-sub-export-srt", "p15-sub-title", "p15 sub SRT export is distinct from look preview"),
        ("p15.duck.compile", "p15_look_sub", "p15-duck-compile", "p15-duck-title", "Duck compile is distinct from look/sub"),
        ("p16.beat.detect", "p16_beat_brand", "p16-beat-detect", "p16-beat-title", "Beat detect is distinct from brand audit"),
        ("p16.brand.audit", "p16_beat_brand", "p16-brand-audit", "p16-brand-palette", "Brand audit is distinct from beat detect"),
    ]
    for sid, area, logic_key, ui_key, distinct in phase_runs:
        add_one(
            sid,
            area,
            "Workbench with professional phase panels mounted (seed session/media as required by panel)",
            f"Tap {logic_key}",
            f"{ui_key} / panel title-note Keys visible after interaction",
            f"Phase controller/note state for {logic_key} mutates (honest unavailable note allowed if DSP/host missing — must still change from pre-tap)",
            DESKTOP,
            distinct,
        )

    # --- Mobile compact ---
    for tab in ("preview", "media", "inspector"):
        # already may exist — skip duplicates in caller
        add_one(
            f"mobile.compactTab.{tab}.focus",
            "platform_compact",
            "mobileCompact shell seeded",
            f"Select compact tab {tab}",
            f"Compact {tab} pane visible; other compact panes not primary",
            f"Compact navigation state equals {tab}",
            MOBILE_LINUX,
            f"Focus assert for compact tab {tab} (stronger than mount-only)",
            mobile_extra=" mobileCompact exclusive chrome",
        )

    return add


def demote(s: dict, classification: str, note: str) -> None:
    s["status"] = "demoted"
    s["classification"] = classification
    s["fullChainRequired"] = False
    s["notes"] = ((s.get("notes") or "") + " | " + note).strip(" |")
    for p, pv in (s.get("platforms") or {}).items():
        if isinstance(pv, dict):
            pv["executedFullChain"] = False
            pv["executedCreditRevoked"] = note[:120]


def main() -> None:
    catalog = json.loads(CATALOG.read_text())
    by_id = {s["scenarioId"]: s for s in catalog["scenarios"]}
    demote_counts: Counter[str] = Counter()

    # 1) Explicit demotes
    for sid in EDITING_BAY_DRAWER_DUPES:
        if sid in by_id and by_id[sid].get("status") == "designed":
            demote(
                by_id[sid],
                "demoted_duplicate_drawer_open_path",
                "ADR0623 design: same workbench-drawer-tab path as drawer.open.*",
            )
            demote_counts["editingBay_drawer_dupe"] += 1
    for sid in EDITING_BAY_SETTINGS_DUPES:
        if sid in by_id and by_id[sid].get("status") == "designed":
            demote(
                by_id[sid],
                "demoted_duplicate_settings_open_path",
                "ADR0623 design: same settings-entry path as settings.open.*",
            )
            demote_counts["editingBay_settings_dupe"] += 1
    for sid in SETTINGS_CLOSE_DEMOTE:
        if sid in by_id and by_id[sid].get("status") == "designed":
            demote(
                by_id[sid],
                "demoted_param_settings_close",
                f"ADR0623 design: parameter variant of {SETTINGS_CLOSE_KEEP} (t421u)",
            )
            demote_counts["settings_close_param"] += 1
    for s in catalog["scenarios"]:
        sid = s["scenarioId"]
        if s.get("status") != "designed":
            continue
        if sid.startswith("drawer.switch.") and sid not in DRAWER_SWITCH_KEEP:
            demote(
                s,
                "demoted_param_drawer_switch_matrix",
                "ADR0623 design: combinatorial from→to matrix; keep representative ring only",
            )
            demote_counts["drawer_switch_matrix"] += 1
        if sid.startswith("modelPack.") and "@" in sid:
            pack = sid.rsplit(".", 1)[-1]
            if pack != MODEL_PACK_KEEP_ID:
                demote(
                    s,
                    "demoted_param_model_pack_id",
                    f"ADR0623 design: pack-id parameter clone; keep {MODEL_PACK_KEEP_ID} as representative",
                )
                demote_counts["model_pack_id"] += 1
        if sid.startswith("media.selectEntry.") and sid not in MEDIA_SELECT_KEEP:
            demote(
                s,
                "demoted_param_media_entry_id",
                "ADR0623 design: media entry id parameter clone; keep one video + one audio representative",
            )
            demote_counts["media_select_entry"] += 1
        if sid in PRO_TAB_MISMATCH:
            demote(
                s,
                "demoted_mismatched_product_tab",
                "ADR0623 design: scenarioId does not match mounted pro-tab-* ChoiceChip labels",
            )
            demote_counts["pro_tab_mismatch"] += 1

    # pro.preset strength variants: keep report_only + first non-report per family
    families: dict[str, list[dict]] = defaultdict(list)
    for s in catalog["scenarios"]:
        if s.get("status") != "designed":
            continue
        m = re.match(r"pro\.preset\.select\.(p\d+-[a-z]+)-preset-(.+)$", s["scenarioId"])
        if m:
            families[m.group(1)].append(s)
    for fam, items in families.items():
        report = [s for s in items if s["scenarioId"].endswith("-preset-report_only")]
        others = [s for s in items if not s["scenarioId"].endswith("-preset-report_only")]
        keep = set()
        if report:
            keep.add(report[0]["scenarioId"])
        if others:
            keep.add(sorted(o["scenarioId"] for o in others)[0])
        for s in items:
            if s["scenarioId"] not in keep:
                demote(
                    s,
                    "demoted_param_pro_preset_strength",
                    f"ADR0623 design: preset strength/param variant within {fam}; keep report_only + one representative",
                )
                demote_counts["pro_preset_strength"] += 1

    # 2) Additions (skip if id already designed)
    additions = []
    existing_ids = {s["scenarioId"] for s in catalog["scenarios"]}
    designed_ids = {
        s["scenarioId"] for s in catalog["scenarios"] if s.get("status") == "designed"
    }
    for s in build_additions():
        sid = s["scenarioId"]
        if sid in designed_ids:
            continue
        if sid in existing_ids and by_id[sid].get("status") == "demoted":
            # revive only if we intentionally reintroduce corrected tabs etc.
            if sid.startswith("pro.tab.select."):
                # replace demoted mismatch with corrected design by new id; skip revive
                pass
            else:
                continue
        if sid in existing_ids:
            # already present (maybe demoted) — if designed skipped; if demoted leave
            continue
        additions.append(s)
        existing_ids.add(sid)
    catalog["scenarios"].extend(additions)

    # 3) Align executed flags — no new execution credit
    for s in catalog["scenarios"]:
        sid = s["scenarioId"]
        platforms = s.setdefault("platforms", {})
        for p in PLATFORMS:
            pv = platforms.get(p)
            if not isinstance(pv, dict):
                continue
            if p == "linux":
                pv["executedFullChain"] = (
                    s.get("status") == "designed" and sid in LINUX_EXECUTED_AFTER_DEMOTE
                )
            elif p == "web":
                pv["executedFullChain"] = False
            else:
                # never claim non-linux execution in this design pass
                if pv.get("executedFullChain"):
                    pv["executedFullChain"] = False
                    pv["executedCreditRevoked"] = "ADR0623 design-only: execution not resumed (t431u)"

    # 4) Recount
    status = Counter(s.get("status") for s in catalog["scenarios"])
    designed = {p: 0 for p in PLATFORMS}
    executed = {p: 0 for p in PLATFORMS}
    feature = Counter()
    for s in catalog["scenarios"]:
        if s.get("status") != "designed":
            continue
        feature[s.get("featureArea") or "unknown"] += 1
        for p in PLATFORMS:
            pv = (s.get("platforms") or {}).get(p) or {}
            if pv.get("applies"):
                designed[p] += 1
                if pv.get("executedFullChain"):
                    executed[p] += 1

    missing_surfaces = [
        "Per-clip mixer channel strips and keymap rebind UI as stable Keys",
        "Store/IAP live purchase sheets beyond simulated subscription SKUs",
        "True device XD-010 multi-device collab ledger flows",
        "I-010 / I-023 / V-* qualification surfaces claimed as product gates",
        "Additional official delivery interchange presets beyond current pro-queue",
        "Native iOS/Android navigation chrome beyond mobileCompact tabs",
        "Windows/macOS exclusive menu-bar / share-sheet actions not yet Keyed",
        "Web OPFS/blob encode download matrix beyond current stubs",
        "Full prefab library per-asset apply flows (339 assets) — intentionally not expanded as param megas",
        "Per-pack model transfer clones (16 packs) — intentionally collapsed to one representative pack",
    ]

    honesty = catalog.setdefault("honesty", {})
    honesty.update(
        {
            "adr": "0623",
            "recordedAt": NOW,
            "designCompleteForCurrentSurfaces": True,
            "executionResumed": False,
            "executionNotResumedReason": "t431u: finish catalog design completely before running cases",
            "designedScenarioCount": status["designed"],
            "designedScenarioCountUnique": status["designed"],
            "designedPerPlatform": designed,
            "designedFullChainPerPlatform": designed,
            "gapToDesignPerPlatform": {p: 10000 - designed[p] for p in PLATFORMS},
            "executedFullChainCount": executed["linux"],
            "executedFullChainPerPlatform": executed,
            "densityBarMet": False,
            "floorPerPlatform": 10000,
            "hardCeilingNote": (
                f"ADR0623 design-complete for current product surfaces: unique designed={status['designed']}. "
                f"Cannot reach 10000/platform without new product surfaces (see missingProductSurfaces). "
                "Execution not resumed (t431u)."
            ),
            "missingProductSurfaces": missing_surfaces,
            "featureAreaCoverage": dict(feature),
        }
    )
    honesty["adr0623"] = {
        "recordedAt": NOW,
        "baselineTip": "88eaa6f3",
        "mode": "design_only",
        "executionResumed": False,
        "demoteCounts": dict(demote_counts),
        "additionsCount": len(additions),
        "additionIds": [s["scenarioId"] for s in additions],
        "designedAfter": status["designed"],
        "designedPerPlatform": designed,
        "gapToDesignPerPlatform": {p: 10000 - designed[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed,
        "executedLinuxNote": (
            "Recount only: demoted prior false-credit editingBay/settings.close/modelPackManager; "
            "no new flutter runs in this ADR"
        ),
        "linuxExecutedAfterDesignDedupe": sorted(LINUX_EXECUTED_AFTER_DEMOTE),
        "densityBarMet": False,
        "formalGatesMarked": False,
        "didNotRunFlutterTests": True,
        "didNotCommitNewTestImplementations": True,
    }
    if "adr0622" in honesty:
        honesty["adr0622"]["supersededBy"] = "0623-design"
        honesty["adr0622"]["executionClaimNote"] = (
            "Prior linux executed=61 included demoted duplicates; design pass recounts without new runs"
        )

    catalog["adr"] = "0623"
    catalog["recordedAt"] = NOW
    catalog["policy"] = catalog.get("policy") or {}
    catalog["policy"]["designCompleteBeforeExecution"] = True
    catalog["policy"]["executionResumed"] = False
    CATALOG.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")

    inv = json.loads(INVENTORY.read_text())
    inv["adr"] = "0623"
    inv["priorAdr"] = "0622"
    inv["baselineTip"] = "88eaa6f3"
    inv["recordedAt"] = NOW
    inv["slice0623"] = {
        "mode": "design_only",
        "executionResumed": False,
        "designedUnique": status["designed"],
        "designedPerPlatform": designed,
        "gapToDesignPerPlatform": {p: 10000 - designed[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed,
        "demoteCounts": dict(demote_counts),
        "additionsCount": len(additions),
        "densityBarMet": False,
        "formalGatesMarked": False,
        "designCompleteForCurrentSurfaces": True,
        "missingProductSurfaces": missing_surfaces,
        "featureAreaCoverage": dict(feature),
        "didNotRunFlutterTests": True,
    }
    pp = inv.setdefault("perPlatform", {})
    for p in PLATFORMS:
        slot = pp.setdefault(p, {})
        if isinstance(slot, dict):
            slot["catalogDesignedFullChain"] = designed[p]
            slot["catalogExecutedFullChain"] = executed[p]
            slot["catalogGapToDesignFloor"] = 10000 - designed[p]
    INVENTORY.write_text(json.dumps(inv, ensure_ascii=False, indent=2) + "\n")

    EVIDENCE.mkdir(parents=True, exist_ok=True)
    review = {
        "adr": "0623",
        "mode": "design_only",
        "executionResumed": False,
        "recordedAt": NOW,
        "timezone": "Asia/Shanghai",
        "baselineTip": "88eaa6f3",
        "designedUnique": status["designed"],
        "designedPerPlatform": designed,
        "gapToDesignFloorPerPlatform": {p: 10000 - designed[p] for p in PLATFORMS},
        "executedFullChainPerPlatform": executed,
        "demoteCounts": dict(demote_counts),
        "additionsCount": len(additions),
        "additionIds": [s["scenarioId"] for s in additions],
        "featureAreaCoverage": dict(feature),
        "missingProductSurfaces": missing_surfaces,
        "statement": (
            "Design of every honest distinct full-chain scenario grounded in current "
            "studio_editor_ui product surfaces is complete for this pass. "
            "Per-platform floor 10000 is NOT met and must not be padded. "
            "Execution has NOT resumed (t431u / t429 catalog-first)."
        ),
    }
    (EVIDENCE / "design-complete-review.json").write_text(
        json.dumps(review, ensure_ascii=False, indent=2) + "\n"
    )
    md = [
        "# Evidence — ADR 0623 interactive catalog DESIGN complete (t431u)",
        "",
        f"- Recorded: `{NOW}` (Asia/Shanghai)",
        f"- Baseline tip: `88eaa6f3`",
        "- **Mode: design only — execution NOT resumed**",
        "",
        "## Designed counts",
        "",
        f"- Unique designed: **{status['designed']}**",
        "",
        "| Platform | Designed | Gap to 10000 | Executed full-chain |",
        "| --- | ---: | ---: | ---: |",
    ]
    for p in PLATFORMS:
        md.append(f"| {p} | {designed[p]} | {10000 - designed[p]} | {executed[p]} |")
    md += [
        "",
        "## Feature-area coverage",
        "",
    ]
    for area, n in sorted(feature.items(), key=lambda kv: (-kv[1], kv[0])):
        md.append(f"- `{area}`: {n}")
    md += [
        "",
        "## Demotes (design honesty)",
        "",
    ]
    for k, v in sorted(demote_counts.items()):
        md.append(f"- `{k}`: {v}")
    md += [
        "",
        f"## Additions: {len(additions)}",
        "",
        "## Missing product surfaces (why 10000 unmet)",
        "",
    ]
    for item in missing_surfaces:
        md.append(f"- {item}")
    md += [
        "",
        "## Explicit statement",
        "",
        review["statement"],
        "",
        "- densityBarMet: **false**",
        "- Formal gates: unmarked",
        "- No flutter test runs in this ADR",
        "- No new test implementation files committed",
        "",
    ]
    (EVIDENCE / "README.md").write_text("\n".join(md))
    print(json.dumps(review, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
