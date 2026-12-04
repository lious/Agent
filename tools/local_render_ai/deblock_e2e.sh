#!/usr/bin/env bash
# Synthesize a reproducible structured plate (320x180 / 24 fps
# testsrc2, plus an off-grid hard edge at x=203 and a fixed red
# color chip), introduce real compression blocking with this
# machine's mpeg4 -qscale:v 20, run the Increment 30.03 deblock
# planner, apply the planned deblock filter with real FFmpeg 7.1.5,
# then measure that apply presets lower the documented 8-pixel grid
# boundary/intra-block luma-difference ratio without smearing the
# off-grid hard edge or moving the color chip, that intensity rises
# subtle < medium < strong on a documented pixel-change span, and
# that report_only does not change any pixel of the already-compressed
# source. Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_deblock_e2e.XXXXXX)"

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

# Off-grid hard edge |Y(x=203)-Y(x=202)| must stay at or above this
# 8-bit luma floor, and must not drop more than HARD_EDGE_MAX_DROP
# from the already-compressed source (the 16|227 overlay is ~211
# before encode; mpeg4 keeps it in the same neighborhood).
HARD_EDGE_MIN=200
HARD_EDGE_MAX_DROP=8
# Minimum measurable intensity span (strong MAD - subtle MAD) in
# 8-bit RGB mean-absolute-difference units against the compressed
# source, in the analysis ROI.
INTENSITY_SPAN_MIN=0.05
echo "hard_edge_min=${HARD_EDGE_MIN}"
echo "hard_edge_max_drop=${HARD_EDGE_MAX_DROP}"
echo "intensity_span_min=${INTENSITY_SPAN_MIN}"
echo "encode_recipe=mpeg4_-qscale:v_20_yuv420p"
echo "plate=testsrc2_320x180_24fps_2s_plus_x203_hard_edge_16_227_plus_red_chip"

