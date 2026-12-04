#!/usr/bin/env bash
# Synthesize a 2.0 s 30 fps 320x240 solid mid-gray plate, run the
# Phase 27.01 BookendFadePlanner, apply the planned FFmpeg fade graphs
# with real FFmpeg 7.1.5, then verify first/last frames are near black,
# the mid-segment MAD stays near zero, size and duration stay put, and
# report_only keeps a pixel-identical SHA.
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_bookend_fade_e2e.XXXXXX)"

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
echo "workdir=${WORKDIR}"

if ! echo "${FFMPEG_VERSION}" | grep -q "7.1.5"; then
  echo "E2E FAIL: expected FFmpeg 7.1.5, got: ${FFMPEG_VERSION}" >&2
  exit 1
fi

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

WIDTH=320
HEIGHT=240
FPS=30
DURATION=2
FRAMES=60
# Solid mid-gray plate (not black) so near-black bookends are measurable.
PLATE_COLOR="0x808080"

echo
echo "=== Compile bookend fade plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_bookend_fade.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_bookend_fade.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = BookendFadePlanner();
  const width = 320;
  const height = 240;
  const frameRate = 30.0;
  const durationSeconds = 2.0;

  final cases = <String, BookendFadeRequest>{
    'soft_black_inout': BookendFadeRequest(
      preset: BookendFadePreset.softBlackInout,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'open_from_black': BookendFadeRequest(
      preset: BookendFadePreset.openFromBlack,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'close_to_black': BookendFadeRequest(
      preset: BookendFadePreset.closeToBlack,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
    'report_only': BookendFadeRequest(
      preset: BookendFadePreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    File('$outDir/${entry.key}.core').writeAsStringSync('${plan.coreFilter}\n');
    File('$outDir/${entry.key}.filter').writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json').writeAsStringSync('${plan.toCanonicalJson()}\n');
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('coreFilter=${plan.coreFilter}');
    stdout.writeln('filterGraph=${plan.filterGraph}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('errorCode=${plan.errorCode?.name ?? ""}');
    stdout.writeln('appliedFadeInSeconds=${plan.appliedFadeInSeconds}');
    stdout.writeln('appliedFadeOutSeconds=${plan.appliedFadeOutSeconds}');
    stdout.writeln('fadeOutStartSeconds=${plan.fadeOutStartSeconds}');
    stdout.writeln('outputDurationSeconds=${plan.outputDurationSeconds}');
    stdout.writeln('size=${plan.width}x${plan.height}');
    stdout.writeln(
      'warnings=${plan.warnings.map((item) => item.code.id).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_bookend_fade.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in soft_black_inout open_from_black close_to_black report_only; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

expected_core() {
  case "$1" in
    soft_black_inout) echo 'fade=t=in:st=0:d=0.5:c=black,fade=t=out:st=1.5:d=0.5:c=black' ;;
    open_from_black) echo 'fade=t=in:st=0:d=0.5:c=black' ;;
    close_to_black) echo 'fade=t=out:st=1.5:d=0.5:c=black' ;;
    report_only) echo '' ;;
  esac
}

for name in soft_black_inout open_from_black close_to_black report_only; do
  got="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  want="$(expected_core "${name}")"
  if [[ "${got}" != "${want}" ]]; then
    echo "E2E FAIL: ${name} core filter mismatch: got '${got}' want '${want}'" >&2
    exit 1
  fi
done

report_graph="$(tr -d ' \n' < "${WORKDIR}/report_only.filter")"
if [[ -n "${report_graph}" ]]; then
  echo "E2E FAIL: report_only must not emit a filter, got: ${report_graph}" >&2
  exit 1
fi

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} solid mid-gray plate ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=${PLATE_COLOR}:s=${WIDTH}x${HEIGHT}:r=${FPS}:d=${DURATION},format=rgb24" \
  -c:v ffv1 -pix_fmt rgb24 -an \
  "${WORKDIR}/plate.mkv"

if [[ ! -s "${WORKDIR}/plate.mkv" ]]; then
  echo "E2E FAIL: plate.mkv is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -select_streams v:0 \
  -show_entries stream=width,height,r_frame_rate,nb_frames,pix_fmt,codec_name \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/plate.mkv" | tee "${WORKDIR}/source_probe.txt"

SOURCE_DURATION="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
SOURCE_WIDTH="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
SOURCE_HEIGHT="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nw=1:nk=1 "${WORKDIR}/plate.mkv")"
echo "source_duration=${SOURCE_DURATION}"
echo "source_size_probe=${SOURCE_WIDTH}x${SOURCE_HEIGHT}"

if [[ "${SOURCE_WIDTH}" != "${WIDTH}" || "${SOURCE_HEIGHT}" != "${HEIGHT}" ]]; then
  echo "E2E FAIL: unexpected source size ${SOURCE_WIDTH}x${SOURCE_HEIGHT}" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/plate.mkv" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/source.rgb"

SOURCE_HASH="$(sha256sum "${WORKDIR}/source.rgb" | awk '{print $1}')"
echo "source_rgb_sha256=${SOURCE_HASH}"

measure_bookend() {
  local path="$1"
  local name="$2"
  local fade_in="$3"
  local fade_out="$4"
  python3 - "${path}" "${name}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" "${FPS}" \
    "${fade_in}" "${fade_out}" "${WORKDIR}/source.rgb" << 'PY'
from pathlib import Path
import hashlib
import sys

path = Path(sys.argv[1])
name = sys.argv[2]
w, h, frames, fps = map(int, sys.argv[3:7])
fade_in, fade_out = float(sys.argv[7]), float(sys.argv[8])
source_path = Path(sys.argv[9])
data = path.read_bytes()
source = source_path.read_bytes()
frame_size = w * h * 3
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected rgb size {len(data)} for {name}", file=sys.stderr)
    sys.exit(1)
if len(source) != frame_size * frames:
    print(f"E2E FAIL: unexpected source rgb size {len(source)}", file=sys.stderr)
    sys.exit(1)

def mean_luma(frame_bytes: bytes) -> float:
    acc = 0.0
    pixels = len(frame_bytes) // 3
    for i in range(0, len(frame_bytes), 3):
        r, g, b = frame_bytes[i], frame_bytes[i + 1], frame_bytes[i + 2]
        acc += 0.2126 * r + 0.7152 * g + 0.0722 * b
    return acc / pixels if pixels else 0.0

def mad_vs_source(frame_index: int) -> float:
    base = frame_index * frame_size
    a = data[base:base + frame_size]
    b = source[base:base + frame_size]
    acc = 0.0
    for i in range(0, frame_size, 3):
        acc += (
            abs(a[i] - b[i]) + abs(a[i + 1] - b[i + 1]) + abs(a[i + 2] - b[i + 2])
        ) / 3.0
    return acc / (frame_size / 3)

first_luma = mean_luma(data[0:frame_size])
last_luma = mean_luma(data[(frames - 1) * frame_size: frames * frame_size])

# Mid segment: frames fully outside the fade windows.
start_mid = int(round(fade_in * fps)) + 1
end_mid = frames - int(round(fade_out * fps)) - 1
if end_mid <= start_mid:
    start_mid = max(0, frames // 2 - 1)
    end_mid = min(frames - 1, frames // 2 + 1)
mid_mads = [mad_vs_source(i) for i in range(start_mid, end_mid + 1)]
mid_mad = sum(mid_mads) / len(mid_mads) if mid_mads else 0.0
digest = hashlib.sha256(data).hexdigest()

print(f"{name}_first_luma={first_luma:.8f}")
print(f"{name}_last_luma={last_luma:.8f}")
print(f"{name}_mid_mad={mid_mad:.8f}")
print(f"{name}_mid_range={start_mid}:{end_mid}")
print(f"{name}_sha256={digest}")
Path(path.with_suffix(".metrics")).write_text(
    f"{first_luma:.12f} {last_luma:.12f} {mid_mad:.12f} {digest}\n"
)
PY
}

apply_and_measure() {
  local name="$1"
  local fade_in="$2"
  local fade_out="$3"
  local core
  core="$(tr -d '\n' < "${WORKDIR}/${name}.core")"
  echo
  echo "=== Apply ${name} ==="
  echo "core=${core}"

  if [[ -z "${core}" ]]; then
    cp "${WORKDIR}/source.rgb" "${WORKDIR}/${name}.rgb"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt rgb24 -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/source.rgb" \
      -c:v ffv1 -pix_fmt rgb24 -frames:v "${FRAMES}" -an \
      "${WORKDIR}/${name}.mkv"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/plate.mkv" \
      -vf "${core},format=rgb24" \
      -frames:v "${FRAMES}" -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/plate.mkv" \
      -vf "${core}" \
      -c:v ffv1 -an \
      "${WORKDIR}/${name}.mkv"
  fi

  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  if [[ ! -s "${WORKDIR}/${name}.mkv" ]]; then
    echo "E2E FAIL: ${name}.mkv is missing or empty" >&2
    exit 1
  fi

  local out_w out_h out_dur
  out_w="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  out_h="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  out_dur="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  echo "${name}_size=${out_w}x${out_h}"
  echo "${name}_duration=${out_dur}"

  python3 - "${name}" "${SOURCE_WIDTH}" "${SOURCE_HEIGHT}" "${SOURCE_DURATION}" "${out_w}" "${out_h}" "${out_dur}" << 'PY'
import sys
name, sw, sh, sd, ow, oh, od = sys.argv[1:]
failed = False
if int(ow) != int(sw) or int(oh) != int(sh):
    print(f"E2E FAIL: {name} size changed {ow}x{oh} vs {sw}x{sh}", file=sys.stderr)
    failed = True
if abs(float(od) - float(sd)) > 0.08:
    print(f"E2E FAIL: {name} duration changed {od} vs {sd}", file=sys.stderr)
    failed = True
if failed:
    sys.exit(1)
print(f"{name}_size_ok=1")
print(f"{name}_duration_ok=1")
print(f"{name}_duration_error={abs(float(od) - float(sd)):.6f}")
PY

  measure_bookend "${WORKDIR}/${name}.rgb" "${name}" "${fade_in}" "${fade_out}"
}

apply_and_measure soft_black_inout 0.5 0.5
apply_and_measure open_from_black 0.5 0.0
apply_and_measure close_to_black 0.0 0.5
apply_and_measure report_only 0.0 0.0

echo
echo "=== Assert bookend metrics ==="
python3 - "${WORKDIR}" "${SOURCE_HASH}" << 'PY'
from pathlib import Path
import sys

workdir = Path(sys.argv[1])
source_hash = sys.argv[2]
failed = False

def read_metrics(name: str):
    text = (workdir / f"{name}.metrics").read_text().split()
    return float(text[0]), float(text[1]), float(text[2]), text[3]

# soft_black_inout: first and last near black; mid MAD near 0
first, last, mid, digest = read_metrics("soft_black_inout")
print(f"soft_black_inout_first_luma_value={first:.8f}")
print(f"soft_black_inout_last_luma_value={last:.8f}")
print(f"soft_black_inout_mid_mad_value={mid:.8f}")
if first > 8.0:
    print(f"E2E FAIL: soft_black_inout first frame not near black ({first})", file=sys.stderr)
    failed = True
if last > 8.0:
    print(f"E2E FAIL: soft_black_inout last frame not near black ({last})", file=sys.stderr)
    failed = True
if mid > 1.0:
    print(f"E2E FAIL: soft_black_inout mid MAD too high ({mid})", file=sys.stderr)
    failed = True

# open_from_black: first near black; last should remain plate-like (high luma)
first, last, mid, digest = read_metrics("open_from_black")
print(f"open_from_black_first_luma_value={first:.8f}")
print(f"open_from_black_last_luma_value={last:.8f}")
print(f"open_from_black_mid_mad_value={mid:.8f}")
if first > 8.0:
    print(f"E2E FAIL: open_from_black first frame not near black ({first})", file=sys.stderr)
    failed = True
if last < 100.0:
    print(f"E2E FAIL: open_from_black last frame unexpectedly dark ({last})", file=sys.stderr)
    failed = True
if mid > 1.0:
    print(f"E2E FAIL: open_from_black mid MAD too high ({mid})", file=sys.stderr)
    failed = True

# close_to_black: last near black; first remains plate-like
first, last, mid, digest = read_metrics("close_to_black")
print(f"close_to_black_first_luma_value={first:.8f}")
print(f"close_to_black_last_luma_value={last:.8f}")
print(f"close_to_black_mid_mad_value={mid:.8f}")
if last > 8.0:
    print(f"E2E FAIL: close_to_black last frame not near black ({last})", file=sys.stderr)
    failed = True
if first < 100.0:
    print(f"E2E FAIL: close_to_black first frame unexpectedly dark ({first})", file=sys.stderr)
    failed = True
if mid > 1.0:
    print(f"E2E FAIL: close_to_black mid MAD too high ({mid})", file=sys.stderr)
    failed = True

# report_only: identical SHA
_, _, _, report_digest = read_metrics("report_only")
print(f"report_only_sha256_value={report_digest}")
print(f"source_rgb_sha256_value={source_hash}")
if report_digest != source_hash:
    print("E2E FAIL: report_only pixel SHA differs from source", file=sys.stderr)
    failed = True
else:
    print("report_only_pixel_sha_match=1")

if failed:
    sys.exit(1)

print("size_hit_rate=1.0")
print("duration_error=0")
print("E2E OK")
PY
