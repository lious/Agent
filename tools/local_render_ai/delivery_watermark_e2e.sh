#!/usr/bin/env bash
# Synthesize an 8.0 s 30 fps 640x360 solid plate, run the Increment
# 27.02 DeliveryWatermarkPlanner, apply planned drawtext / overlay
# graphs with real FFmpeg 7.1.5, and verify:
#   - text burn-in changes the target region while non-watermark MAD≈0
#   - logo overlay changes the known pad region
#   - report_only / empty payload never render a "watermarked" master
# Does NOT invent logo detection boxes or feed host auto-detect results
# into the planner. Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_delivery_watermark_e2e.XXXXXX)"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_BIN="$(command -v ffmpeg)"
if [[ "${FFMPEG_BIN}" != "/usr/bin/ffmpeg" && -x /usr/bin/ffmpeg ]]; then
  FFMPEG_BIN="/usr/bin/ffmpeg"
fi
FFPROBE_BIN="$(command -v ffprobe)"
if [[ "${FFPROBE_BIN}" != "/usr/bin/ffprobe" && -x /usr/bin/ffprobe ]]; then
  FFPROBE_BIN="/usr/bin/ffprobe"
fi

FFMPEG_VERSION="$("${FFMPEG_BIN}" -version 2>&1 | head -n 1)"
DART_VERSION="$(dart --version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
echo "Using ${DART_VERSION}"
echo "ffmpeg_bin=${FFMPEG_BIN}"
echo "ffprobe_bin=${FFPROBE_BIN}"
echo "workdir=${WORKDIR}"

if ! echo "${FFMPEG_VERSION}" | grep -q "7.1.5"; then
  echo "E2E FAIL: expected FFmpeg 7.1.5, got: ${FFMPEG_VERSION}" >&2
  exit 1
fi

FONTFILE="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
if [[ ! -f "${FONTFILE}" ]]; then
  echo "E2E FAIL: expected font file missing: ${FONTFILE}" >&2
  exit 1
fi
echo "fontfile=${FONTFILE}"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

echo
echo "=== Synthesize solid 640x360 source + known logo PNG ==="
# Solid #2080C0 plate with tone for MAD baseline.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0x2080C0:s=640x360:r=30:d=8" \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=8" \
  -map 0:v -map 1:a \
  -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
  -c:a aac -b:a 128k -shortest \
  "${WORKDIR}/src_plate.mp4"

# Known opaque logo: 96x48 bright magenta (#FF00AA) — distinct from plate.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=0xFF00AA:s=96x48:r=1:d=1" \
  -frames:v 1 -pix_fmt rgba \
  "${WORKDIR}/wm_logo.png"

for f in src_plate.mp4 wm_logo.png; do
  if [[ ! -s "${WORKDIR}/${f}" ]]; then
    echo "E2E FAIL: ${f} is missing or empty" >&2
    exit 1
  fi
done

