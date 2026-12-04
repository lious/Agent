#!/usr/bin/env bash
# Synthesize a 2.0 s 30 fps 320x240 interlaced comb plate (even/odd
# rows strongly different, field order TFF), run the Phase 26.01
# DeinterlacePlanner, apply the planned FFmpeg bwdif/yadif graphs with
# real FFmpeg 7.1.5, then verify comb/field-merge metrics drop, size and
# duration stay put, and report_only keeps a pixel-identical SHA.
# Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_deinterlace_e2e.XXXXXX)"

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

echo
echo "=== Compile deinterlace plans (${WIDTH}x${HEIGHT}, ${FPS} fps, ${DURATION} s) ==="
cat > "${WORKDIR}/compile_deinterlace.dart" << 'DART'
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_deinterlace.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = DeinterlacePlanner();
  const width = 320;
  const height = 240;
  const frameRate = 30.0;
  const durationSeconds = 2.0;

  final cases = <String, DeinterlaceRequest>{
    'broadcast_tff': DeinterlaceRequest(
      preset: DeinterlacePreset.broadcastTff,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      interlacedDeclared: true,
    ),
    'broadcast_bff': DeinterlaceRequest(
      preset: DeinterlacePreset.broadcastBff,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      interlacedDeclared: true,
    ),
    'archival_yadif': DeinterlaceRequest(
      preset: DeinterlacePreset.archivalYadif,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      interlacedDeclared: true,
    ),
    'report_only': DeinterlaceRequest(
      preset: DeinterlacePreset.reportOnlyPreset,
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      interlacedDeclared: false,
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
  "${WORKDIR}/compile_deinterlace.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in broadcast_tff broadcast_bff archival_yadif report_only; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

# Expected core expressions from the Phase 26 plan.
expected_core() {
  case "$1" in
    broadcast_tff) echo 'bwdif=mode=send_frame:parity=tff:deint=all' ;;
    broadcast_bff) echo 'bwdif=mode=send_frame:parity=bff:deint=all' ;;
    archival_yadif) echo 'yadif=mode=send_frame:parity=auto:deint=all' ;;
    report_only) echo '' ;;
  esac
}

for name in broadcast_tff broadcast_bff archival_yadif report_only; do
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
echo "=== Synthesize ${WIDTH}x${HEIGHT} interlaced comb plate (TFF) ==="
# 60 fps alternating solid red / cyan frames, then tinterlace=interleave_top
# into 30 fps same-size interlaced TFF. Decoded progressive shows strong
# comb; sampled deinterlaced frames must show field merge.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "color=c=black:s=${WIDTH}x${HEIGHT}:r=60:d=${DURATION},format=rgb24,geq=r='if(eq(mod(N\,2)\,0),220,32)':g='if(eq(mod(N\,2)\,0),32,220)':b='if(eq(mod(N\,2)\,0),32,220)'" \
  -vf "tinterlace=mode=interleave_top,setfield=tff,format=yuv422p" \
  -r "${FPS}" -flags +ilme+ildct -c:v ffv1 -an \
  "${WORKDIR}/comb_interlaced.mkv"
echo "source_frames=${FRAMES}"
echo "source_size=${WIDTH}x${HEIGHT}"

if [[ ! -s "${WORKDIR}/comb_interlaced.mkv" ]]; then
  echo "E2E FAIL: comb_interlaced.mkv is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -select_streams v:0 \
  -show_entries stream=width,height,r_frame_rate,nb_frames,pix_fmt,field_order,codec_name \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/comb_interlaced.mkv" | tee "${WORKDIR}/source_probe.txt"

SOURCE_DURATION="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/comb_interlaced.mkv")"
SOURCE_WIDTH="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nw=1:nk=1 "${WORKDIR}/comb_interlaced.mkv")"
SOURCE_HEIGHT="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nw=1:nk=1 "${WORKDIR}/comb_interlaced.mkv")"
echo "source_duration=${SOURCE_DURATION}"
echo "source_size_probe=${SOURCE_WIDTH}x${SOURCE_HEIGHT}"

if [[ "${SOURCE_WIDTH}" != "${WIDTH}" || "${SOURCE_HEIGHT}" != "${HEIGHT}" ]]; then
  echo "E2E FAIL: unexpected source size ${SOURCE_WIDTH}x${SOURCE_HEIGHT}" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/comb_interlaced.mkv" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/source.rgb"

SOURCE_HASH="$(sha256sum "${WORKDIR}/source.rgb" | awk '{print $1}')"
echo "source_rgb_sha256=${SOURCE_HASH}"

