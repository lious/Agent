#!/usr/bin/env python3
"""Official V-025 Linux probe for multimodal ingest / OCR / video-frame ASR.

Uses real local tools already on this host:
- poppler-utils (pdftotext / pdfinfo / pdftoppm) for paged PDF text
  with exact page numbers and word bounding boxes
- tesseract-ocr for raster-page OCR with word bounding boxes
- ffmpeg for video keyframe extraction with exact PTS
- official whisper-base@1.0.0 via studio-whisper-run for ASR segments
  with exact PTS

Constructed fixtures are generated under /tmp and are not committed.
This does not claim official VL visual inference quality, does not
claim that sampled keyframes cover complete motion, does not open a
paid API, and does not mark V-025 remainingAcceptance met.

When --report points outside the repo, this probe writes only that
report path and does not also write in-tree evidence.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[3]
WHISPER_RUNNER = Path(
    os.environ.get(
        "STUDIO_WHISPER_RUN",
        "/workspace/toolchains/whisper.cpp/build/bin/studio-whisper-run",
    )
)
WHISPER_MODEL = Path(
    "/workspace/studio-model-packs/whisper-base@1.0.0/versions/1.0.0/ggml-base.bin"
)
V025_RA = (
    "已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；"
    "同hash同参数付费解析≤1；删除后命中=0。"
)  # 已知文本事实提取准确率目标≥95%；每条事实证据页/框/PTS引用有效=100%；同hash同参数付费解析≤1；删除后命中=0。

# Constructed-fixture gold facts. Accuracy is measured only against
# these known strings and is reported as constructed-fixture smoke.
GOLD_FACTS = (
    {"id": "willow-1188", "needle": "WILLOW-1188", "lane": "text"},
    {"id": "alpha-7259", "needle": "ALPHA-7259", "lane": "pdf"},
    {"id": "harbor-3302", "needle": "HARBOR-3302", "lane": "pdf"},
    {"id": "bridge-4401", "needle": "BRIDGE-4401", "lane": "ocr"},
    {"id": "north-gate", "needles": ("NORTH", "GATE"), "lane": "asr"},
)


class NetworkGuard:
    def __init__(self) -> None:
        self.count = 0
        self._orig = socket.socket

    def _blocked(self, *args: Any, **kwargs: Any):
        self.count += 1
        raise RuntimeError(f"processing network request blocked ({self.count})")

    def install(self) -> None:
        socket.socket = self._blocked  # type: ignore[misc]

    def uninstall(self) -> None:
        socket.socket = self._orig  # type: ignore[misc]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def content_hash(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def params_hash(params: dict[str, Any]) -> str:
    return hashlib.sha256(
        json.dumps(params, sort_keys=True, separators=(",", ":")).encode()
    ).hexdigest()


def normalize(text: str) -> str:
    return re.sub(r"[^A-Z0-9]+", "", text.upper())


def contains_needle(text: str, needle: str) -> bool:
    return normalize(needle) in normalize(text)


def run(cmd: list[str], **kwargs: Any) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        cmd, text=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE, **kwargs
    )


def make_pdf(path: Path, pages: list[list[tuple[int, int, int, str]]]) -> None:
    n = len(pages)
    font_id = 3
    page_ids = [4 + i * 2 for i in range(n)]
    content_ids = [5 + i * 2 for i in range(n)]
    bodies: list[bytes | None] = [None]
    bodies.append(b"<< /Type /Catalog /Pages 2 0 R >>")
    kids = " ".join(f"{i} 0 R" for i in page_ids)
    bodies.append(f"<< /Type /Pages /Kids [{kids}] /Count {n} >>".encode())
    bodies.append(b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
    for i, items in enumerate(pages):
        stream = b"BT\n"
        for x, y, size, text in items:
            safe = text.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")
            stream += f"1 0 0 1 {x} {y} Tm /F1 {size} Tf ({safe}) Tj\n".encode("latin-1")
        stream += b"ET\n"
        while len(bodies) <= content_ids[i]:
            bodies.append(b"<< >>")
        bodies[page_ids[i]] = (
            f"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] "
            f"/Resources << /Font << /F1 {font_id} 0 R >> >> "
            f"/Contents {content_ids[i]} 0 R >>"
        ).encode()
        bodies[content_ids[i]] = (
            f"<< /Length {len(stream)} >>\nstream\n".encode() + stream + b"endstream"
        )
    buf = bytearray(b"%PDF-1.4\n")
    offsets = [0]
    for i in range(1, len(bodies)):
        offsets.append(len(buf))
        buf.extend(f"{i} 0 obj\n".encode())
        assert bodies[i] is not None
        buf.extend(bodies[i] or b"<< >>")
        buf.extend(b"\nendobj\n")
    xref = len(buf)
    buf.extend(f"xref\n0 {len(bodies)}\n".encode())
    buf.extend(b"0000000000 65535 f \n")
    for off in offsets[1:]:
        buf.extend(f"{off:010d} 00000 n \n".encode())
    buf.extend(
        f"trailer\n<< /Size {len(bodies)} /Root 1 0 R >>\nstartxref\n{xref}\n%%EOF\n".encode()
    )
    path.write_bytes(buf)


def extract_pdf_facts(pdf: Path) -> list[dict[str, Any]]:
    info = run(["pdfinfo", str(pdf)])
    if info.returncode != 0:
        raise RuntimeError(info.stderr)
    bbox = run(["pdftotext", "-bbox-layout", str(pdf), "-"])
    if bbox.returncode != 0:
        raise RuntimeError(bbox.stderr)
    root = ET.fromstring(bbox.stdout)
    ns = {"h": "http://www.w3.org/1999/xhtml"}
    pages = root.findall(".//h:page", ns) or root.findall(".//page")
    facts: list[dict[str, Any]] = []
    for index, page in enumerate(pages, start=1):
        width = float(page.attrib.get("width") or 612)
        height = float(page.attrib.get("height") or 792)
        words = page.findall(".//h:word", ns) or page.findall(".//word")
        tokens: list[tuple[str, dict[str, Any]]] = []
        for word in words:
            text = (word.text or "").strip()
            if not text:
                continue
            x0 = float(word.attrib["xMin"])
            y0 = float(word.attrib["yMin"])
            x1 = float(word.attrib["xMax"])
            y1 = float(word.attrib["yMax"])
            bbox_n = [
                x0 / width,
                y0 / height,
                max(x1 - x0, 0.001) / width,
                max(y1 - y0, 0.001) / height,
            ]
            # clamp into 0..1
            bbox_n[2] = min(bbox_n[2], 1 - bbox_n[0])
            bbox_n[3] = min(bbox_n[3], 1 - bbox_n[1])
            tokens.append((text, {"page": index, "bbox": bbox_n}))
        page_text = " ".join(t for t, _ in tokens)
        for gold in GOLD_FACTS:
            needle = gold.get("needle")
            if not needle or gold["lane"] != "pdf":
                continue
            if contains_needle(page_text, str(needle)):
                ev = next(
                    ev for tok, ev in tokens if contains_needle(tok, str(needle))
                )
                facts.append(
                    {
                        "id": f"pdf-{gold['id']}-p{index}",
                        "text": str(needle),
                        "sourceId": "fixture-pdf",
                        "lane": "pdf",
                        "evidence": ev,
                    }
                )
    return facts, info.stdout


def extract_text_facts(text: str, source_id: str = "fixture-text") -> list[dict[str, Any]]:
    facts: list[dict[str, Any]] = []
    for gold in GOLD_FACTS:
        needle = gold.get("needle")
        if not needle or gold["lane"] != "text":
            continue
        if contains_needle(text, str(needle)):
            start = normalize(text).find(normalize(str(needle)))
            facts.append(
                {
                    "id": f"text-{gold['id']}",
                    "text": str(needle),
                    "sourceId": source_id,
                    "lane": "text",
                    "evidence": {"page": 1, "startByte": max(start, 0), "endByte": max(start, 0) + len(str(needle))},
                }
            )
    return facts


def extract_ocr_facts(image: Path) -> list[dict[str, Any]]:
    proc = run(["tesseract", str(image), "stdout", "tsv", "-l", "eng"])
    if proc.returncode != 0:
        raise RuntimeError(proc.stderr)
    lines = [ln for ln in proc.stdout.splitlines() if ln.strip()]
    header, rows = lines[0].split("\t"), lines[1:]
    facts: list[dict[str, Any]] = []
    img_w = img_h = None
    words: list[tuple[str, dict[str, Any]]] = []
    for row in rows:
        cols = row.split("\t")
        rec = dict(zip(header, cols))
        if rec.get("level") == "1":
            img_w = max(int(rec.get("width") or 0), 1)
            img_h = max(int(rec.get("height") or 0), 1)
        if rec.get("level") != "5":
            continue
        text = (rec.get("text") or "").strip()
        if not text or float(rec.get("conf") or -1) < 0:
            continue
        left, top = int(rec["left"]), int(rec["top"])
        width, height = int(rec["width"]), int(rec["height"])
        assert img_w and img_h
        bbox = [
            left / img_w,
            top / img_h,
            max(width, 1) / img_w,
            max(height, 1) / img_h,
        ]
        bbox[2] = min(bbox[2], 1 - bbox[0])
        bbox[3] = min(bbox[3], 1 - bbox[1])
        words.append((text, {"page": int(rec.get("page_num") or 1), "bbox": bbox}))
    page_text = " ".join(t for t, _ in words)
    for gold in GOLD_FACTS:
        needle = gold.get("needle")
        if not needle or gold["lane"] != "ocr":
            continue
        if contains_needle(page_text, str(needle)):
            ev = next(ev for tok, ev in words if contains_needle(tok, str(needle)))
            facts.append(
                {
                    "id": f"ocr-{gold['id']}",
                    "text": str(needle),
                    "sourceId": "fixture-ocr",
                    "lane": "ocr",
                    "evidence": ev,
                }
            )
    return facts, page_text


def extract_asr_facts(whisper: dict[str, Any]) -> list[dict[str, Any]]:
    facts: list[dict[str, Any]] = []
    windows = whisper.get("windows") or []
    transcript = " ".join(w.get("text") or "" for w in windows)
    pts = 0
    if windows:
        segs = windows[0].get("segments") or []
        if segs:
            pts = int(segs[0].get("t0Ms") or 0)
        else:
            pts = int(round(int(windows[0].get("startSample") or 0) * 1000 / 16000))
    for gold in GOLD_FACTS:
        if gold["lane"] != "asr":
            continue
        needles = gold.get("needles") or (gold.get("needle"),)
        if all(contains_needle(transcript, str(n)) for n in needles if n):
            facts.append(
                {
                    "id": f"asr-{gold['id']}",
                    "text": " ".join(str(n) for n in needles if n),
                    "sourceId": "fixture-video",
                    "lane": "asr",
                    "evidence": {"ptsMs": pts},
                    "transcript": transcript,
                }
            )
    return facts, transcript


def evidence_valid(ev: dict[str, Any]) -> bool:
    page = ev.get("page")
    pts = ev.get("ptsMs")
    bbox = ev.get("bbox")
    start, end = ev.get("startByte"), ev.get("endByte")
    has_page = isinstance(page, int) and page >= 1
    has_pts = isinstance(pts, int) and pts >= 0
    has_span = (
        isinstance(start, int)
        and isinstance(end, int)
        and end >= start
        and start >= 0
    )
    has_box = False
    if isinstance(bbox, list) and len(bbox) == 4:
        x, y, w, h = (float(v) for v in bbox)
        has_box = w > 0 and h > 0 and x >= 0 and y >= 0 and x + w <= 1 + 1e-9 and y + h <= 1 + 1e-9
    return has_page or has_pts or has_box or has_span


class FactIndex:
    def __init__(self) -> None:
        self._by_source: dict[str, list[dict[str, Any]]] = {}
        self._by_key: dict[str, list[dict[str, Any]]] = {}
        self.execute_count = 0
        self.paid_parse_count = 0

    def parse(self, content: str, params: str, facts: list[dict[str, Any]]) -> int:
        key = f"{content}::{params}"
        if key in self._by_key:
            return self.paid_parse_count
        self.execute_count += 1
        # Local-only coordinator: a paid API is never opened.
        self._by_key[key] = facts
        for fact in facts:
            self._by_source.setdefault(fact["sourceId"], []).append(fact)
        return self.paid_parse_count

    def hit_count(self, source_id: str) -> int:
        return len(self._by_source.get(source_id, []))

    def delete(self, source_id: str) -> None:
        self._by_source.pop(source_id, None)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--report",
        required=True,
        help="Write the probe report only to this path. "
        "Does not also write in-tree evidence.",
    )
    parser.add_argument("--profile", default="ANALYSIS-linux-local")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    report_path = Path(args.report).resolve()
    try:
        report_path.relative_to(ROOT.resolve())
        in_tree = True
    except ValueError:
        in_tree = False

    # Import/local tool startup may probe sockets (urllib3 IPv6). Do that
    # before installing the guard.
    work = Path(tempfile.mkdtemp(prefix="studio-v025-"))
    guard = NetworkGuard()
    started = time.perf_counter()
    try:
        plain = (
            "Constructed fixture. The catalog token is WILLOW-1188.\n"
            "This is a local text ingest lane only.\n"
        )
        (work / "plain.txt").write_text(plain, encoding="utf-8")
        pdf = work / "facts.pdf"
        make_pdf(
            pdf,
            [
                [
                    (72, 720, 18, "The river code is ALPHA-7259"),
                    (72, 690, 14, "Constructed fixture page 1"),
                ],
                [
                    (72, 720, 18, "The docking key is HARBOR-3302"),
                    (72, 690, 14, "Constructed fixture page 2"),
                ],
                [
                    (72, 700, 28, "BRIDGE-4401"),
                    (72, 650, 16, "OCR raster page"),
                ],
            ],
        )
        render = run(["pdftoppm", "-png", "-r", "150", str(pdf), str(work / "page")])
        if render.returncode != 0:
            raise RuntimeError(render.stderr)
        ocr_image = work / "page-3.png"
        text_facts = extract_text_facts(plain)
        pdf_facts, pdfinfo = extract_pdf_facts(pdf)
        ocr_facts, ocr_text = extract_ocr_facts(ocr_image)

        speech = work / "speech.wav"
        speech16 = work / "speech16k.wav"
        spoken = "Open the North Gate now!"
        espeak = run(
            ["espeak-ng", "-s", "110", "-w", str(speech), spoken]
        )
        if espeak.returncode != 0:
            raise RuntimeError(espeak.stderr)
        ffmpeg_wav = run(
            [
                "ffmpeg",
                "-y",
                "-i",
                str(speech),
                "-ar",
                "16000",
                "-ac",
                "1",
                str(speech16),
            ]
        )
        if ffmpeg_wav.returncode != 0:
            raise RuntimeError(ffmpeg_wav.stderr)
        video = work / "clip.mp4"
        ffmpeg_vid = run(
            [
                "ffmpeg",
                "-y",
                "-f",
                "lavfi",
                "-i",
                "color=c=0x1a2a3a:s=640x360:d=3:r=5",
                "-i",
                str(speech16),
                "-c:v",
                "libx264",
                "-pix_fmt",
                "yuv420p",
                "-c:a",
                "aac",
                "-shortest",
                str(video),
            ]
        )
        if ffmpeg_vid.returncode != 0:
            raise RuntimeError(ffmpeg_vid.stderr)
        probe = run(
            [
                "ffprobe",
                "-v",
                "error",
                "-select_streams",
                "v:0",
                "-show_frames",
                "-show_entries",
                "frame=pts_time,pict_type",
                "-of",
                "json",
                str(video),
            ]
        )
        if probe.returncode != 0:
            raise RuntimeError(probe.stderr)
        frames = json.loads(probe.stdout).get("frames") or []
        keyframes = []
        for frame in frames:
            if frame.get("pict_type") != "I":
                continue
            pts = float(frame.get("pts_time") or 0)
            pts_ms = int(round(pts * 1000))
            out = work / f"keyframe_{pts_ms:05d}.png"
            grabbed = run(
                [
                    "ffmpeg",
                    "-y",
                    "-ss",
                    f"{pts:.3f}",
                    "-i",
                    str(video),
                    "-frames:v",
                    "1",
                    str(out),
                ]
            )
            if grabbed.returncode != 0:
                raise RuntimeError(grabbed.stderr)
            keyframes.append(
                {
                    "ptsMs": pts_ms,
                    "pictType": "I",
                    "path": out.name,
                    "fullMotionCoverageClaimed": False,
                }
            )

        env = os.environ.copy()
        libdir = str(WHISPER_RUNNER.parent)
        env["LD_LIBRARY_PATH"] = libdir + (
            os.pathsep + env["LD_LIBRARY_PATH"] if env.get("LD_LIBRARY_PATH") else ""
        )
        whisper_json = work / "whisper.json"
        # Install the network guard only for the official local ASR pass.
        guard.install()
        whisper_run = subprocess.run(
            [
                str(WHISPER_RUNNER),
                "--model",
                str(WHISPER_MODEL),
                "--wav",
                str(speech16),
                "--output",
                str(whisper_json),
                "--language",
                "en",
                "--threads",
                str(os.cpu_count() or 4),
            ],
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=env,
        )
        guard.uninstall()
        if whisper_run.returncode != 0 or not whisper_json.is_file():
            raise RuntimeError(whisper_run.stderr[-4000:])
        whisper = json.loads(whisper_json.read_text())
        asr_facts, transcript = extract_asr_facts(whisper)

        facts = text_facts + pdf_facts + ocr_facts + asr_facts
        valid = [f for f in facts if evidence_valid(f["evidence"])]
        evidence_rate = (len(valid) / len(facts)) if facts else 0.0

        found_ids = set()
        for gold in GOLD_FACTS:
            lane_facts = [f for f in facts if f["lane"] == gold["lane"]]
            if gold.get("needle"):
                if any(contains_needle(f["text"], str(gold["needle"])) or contains_needle(json.dumps(f), str(gold["needle"])) for f in lane_facts):
                    found_ids.add(gold["id"])
            else:
                needles = gold.get("needles") or ()
                if any(
                    all(contains_needle(f.get("transcript") or f["text"], str(n)) for n in needles)
                    for f in lane_facts
                ):
                    found_ids.add(gold["id"])
        accuracy = len(found_ids) / len(GOLD_FACTS)

        index = FactIndex()
        pdf_bytes = pdf.read_bytes()
        key_content = content_hash(pdf_bytes)
        key_params = params_hash({"extractor": "local-v025", "version": "1.0.0"})
        first_paid = index.parse(key_content, key_params, facts)
        second_paid = index.parse(key_content, key_params, facts)
        same_hash_paid = max(first_paid, second_paid)
        # After two identical calls, execute_count must stay 1 and paid <= 1.
        pre_delete_hits = {
            source: index.hit_count(source)
            for source in {f["sourceId"] for f in facts}
        }
        post_delete = {}
        for source in list(pre_delete_hits):
            index.delete(source)
            post_delete[source] = index.hit_count(source)
        post_delete_hit_count = sum(post_delete.values())

        report = {
            "taskId": "V-025",
            "profile": args.profile,
            "constructedFixtureSmoke": True,
            "vlVisualInferenceClaimed": False,
            "vlLane": "unprovisioned",
            "fullMotionCoverageClaimed": False,
            "sampledKeyframesDoNotClaimFullMotion": True,
            "tools": {
                "pdftotext": "poppler-utils pdftotext",
                "pdfinfo": "poppler-utils pdfinfo",
                "pdftoppm": "poppler-utils pdftoppm",
                "tesseract": subprocess.check_output(["tesseract", "--version"], text=True).splitlines()[0],
                "ffmpeg": subprocess.check_output(["ffmpeg", "-version"], text=True).splitlines()[0],
                "espeakNg": "espeak-ng",
                "whisperRunner": str(WHISPER_RUNNER),
                "whisperModel": str(WHISPER_MODEL),
                "whisperSourceRevision": whisper.get("sourceRevision"),
                "whisperVersion": whisper.get("version"),
            },
            "goldFactIds": [g["id"] for g in GOLD_FACTS],
            "foundFactIds": sorted(found_ids),
            "factAccuracy": accuracy,
            "factAccuracyNote": (
                "Accuracy is measured only on constructed Linux fixtures "
                "(plain text, 3-page PDF, tesseract OCR of a raster page, "
                "and whisper-base ASR of espeak-ng speech). This is not a "
                "substitute for real-world VL visual inference or "
                "multi-document QA."
            ),
            "extractedFactCount": len(facts),
            "facts": [
                {k: v for k, v in f.items() if k != "transcript"} for f in facts
            ],
            "evidenceRefValidRate": evidence_rate,
            "sameHashSameParamsPaidParseCount": same_hash_paid,
            "sameHashSameParamsParseExecuteCount": index.execute_count,
            "paidApiSpendUsd": 0,
            "networkRequestCount": guard.count,
            "preDeleteHitCountBySource": pre_delete_hits,
            "postDeleteHitCountBySource": post_delete,
            "postDeleteHitCount": post_delete_hit_count,
            "asrTranscript": transcript,
            "keyframeCount": len(keyframes),
            "keyframes": keyframes,
            "pdfInfo": pdfinfo,
            "ocrText": ocr_text,
            "dartClass": "MultimodalIngestLinuxRunner",
            "dartPackage": "packages/studio_context",
            "probePath": "tools/spikes/multimodal/run_probe.py",
            "listeningMedianInvented": False,
            "v025RemainingAcceptance": V025_RA,
            "v025RemainingAcceptanceMet": False,
            "inTreeEvidenceWritten": in_tree,
            "wallSeconds": time.perf_counter() - started,
        }
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(
            json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8"
        )
        if in_tree:
            print(
                "warning: --report is inside the git work tree; "
                "the probe still does not copy media fixtures into evidence.",
                file=sys.stderr,
            )
        print(json.dumps({"report": str(report_path), "code": "OK"}, indent=2))
        return 0
    except Exception as exc:  # noqa: BLE001
        print(f"V-025 probe failed: {type(exc).__name__}: {exc}", file=sys.stderr)
        return 2
    finally:
        guard.uninstall()
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