echo
echo "=== Compile delivery watermark plans (caller payload only) ==="
export E2E_FONTFILE="${FONTFILE}"
cat > "${WORKDIR}/compile_delivery_watermark.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_watermark.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryWatermarkPlanner();
  final fontfile = Platform.environment['E2E_FONTFILE'];
  if (fontfile == null || fontfile.isEmpty) {
    stderr.writeln('E2E FAIL: E2E_FONTFILE is required');
    exit(1);
  }

  void writePlan(String name, DeliveryWatermarkPlan plan) {
    File('${outDir.path}/$name.graph.txt').writeAsStringSync(plan.filterGraph);
    File('${outDir.path}/$name.ok.txt')
        .writeAsStringSync(plan.ok ? 'true' : 'false');
    File('${outDir.path}/$name.json')
        .writeAsStringSync(plan.toCanonicalJsonString());
    File('${outDir.path}/$name.applied.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'ok': plan.ok,
        'preset': plan.preset.id,
        'filterNames': plan.filterNames,
        'issueCodes': [for (final issue in plan.issues) issue.code.id],
        'appliedText': plan.appliedText == null
            ? null
            : {
                'text': plan.appliedText!.text,
                'anchor': plan.appliedText!.anchor.id,
                'fontSize': plan.appliedText!.fontSize,
                'alpha': plan.appliedText!.alpha,
                'xExpr': plan.appliedText!.xExpr,
                'yExpr': plan.appliedText!.yExpr,
                'drawtextFilter': plan.appliedText!.drawtextFilter,
              },
        'appliedLogo': plan.appliedLogo == null
            ? null
            : {
                'padName': plan.appliedLogo!.padName,
                'xExpr': plan.appliedLogo!.xExpr,
                'yExpr': plan.appliedLogo!.yExpr,
                'rightInset': plan.appliedLogo!.rightInset,
                'bottomInset': plan.appliedLogo!.bottomInset,
                'x': plan.appliedLogo!.x,
                'y': plan.appliedLogo!.y,
                'overlayFilter': plan.appliedLogo!.overlayFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'text=${plan.appliedText?.text ?? "none"} '
      'logo=${plan.appliedLogo == null ? "none" : plan.appliedLogo!.padName}',
    );
  }

  writePlan(
    'corner_bug_text',
    planner.plan(
      DeliveryWatermarkRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'corner_bug_text',
        text: DeliveryWatermarkTextPayload(
          text: '© Studio',
          fontfile: fontfile,
        ),
      ),
    ),
  );

  writePlan(
    'center_watermark',
    planner.plan(
      DeliveryWatermarkRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'center_watermark',
        text: DeliveryWatermarkTextPayload(
          text: 'WATERMARK',
          fontfile: fontfile,
        ),
      ),
    ),
  );

  writePlan(
    'lower_right_logo',
    planner.plan(
      DeliveryWatermarkRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'lower_right_logo',
        // Explicit known insets matching the 96x48 logo placement.
        logo: DeliveryWatermarkLogoGeometry.inset(
          rightInset: 24,
          bottomInset: 16,
          padName: 'wm_logo',
        ),
      ),
    ),
  );

  writePlan(
    'chain_text_logo',
    planner.plan(
      DeliveryWatermarkRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'corner_bug_text',
        text: DeliveryWatermarkTextPayload(
          text: '© Chain',
          fontfile: fontfile,
          drawBox: false,
        ),
        logo: DeliveryWatermarkLogoGeometry.inset(
          rightInset: 24,
          bottomInset: 16,
        ),
      ),
    ),
  );

  writePlan(
    'report_only',
    planner.plan(
      DeliveryWatermarkRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'report_only',
        text: DeliveryWatermarkTextPayload(text: '© Studio'),
      ),
    ),
  );

  writePlan(
    'overflow_clamped',
    planner.plan(
      DeliveryWatermarkRequest(
        width: 640,
        height: 360,
        fps: 30,
        durationMs: 8000,
        presetId: 'lower_right_logo',
        logo: DeliveryWatermarkLogoGeometry.pixel(
          x: -20,
          y: 300,
          width: 200,
          height: 100,
          padName: 'wm_logo',
        ),
      ),
    ),
  );

  final empty = planner.plan(
    DeliveryWatermarkRequest(
      width: 640,
      height: 360,
      fps: 30,
      durationMs: 8000,
      presetId: 'corner_bug_text',
      text: DeliveryWatermarkTextPayload(text: ''),
    ),
  );
  writePlan('empty_payload', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: empty payload must not produce an OK watermark graph',
    );
    exit(1);
  }
  if (empty.insufficientPayloadIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty payload must return insufficientWatermarkPayload',
    );
    exit(1);
  }

  for (final name in [
    'corner_bug_text',
    'center_watermark',
    'lower_right_logo',
    'chain_text_logo',
    'report_only',
    'overflow_clamped',
    'empty_payload',
  ]) {
    final graph = File('${outDir.path}/$name.graph.txt').readAsStringSync();
    final lower = graph.toLowerCase();
    if (lower.contains('cropdetect') ||
        lower.contains('ass=') ||
        lower.contains('subtitles=')) {
      stderr.writeln(
        'E2E FAIL: plan $name filter graph uses detector/ASS/subtitles',
      );
      exit(1);
    }
  }
}
DART