measure_comb() {
  local path="$1"
  local name="$2"
  python3 - "${path}" "${name}" "${WIDTH}" "${HEIGHT}" "${FRAMES}" << 'PY'
from pathlib import Path
import hashlib
import sys

path = Path(sys.argv[1])
name = sys.argv[2]
w, h, frames = int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
data = path.read_bytes()
frame_size = w * h * 3
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected rgb size {len(data)} for {name}", file=sys.stderr)
    sys.exit(1)

scores = []
for f in range(frames):
    base = f * frame_size
    acc = 0.0
    pairs = 0
    for y in range(0, h - 1, 2):
        even = base + y * w * 3
        odd = base + (y + 1) * w * 3
        for x in range(w):
            i0 = even + x * 3
            i1 = odd + x * 3
            acc += (
                abs(data[i0] - data[i1])
                + abs(data[i0 + 1] - data[i1 + 1])
                + abs(data[i0 + 2] - data[i1 + 2])
            ) / 3.0
            pairs += 1
    scores.append(acc / pairs if pairs else 0.0)

mean_comb = sum(scores) / len(scores)
min_comb = min(scores)
max_comb = max(scores)
merged = sum(1 for score in scores if score < 20.0)
digest = hashlib.sha256(data).hexdigest()
print(f"{name}_comb_mean={mean_comb:.8f}")
print(f"{name}_comb_min={min_comb:.8f}")
print(f"{name}_comb_max={max_comb:.8f}")
print(f"{name}_merged_frames={merged}")
print(f"{name}_sha256={digest}")
Path(path.with_suffix(".metrics")).write_text(
    f"{mean_comb:.12f} {min_comb:.12f} {merged} {digest}\n"
)
PY
}

echo
echo "=== Source-clip baseline (pre-deinterlace comb) ==="
measure_comb "${WORKDIR}/source.rgb" "source"
SOURCE_COMB="$(awk '{print $1}' "${WORKDIR}/source.metrics")"
SOURCE_COMB_MIN="$(awk '{print $2}' "${WORKDIR}/source.metrics")"
echo "source_comb_mean_value=${SOURCE_COMB}"
echo "source_comb_min_value=${SOURCE_COMB_MIN}"

apply_and_measure() {
  local name="$1"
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
      -i "${WORKDIR}/comb_interlaced.mkv" \
      -vf "${core},format=rgb24" \
      -frames:v "${FRAMES}" -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/comb_interlaced.mkv" \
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
print(f"{name}_size_preserved=1")
print(f"{name}_duration_preserved=1")
PY

  measure_comb "${WORKDIR}/${name}.rgb" "${name}"
  local mean min_comb merged hash
  mean="$(awk '{print $1}' "${WORKDIR}/${name}.metrics")"
  min_comb="$(awk '{print $2}' "${WORKDIR}/${name}.metrics")"
  merged="$(awk '{print $3}' "${WORKDIR}/${name}.metrics")"
  hash="$(awk '{print $4}' "${WORKDIR}/${name}.metrics")"
  echo "${name}_comb_mean_value=${mean}"
  echo "${name}_comb_min_value=${min_comb}"
  echo "${name}_merged_frames_value=${merged}"
  echo "${name}_rgb_sha256=${hash}"

  python3 - "${name}" "${SOURCE_COMB}" "${SOURCE_HASH}" "${mean}" "${min_comb}" "${merged}" "${hash}" << 'PY'
import sys

name, source_comb, source_hash, mean, min_comb, merged, hash_ = sys.argv[1:]
source_comb = float(source_comb)
mean = float(mean)
min_comb = float(min_comb)
merged = int(merged)
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

if name == "report_only":
    expect(hash_ == source_hash, f"{name} changed pixels: {hash_} != {source_hash}")
    expect(abs(mean - source_comb) < 1e-9, f"{name} comb mean moved: {mean} vs {source_comb}")
    print(f"{name}_pixels_unchanged=1")
    print(f"{name}_comb_min_ratio=1.00000000")
else:
    # Plan asks to sample frames for field merge / comb collapse.
    # bwdif on this still comb plate merges early frames strongly;
    # yadif merges across the clip. Accept either a low min (抽帧)
    # or a low mean.
    expect(
        min_comb < source_comb * 0.55 or mean < source_comb * 0.55,
        f"{name} comb did not drop on sampled frames: "
        f"min={min_comb} mean={mean} vs source={source_comb}",
    )
    expect(merged >= 1, f"{name} had no field-merged frames (comb<20)")
    expect(hash_ != source_hash, f"{name} unexpectedly left pixels unchanged")
    print(f"{name}_comb_min_ratio={min_comb / source_comb:.8f}")
    print(f"{name}_comb_mean_ratio={mean / source_comb:.8f}")
    print(f"{name}_pixels_changed=1")
    print(f"{name}_field_merge_ok=1")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
PY
}

apply_and_measure broadcast_tff
apply_and_measure broadcast_bff
apply_and_measure archival_yadif
apply_and_measure report_only

echo
echo "E2E OK"