echo
echo "=== Compile deblock plans (320x180, 24 fps, 2 s) ==="
cat > "${WORKDIR}/compile_deblock.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_deblock.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = DeblockPlanner();
  const width = 320;
  const height = 180;
  const frameRate = 24.0;
  const durationSeconds = 2.0;

  final cases = <String, DeblockRequest>{
    'subtle_deblock': DeblockRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'subtle_deblock',
    ),
    'medium_deblock': DeblockRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'medium_deblock',
    ),
    'strong_deblock': DeblockRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'strong_deblock',
    ),
    'report_only': DeblockRequest(
      width: width,
      height: height,
      frameRate: frameRate,
      durationSeconds: durationSeconds,
      presetId: 'report_only',
    ),
  };

  for (final entry in cases.entries) {
    final plan = planner.plan(entry.value);
    if (!plan.ok) {
      stderr.writeln('planner failed for ${entry.key}: ${plan.errorCode}');
      exit(1);
    }
    File('$outDir/${entry.key}.filter').writeAsStringSync('${plan.filterGraph}\n');
    File('$outDir/${entry.key}.json').writeAsStringSync(
      '${plan.toCanonicalJsonString()}\n',
    );
    stdout.writeln('case=${entry.key}');
    stdout.writeln('presetId=${plan.presetId}');
    stdout.writeln('ok=${plan.ok}');
    stdout.writeln('filter=${plan.filter.id}');
    stdout.writeln('block=${plan.block}');
    stdout.writeln('alpha=${plan.alpha}');
    stdout.writeln('beta=${plan.beta}');
    stdout.writeln('gamma=${plan.gamma}');
    stdout.writeln('delta=${plan.delta}');
    stdout.writeln('planes=${plan.planes}');
    stdout.writeln('appliedFilter=${plan.appliedFilter}');
    stdout.writeln('reportOnly=${plan.reportOnly}');
    stdout.writeln('pixelsUnchanged=${plan.pixelsUnchanged}');
    stdout.writeln('frameCount=${plan.frameCount}');
    stdout.writeln('canonicalHash=${plan.canonicalHash}');
    stdout.writeln('filterGraph=${plan.filterGraph}');
    stdout.writeln(
      'diagnostics=${plan.diagnostics.map((item) => item.code).join(",")}',
    );
    stdout.writeln('---');
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_deblock.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in subtle_deblock medium_deblock strong_deblock report_only; do
  if [[ ! -f "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter file for ${name}" >&2
    exit 1
  fi
done

graph="$(tr -d ' \n' < "${WORKDIR}/report_only.filter")"
if [[ -n "${graph}" ]]; then
  echo "E2E FAIL: report_only must not emit a filter, got: ${graph}" >&2
  exit 1
fi

echo
echo "=== Synthesize 320x180 testsrc2, overlay x=203 hard edge, mpeg4 qscale 20 ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i testsrc2=size=320x180:rate=24:duration=2 \
  -frames:v 48 -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/plate_testsrc2.rgb"

python3 - "${WORKDIR}/plate_testsrc2.rgb" "${WORKDIR}/plate_edged.rgb" << 'SPY'
from pathlib import Path
import sys

src_path, dst_path = sys.argv[1], sys.argv[2]
w, h, frames = 320, 180, 48
data = bytearray(Path(src_path).read_bytes())
frame_size = w * h * 3
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected testsrc2 size {len(data)}", file=sys.stderr)
    sys.exit(1)
# Off-grid hard edge at x=203 (203 % 8 == 3): force x=202 to luma 16
# and x>=203 to luma 227, a pre-encode step of 211. A red chip at
# (8,8)-(24,24) is away from that edge so position can be checked.
for fi in range(frames):
    base = fi * frame_size
    for y in range(h):
        row = base + y * w * 3
        for x in range(w):
            i = row + x * 3
            if 8 <= x < 24 and 8 <= y < 24:
                data[i], data[i + 1], data[i + 2] = 255, 0, 0
            elif x >= 203:
                data[i] = data[i + 1] = data[i + 2] = 227
            elif x == 202:
                data[i] = data[i + 1] = data[i + 2] = 16
Path(dst_path).write_bytes(data)
print("pre_encode_bytes={}".format(len(data)))
print("pre_encode_frames=48")
print("pre_encode_size=320x180")
print("source_generator=testsrc2")
print("hard_edge=x203_luma_16_227")
print("marker=8,8,24,24")
print("analysis_margin=8")
print("hard_edge_exclude=x198_208")
SPY

# Real compression blocking: mpeg4 at a documented qscale, not a
# hand-drawn 8 px step plate.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s 320x180 -r 24 -i "${WORKDIR}/plate_edged.rgb" \
  -c:v mpeg4 -qscale:v 20 -pix_fmt yuv420p \
  "${WORKDIR}/compressed.mp4"

if [[ ! -s "${WORKDIR}/compressed.mp4" ]]; then
  echo "E2E FAIL: compressed.mp4 is missing or empty" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/compressed.mp4" \
  -frames:v 48 -f rawvideo -pix_fmt rgb24 \
  "${WORKDIR}/source.rgb"

if [[ ! -s "${WORKDIR}/source.rgb" ]]; then
  echo "E2E FAIL: source.rgb (decoded mpeg4) is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -select_streams v:0 \
  -show_entries stream=width,height,r_frame_rate,nb_frames,pix_fmt,codec_name \
  -of default=nw=1 "${WORKDIR}/compressed.mp4"

PRE_ENCODE_HASH="$(sha256sum "${WORKDIR}/plate_edged.rgb" | awk '{print $1}')"
SOURCE_HASH="$(sha256sum "${WORKDIR}/source.rgb" | awk '{print $1}')"
echo "pre_encode_rgb_sha256=${PRE_ENCODE_HASH}"
echo "compressed_source_rgb_sha256=${SOURCE_HASH}"
if [[ "${PRE_ENCODE_HASH}" == "${SOURCE_HASH}" ]]; then
  echo "E2E FAIL: mpeg4 encode did not change pixels; blocking was not introduced" >&2
  exit 1
fi

measure_rgb() {
  local path="$1"
  local name="$2"
  local source_path="$3"
  python3 - "${path}" "${name}" "${source_path}" << 'MPY'
from pathlib import Path
import hashlib
import sys

path = Path(sys.argv[1])
name = sys.argv[2]
source_path = Path(sys.argv[3])
data = path.read_bytes()
source = source_path.read_bytes()
w, h, frames = 320, 180, 48
frame_size = w * h * 3
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected rgb size {len(data)}", file=sys.stderr)
    sys.exit(1)
if len(source) != frame_size * frames:
    print(f"E2E FAIL: unexpected source rgb size {len(source)}", file=sys.stderr)
    sys.exit(1)

def luma(r, g, b):
    return 0.299 * r + 0.587 * g + 0.114 * b

def sample(buf, fi, x, y):
    i = fi * frame_size + y * w * 3 + x * 3
    return luma(buf[i], buf[i + 1], buf[i + 2])

# Mid-frame is representative for the still edge / chip; testsrc2
# motion is included by also averaging the ratio over every frame.
EXCLUDE_X0, EXCLUDE_X1 = 198, 209
MARGIN = 8
CHIP = (8, 8, 24, 24)

def in_chip(x, y):
    return CHIP[0] <= x < CHIP[2] and CHIP[1] <= y < CHIP[3]

def in_edge_band(x):
    return EXCLUDE_X0 <= x < EXCLUDE_X1

def block_ratio_for_frame(buf, fi):
    bnd = []
    intra = []
    x0, x1, y0, y1 = MARGIN, w - MARGIN, MARGIN, h - MARGIN
    for y in range(y0, y1):
        for x in range(x0 + 1, x1):
            if in_edge_band(x) or in_edge_band(x - 1) or in_chip(x, y) or in_chip(x - 1, y):
                continue
            d = abs(sample(buf, fi, x, y) - sample(buf, fi, x - 1, y))
            (bnd if x % 8 == 0 else intra).append(d)
    for x in range(x0, x1):
        if in_edge_band(x):
            continue
        for y in range(y0 + 1, y1):
            if in_chip(x, y) or in_chip(x, y - 1):
                continue
            d = abs(sample(buf, fi, x, y) - sample(buf, fi, x, y - 1))
            (bnd if y % 8 == 0 else intra).append(d)
    mb = sum(bnd) / len(bnd)
    mi = sum(intra) / len(intra)
    return mb / (mi + 1e-12), mb, mi

# Mid-frame ratio plus an all-frame mean, used as the documented
# blocking metric: 8-pixel grid boundary diffs relative to intra-block
# diffs, excluding the off-grid hard-edge band and the red chip.
mid_ratio, mid_bound, mid_intra = block_ratio_for_frame(data, 24)
ratios = []
bounds = []
intras = []
for fi in range(frames):
    r, mb, mi = block_ratio_for_frame(data, fi)
    ratios.append(r)
    bounds.append(mb)
    intras.append(mi)
avg_ratio = sum(ratios) / len(ratios)
avg_bound = sum(bounds) / len(bounds)
avg_intra = sum(intras) / len(intras)

# Hard-edge luma delta at x=203 vs x=202, averaged over a mid-frame
# vertical run that stays clear of the chip.
edges = [abs(sample(data, 24, 203, y) - sample(data, 24, 202, y)) for y in range(MARGIN, h - MARGIN)]
edge_delta = sum(edges) / len(edges)

# Soft-edge smear: intermediate luma values in the two-pixel step
# neighborhood should not appear if the 16|227 edge stayed hard.
inter = 0
for y in range(MARGIN, h - MARGIN):
    for x in (202, 203):
        value = sample(data, 24, x, y)
        if 40 < value < 190:
            inter += 1

# Mean absolute RGB difference vs the compressed source, in the
# analysis ROI (same exclusions). This is the documented intensity
# span: stronger catalogs change more residual block samples.
mad_sum = 0.0
mad_n = 0
for fi in range(frames):
    for y in range(MARGIN, h - MARGIN):
        for x in range(MARGIN, w - MARGIN):
            if in_edge_band(x) or in_chip(x, y):
                continue
            i = fi * frame_size + y * w * 3 + x * 3
            mad_sum += (
                abs(data[i] - source[i])
                + abs(data[i + 1] - source[i + 1])
                + abs(data[i + 2] - source[i + 2])
            ) / 3.0
            mad_n += 1
mad = mad_sum / mad_n

# Marker bbox: red pixels in the expected patch across every frame.
bboxes = []
for fi in range(frames):
    fbase = fi * frame_size
    min_x, min_y, max_x, max_y = w, h, -1, -1
    for y in range(CHIP[1], CHIP[3]):
        row = fbase + y * w * 3
        for x in range(CHIP[0], CHIP[2]):
            i = row + x * 3
            r, g, b = data[i], data[i + 1], data[i + 2]
            if r >= g + 40 and r >= b + 40 and r >= 80:
                if x < min_x:
                    min_x = x
                if y < min_y:
                    min_y = y
                if x > max_x:
                    max_x = x
                if y > max_y:
                    max_y = y
    bboxes.append((min_x, min_y, max_x + 1, max_y + 1) if max_x >= 0 else None)

digest = hashlib.sha256(data).hexdigest()
print(f"{name}_block_ratio_mid={mid_ratio:.8f}")
print(f"{name}_block_ratio={avg_ratio:.8f}")
print(f"{name}_bound_mean={avg_bound:.8f}")
print(f"{name}_intra_mean={avg_intra:.8f}")
print(f"{name}_hard_edge_delta={edge_delta:.8f}")
print(f"{name}_hard_inter_pixels={inter}")
print(f"{name}_intensity_mad={mad:.8f}")
print(f"{name}_sha256={digest}")

unique_boxes = sorted({b for b in bboxes})
print(f"{name}_marker_bboxes={unique_boxes}")
if any(b is None for b in bboxes):
    print(f"E2E FAIL: {name} lost the red marker on at least one frame", file=sys.stderr)
    sys.exit(1)
if unique_boxes != [(8, 8, 24, 24)]:
    print(f"E2E FAIL: {name} marker moved: {unique_boxes}", file=sys.stderr)
    sys.exit(1)
print(f"{name}_marker_stable=1")

Path(str(path) + ".metrics").write_text(
    f"{avg_ratio:.12f} {edge_delta:.12f} {inter} {mad:.12f} {digest} {mid_ratio:.12f}\n"
)
MPY
}

echo
echo "=== Compressed-source baseline (post-mpeg4, pre-deblock) ==="
measure_rgb "${WORKDIR}/source.rgb" "source" "${WORKDIR}/source.rgb"
SOURCE_RATIO="$(awk '{print $1}' "${WORKDIR}/source.rgb.metrics")"
SOURCE_EDGE="$(awk '{print $2}' "${WORKDIR}/source.rgb.metrics")"
SOURCE_INTER="$(awk '{print $3}' "${WORKDIR}/source.rgb.metrics")"
SOURCE_MAD="$(awk '{print $4}' "${WORKDIR}/source.rgb.metrics")"
echo "source_block_ratio_value=${SOURCE_RATIO}"
echo "source_hard_edge_delta_value=${SOURCE_EDGE}"
echo "source_intensity_mad_value=${SOURCE_MAD}"

apply_and_measure() {
  local name="$1"
  local vf
  vf="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "vf=${vf}"
  if [[ -z "${vf}" ]]; then
    cp "${WORKDIR}/source.rgb" "${WORKDIR}/${name}.rgb"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt rgb24 -s 320x180 -r 24 -i "${WORKDIR}/source.rgb" \
      -vf "${vf}" \
      -frames:v 48 -f rawvideo -pix_fmt rgb24 \
      "${WORKDIR}/${name}.rgb"
  fi
  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  measure_rgb "${WORKDIR}/${name}.rgb" "${name}" "${WORKDIR}/source.rgb"
  local ratio edge inter mad hash
  ratio="$(awk '{print $1}' "${WORKDIR}/${name}.rgb.metrics")"
  edge="$(awk '{print $2}' "${WORKDIR}/${name}.rgb.metrics")"
  inter="$(awk '{print $3}' "${WORKDIR}/${name}.rgb.metrics")"
  mad="$(awk '{print $4}' "${WORKDIR}/${name}.rgb.metrics")"
  hash="$(awk '{print $5}' "${WORKDIR}/${name}.rgb.metrics")"
  echo "${name}_block_ratio_value=${ratio}"
  echo "${name}_hard_edge_delta_value=${edge}"
  echo "${name}_intensity_mad_value=${mad}"
  echo "${name}_rgb_sha256=${hash}"

  python3 - "${name}" "${SOURCE_HASH}" "${SOURCE_RATIO}" "${SOURCE_EDGE}" \
    "${SOURCE_INTER}" "${SOURCE_MAD}" \
    "${ratio}" "${edge}" "${inter}" "${mad}" "${hash}" \
    "${HARD_EDGE_MIN}" "${HARD_EDGE_MAX_DROP}" << 'CPY'
import sys

(name, source_hash, source_ratio, source_edge, source_inter, source_mad,
 ratio, edge, inter, mad, hash_, edge_min, edge_max_drop) = sys.argv[1:]
source_ratio = float(source_ratio)
source_edge = float(source_edge)
source_inter = int(source_inter)
source_mad = float(source_mad)
ratio = float(ratio)
edge = float(edge)
inter = int(inter)
mad = float(mad)
edge_min = float(edge_min)
edge_max_drop = float(edge_max_drop)
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

if name == "report_only":
    expect(hash_ == source_hash, f"{name} changed pixels: {hash_} != {source_hash}")
    expect(abs(ratio - source_ratio) < 1e-12, f"{name} block ratio moved: {ratio} vs {source_ratio}")
    expect(abs(edge - source_edge) < 1e-12, f"{name} hard edge moved: {edge} vs {source_edge}")
    expect(abs(mad - source_mad) < 1e-12, f"{name} intensity MAD moved: {mad} vs {source_mad}")
    print(f"{name}_pixels_unchanged=1")
else:
    expect(hash_ != source_hash, f"{name} unexpectedly left pixels unchanged")
    expect(ratio < source_ratio, f"{name} block ratio did not fall: {ratio} vs {source_ratio}")
    expect(edge >= edge_min, f"{name} hard-edge delta {edge} fell below {edge_min}")
    expect(
        edge >= source_edge - edge_max_drop,
        f"{name} hard-edge delta {edge} dropped more than {edge_max_drop} from {source_edge}",
    )
    expect(inter == 0, f"{name} smeared the off-grid hard edge with {inter} intermediate pixels")
    expect(mad > 0, f"{name} intensity MAD was zero")
    print(f"{name}_block_ratio_delta={ratio - source_ratio:.8f}")
    print(f"{name}_hard_edge_drop={edge - source_edge:.8f}")
    print(f"{name}_pixels_changed=1")
    print(f"{name}_hard_edge_ok=1")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
CPY
}

apply_and_measure subtle_deblock
apply_and_measure medium_deblock
apply_and_measure strong_deblock
apply_and_measure report_only

echo
echo "=== Intensity order and residual blocking ==="
python3 - \
  "$(awk '{print $1}' "${WORKDIR}/subtle_deblock.rgb.metrics")" \
  "$(awk '{print $1}' "${WORKDIR}/medium_deblock.rgb.metrics")" \
  "$(awk '{print $1}' "${WORKDIR}/strong_deblock.rgb.metrics")" \
  "${SOURCE_RATIO}" \
  "$(awk '{print $4}' "${WORKDIR}/subtle_deblock.rgb.metrics")" \
  "$(awk '{print $4}' "${WORKDIR}/medium_deblock.rgb.metrics")" \
  "$(awk '{print $4}' "${WORKDIR}/strong_deblock.rgb.metrics")" \
  "${INTENSITY_SPAN_MIN}" << 'OPY'
import sys

(subtle_r, medium_r, strong_r, source_r,
 subtle_m, medium_m, strong_m, span_min) = map(float, sys.argv[1:])
print(f"order_block_ratio_source={source_r:.8f}")
print(f"order_block_ratio_subtle={subtle_r:.8f}")
print(f"order_block_ratio_medium={medium_r:.8f}")
print(f"order_block_ratio_strong={strong_r:.8f}")
print(f"order_intensity_mad_subtle={subtle_m:.8f}")
print(f"order_intensity_mad_medium={medium_m:.8f}")
print(f"order_intensity_mad_strong={strong_m:.8f}")
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

# Residual 8 px grid ratio must fall vs the compressed source for
# every apply preset. strong (raised thresholds) must also fall
# below medium. On FFmpeg 7.1.5, filter=weak at default thresholds
# can leave a slightly lower residual ratio than filter=strong at
# the same defaults, so subtle-vs-medium intensity is not claimed
# on that ratio. Intensity order is the documented mean-absolute
# RGB change from the compressed source in the analysis ROI.
expect(subtle_r < source_r, f"subtle ratio ({subtle_r}) should be below source ({source_r})")
expect(medium_r < source_r, f"medium ratio ({medium_r}) should be below source ({source_r})")
expect(strong_r < source_r, f"strong ratio ({strong_r}) should be below source ({source_r})")
expect(strong_r < medium_r, f"strong ratio ({strong_r}) should be below medium ({medium_r})")
print(f"block_ratio_drop_medium_to_strong={medium_r - strong_r:.8f}")

expect(subtle_m < medium_m, f"medium intensity MAD ({medium_m}) should exceed subtle ({subtle_m})")
expect(medium_m < strong_m, f"strong intensity MAD ({strong_m}) should exceed medium ({medium_m})")
span = strong_m - subtle_m
expect(span > span_min, f"subtle-to-strong intensity MAD span too small: {span}")
print(f"intensity_mad_span_subtle_to_strong={span:.8f}")
if failed:
    sys.exit(1)
print("deblock_intensity_order_ok=1")
OPY

echo
echo "E2E OK"