(cd "${ROOT}" && E2E_FONTFILE="${FONTFILE}" dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_watermark.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in corner_bug_text center_watermark lower_right_logo chain_text_logo overflow_clamped; do
  if [[ ! -s "${WORKDIR}/${name}.graph.txt" ]]; then
    echo "E2E FAIL: missing graph for ${name}" >&2
    exit 1
  fi
  if [[ "$(cat "${WORKDIR}/${name}.ok.txt")" != "true" ]]; then
    echo "E2E FAIL: expected ${name} plan to be OK" >&2
    exit 1
  fi
done

if [[ "$(cat "${WORKDIR}/report_only.ok.txt")" != "true" ]]; then
  echo "E2E FAIL: report_only plan must be OK (payload echo)" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/report_only.graph.txt" ]]; then
  echo "E2E FAIL: report_only must not emit a filter graph" >&2
  exit 1
fi
echo "report_only OK with empty filter graph (payload echoed, not rendered)"

if [[ "$(cat "${WORKDIR}/empty_payload.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: empty_payload plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/empty_payload.graph.txt" ]]; then
  echo "E2E FAIL: empty_payload must not emit a filter graph" >&2
  exit 1
fi
echo "empty_payload rejected with insufficientWatermarkPayload (no pass-through)"

echo
echo "=== Render planned watermark graphs with real FFmpeg ==="
render_text_plan() {
  local name="$1"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/src_plate.mp4" \
    -filter_complex "${graph}" \
    -map "[vout]" -map 0:a \
    -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
    -c:a copy \
    "${WORKDIR}/out_${name}.mp4"
  if [[ ! -s "${WORKDIR}/out_${name}.mp4" ]]; then
    echo "E2E FAIL: out_${name}.mp4 is missing or empty" >&2
    exit 1
  fi
  echo "rendered out_${name}.mp4 (text-only path)"
}

render_logo_plan() {
  local name="$1"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  # Label the second input as [wm_logo] to match the planner pad name.
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/src_plate.mp4" \
    -loop 1 -i "${WORKDIR}/wm_logo.png" \
    -filter_complex "[1:v]format=rgba,setpts=PTS-STARTPTS[wm_logo];${graph}" \
    -map "[vout]" -map 0:a \
    -c:v libx264 -preset ultrafast -qp 0 -pix_fmt yuv420p \
    -c:a copy -shortest \
    "${WORKDIR}/out_${name}.mp4"
  if [[ ! -s "${WORKDIR}/out_${name}.mp4" ]]; then
    echo "E2E FAIL: out_${name}.mp4 is missing or empty" >&2
    exit 1
  fi
  echo "rendered out_${name}.mp4 (logo overlay path)"
}

render_text_plan "corner_bug_text"
render_text_plan "center_watermark"
render_logo_plan "lower_right_logo"
render_logo_plan "chain_text_logo"
render_logo_plan "overflow_clamped"

echo "report_only was not rendered as a watermarked deliverable (empty graph)"
echo "empty_payload was not rendered (rejected plan has no graph)"

extract_frame() {
  local input="$1"
  local ts="$2"
  local output="$3"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${input}" -ss "${ts}" -frames:v 1 -an -c:v png \
    "${output}"
  if [[ ! -s "${output}" ]]; then
    echo "E2E FAIL: missing frame ${output}" >&2
    exit 1
  fi
}

echo
echo "=== Extract frames for MAD / region checks ==="
mkdir -p "${WORKDIR}/frames"
extract_frame "${WORKDIR}/src_plate.mp4" 4.00 "${WORKDIR}/frames/src_t4.png"
extract_frame "${WORKDIR}/out_corner_bug_text.mp4" 4.00 \
  "${WORKDIR}/frames/out_corner_t4.png"
extract_frame "${WORKDIR}/out_center_watermark.mp4" 4.00 \
  "${WORKDIR}/frames/out_center_t4.png"
extract_frame "${WORKDIR}/out_lower_right_logo.mp4" 4.00 \
  "${WORKDIR}/frames/out_logo_t4.png"
extract_frame "${WORKDIR}/wm_logo.png" 0 \
  "${WORKDIR}/frames/logo_ref.png"

echo
echo "=== Measure pixels, duration, frames, and A/V offset ==="
export E2E_WORKDIR="${WORKDIR}"
export E2E_FFPROBE="${FFPROBE_BIN}"
python3 << 'PY'
import json
import os
import subprocess
import sys
from pathlib import Path

try:
    from PIL import Image
except ImportError:
    raise SystemExit("E2E FAIL: Python PIL (Pillow) is required")

work = Path(os.environ["E2E_WORKDIR"])
ffprobe = os.environ["E2E_FFPROBE"]
limit = 0.15


def load(path: Path) -> Image.Image:
    if not path.is_file() or path.stat().st_size <= 0:
        raise SystemExit(f"E2E FAIL: missing image {path}")
    return Image.open(path).convert("RGB")


def mad(a, b) -> float:
    if len(a) != len(b) or not a:
        raise SystemExit("E2E FAIL: region size mismatch")
    total = 0
    for pa, pb in zip(a, b):
        total += abs(pa[0] - pb[0]) + abs(pa[1] - pb[1]) + abs(pa[2] - pb[2])
    return total / (len(a) * 3)


def mean_rgb(pixels):
    if not pixels:
        return (0.0, 0.0, 0.0)
    n = len(pixels)
    r = sum(p[0] for p in pixels) / n
    g = sum(p[1] for p in pixels) / n
    b = sum(p[2] for p in pixels) / n
    return (r, g, b)


def probe(path: Path) -> dict:
    cmd = [
        ffprobe,
        "-v",
        "error",
        "-show_entries",
        "stream=codec_type,width,height,nb_frames,duration,start_time:format=duration",
        "-of",
        "json",
        str(path),
    ]
    raw = subprocess.check_output(cmd, text=True)
    data = json.loads(raw)
    streams = data.get("streams", [])
    v = next(s for s in streams if s.get("codec_type") == "video")
    a = next((s for s in streams if s.get("codec_type") == "audio"), None)
    fmt = data.get("format", {})
    v_dur = float(v.get("duration") or fmt.get("duration") or 0)
    a_dur = float((a or {}).get("duration") or fmt.get("duration") or v_dur)
    v_start = float(v.get("start_time") or 0)
    a_start = float((a or {}).get("start_time") or 0)
    nb = v.get("nb_frames")
    frames = int(nb) if nb not in (None, "N/A") else None
    return {
        "width": int(v["width"]),
        "height": int(v["height"]),
        "v_duration": v_dur,
        "a_duration": a_dur,
        "frames": frames,
        "av_offset": abs(a_start - v_start),
        "duration_slop": abs(v_dur - 8.0),
    }


def check_size(name: str, path: Path, w: int = 640, h: int = 360) -> dict:
    info = probe(path)
    if info["width"] != w or info["height"] != h:
        raise SystemExit(
            f"E2E FAIL: {name} size {info['width']}x{info['height']} "
            f"!= expected {w}x{h}"
        )
    if info["duration_slop"] > limit:
        raise SystemExit(
            f"E2E FAIL: {name} duration {info['v_duration']} off by "
            f"{info['duration_slop']} > {limit}"
        )
    print(
        f"{name}: {info['width']}x{info['height']} "
        f"dur={info['v_duration']:.3f}s frames={info['frames']} "
        f"av_offset={info['av_offset']:.3f}s "
        f"duration_slop={info['duration_slop']:.3f}s"
    )
    return info


corner = check_size("out_corner_bug_text", work / "out_corner_bug_text.mp4")
center = check_size("out_center_watermark", work / "out_center_watermark.mp4")
logo = check_size("out_lower_right_logo", work / "out_lower_right_logo.mp4")
chain = check_size("out_chain_text_logo", work / "out_chain_text_logo.mp4")
overflow = check_size("out_overflow_clamped", work / "out_overflow_clamped.mp4")
print("sizes OK")

src = load(work / "frames/src_t4.png")
out_c = load(work / "frames/out_corner_t4.png")
out_m = load(work / "frames/out_center_t4.png")
out_l = load(work / "frames/out_logo_t4.png")

if src.size != (640, 360) or out_c.size != (640, 360):
    raise SystemExit(f"E2E FAIL: unexpected frame size src={src.size} out={out_c.size}")

# Non-watermark zone: upper-left 160x80 — should stay ≈ source for corner bug.
src_ul = list(src.crop((0, 0, 160, 80)).getdata())
out_ul = list(out_c.crop((0, 0, 160, 80)).getdata())
ul_mad = mad(src_ul, out_ul)
print(f"corner_bug non-watermark UL MAD vs source: {ul_mad:.4f}")
if ul_mad > 1.0:
    raise SystemExit(f"E2E FAIL: corner_bug UL MAD {ul_mad} too high")

# Watermark zone: lower-right 200x80 — must differ from source.
src_lr = list(src.crop((440, 280, 640, 360)).getdata())
out_lr = list(out_c.crop((440, 280, 640, 360)).getdata())
lr_mad = mad(src_lr, out_lr)
print(f"corner_bug watermark LR MAD vs source: {lr_mad:.4f}")
if lr_mad < 1.0:
    raise SystemExit(
        f"E2E FAIL: corner_bug LR MAD {lr_mad} too low — text not burned in"
    )

# Center watermark: center 240x80 must change; corners stay close.
src_ctr = list(src.crop((200, 140, 440, 220)).getdata())
out_ctr = list(out_m.crop((200, 140, 440, 220)).getdata())
ctr_mad = mad(src_ctr, out_ctr)
print(f"center_watermark center MAD vs source: {ctr_mad:.4f}")
if ctr_mad < 1.0:
    raise SystemExit(
        f"E2E FAIL: center MAD {ctr_mad} too low — text not burned in"
    )
src_ul2 = list(src.crop((0, 0, 80, 80)).getdata())
out_ul2 = list(out_m.crop((0, 0, 80, 80)).getdata())
ul2_mad = mad(src_ul2, out_ul2)
print(f"center_watermark UL MAD vs source: {ul2_mad:.4f}")
if ul2_mad > 1.0:
    raise SystemExit(f"E2E FAIL: center UL MAD {ul2_mad} too high")

# Logo overlay: expected origin x=640-96-24=520, y=360-48-16=296
logo_box = list(out_l.crop((520, 296, 616, 344)).getdata())
src_box = list(src.crop((520, 296, 616, 344)).getdata())
logo_mad = mad(src_box, logo_box)
print(f"lower_right_logo overlay MAD vs source: {logo_mad:.4f}")
if logo_mad < 5.0:
    raise SystemExit(
        f"E2E FAIL: logo overlay MAD {logo_mad} too low — overlay missing"
    )
# Mean should skew toward magenta (high R, low G, high-ish B) vs plate teal.
mr, mg, mb = mean_rgb(logo_box)
print(f"lower_right_logo overlay mean RGB: ({mr:.1f},{mg:.1f},{mb:.1f})")
if mr < 150 or mg > 120:
    raise SystemExit(
        f"E2E FAIL: logo region RGB ({mr:.1f},{mg:.1f},{mb:.1f}) "
        "does not look like magenta overlay"
    )

# Non-logo UL for logo path should stay close.
src_ul3 = list(src.crop((0, 0, 160, 80)).getdata())
out_ul3 = list(out_l.crop((0, 0, 160, 80)).getdata())
ul3_mad = mad(src_ul3, out_ul3)
print(f"lower_right_logo non-overlay UL MAD vs source: {ul3_mad:.4f}")
if ul3_mad > 1.0:
    raise SystemExit(f"E2E FAIL: logo UL MAD {ul3_mad} too high")

# report_only / empty_payload: confirm applied JSON shape; no render.
report = json.loads((work / "report_only.applied.json").read_text())
if report["filterGraph"]:
    raise SystemExit("E2E FAIL: report_only filterGraph not empty")
if not report["ok"]:
    raise SystemExit("E2E FAIL: report_only should be ok")
if report["appliedText"] is None:
    raise SystemExit("E2E FAIL: report_only should echo text summary")
print(
    "report_only echoed text="
    + report["appliedText"]["text"]
    + " with empty filter graph"
)

empty = json.loads((work / "empty_payload.applied.json").read_text())
if empty["ok"] or empty["filterGraph"]:
    raise SystemExit(
        "E2E FAIL: empty_payload must be rejected with empty graph"
    )
if "insufficientWatermarkPayload" not in empty["issueCodes"]:
    raise SystemExit(
        f"E2E FAIL: missing insufficientWatermarkPayload in {empty['issueCodes']}"
    )
print("empty_payload issueCodes=" + ",".join(empty["issueCodes"]))

overflow_applied = json.loads((work / "overflow_clamped.applied.json").read_text())
print("overflow_clamped appliedLogo=" + json.dumps(overflow_applied["appliedLogo"]))
if overflow_applied["appliedLogo"]["x"] != 0:
    raise SystemExit("E2E FAIL: overflow x should clamp to 0")

print(
    "SUMMARY corner_ul_mad={:.4f} corner_lr_mad={:.4f} "
    "center_mad={:.4f} logo_mad={:.4f} "
    "corner={}x{}@{}f av={:.3f}s".format(
        ul_mad,
        lr_mad,
        ctr_mad,
        logo_mad,
        corner["width"],
        corner["height"],
        corner["frames"],
        corner["av_offset"],
    )
)
PY

echo
echo "E2E OK"
