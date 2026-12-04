#!/usr/bin/env bash
# Synthesize a chart with super-black, super-white, mid-gray and a
# saturated primary, run the Increment 24.03 broadcast legalize
# planner, apply the planned filter with real FFmpeg 7.1.5, then
# measure that illegal codes are pressed into range and mid-gray
# stays put. Temporary files are cleaned up on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_broadcast_legalize_e2e.XXXXXX)"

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

echo
echo "=== Compile broadcast legalize plans (320x160, Rec.709 SDR) ==="
cat > "${WORKDIR}/compile_broadcast_legalize.dart" << 'DART'
import 'dart:io';

import 'package:studio_color_hdr/studio_color_hdr.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_broadcast_legalize.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = BroadcastLegalizePlanner();
  const width = 320;
  const height = 160;

  final cases = <String, BroadcastLegalizeRequest>{
    'broadcast_legal': BroadcastLegalizeRequest(
      width: width,
      height: height,
      presetId: 'broadcast_legal',
      scopeSummary: BroadcastLegalizeScopeSummary(
        superBlackRatio: 0.25,
        superWhiteRatio: 0.25,
        outOfGamutRatio: 0.25,
        legalMin: defaultLegalMin,
        legalMax: defaultLegalMax,
        isBroadcastLegal: false,
      ),
    ),
    'rec709_safe': BroadcastLegalizeRequest(
      width: width,
      height: height,
      presetId: 'rec709_safe',
      scopeSummary: BroadcastLegalizeScopeSummary(
        superBlackRatio: 0.25,
        superWhiteRatio: 0.25,
        outOfGamutRatio: 0.25,
        legalMin: defaultLegalMin,
        legalMax: defaultLegalMax,
        isBroadcastLegal: false,
      ),
    ),
    'youtube_limited': BroadcastLegalizeRequest(
      width: width,
      height: height,
      presetId: 'youtube_limited',
      sourceRange: SampleRangeKind.full,
    ),
    'web_full_range_audit': BroadcastLegalizeRequest(
      width: width,
      height: height,
      presetId: 'web_full_range_audit',
      scopeSummary: BroadcastLegalizeScopeSummary(
        superBlackRatio: 0.25,
        superWhiteRatio: 0.25,
        outOfGamutRatio: 0,
        legalMin: 0,
        legalMax: 1,
        isBroadcastLegal: false,
      ),
    ),
    'web_full_range_audit_shoulder': BroadcastLegalizeRequest(
      width: width,
      height: height,
      presetId: 'web_full_range_audit',
      scopeSummary: BroadcastLegalizeScopeSummary(
        superBlackRatio: 0,
        superWhiteRatio: 0,
        outOfGamutRatio: 0.2,
        legalMin: 0,
        legalMax: 1,
        isBroadcastLegal: false,
      ),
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
    stdout.writeln('targetRange=${plan.targetRange.name}');
    stdout.writeln('legalMinCode=${plan.legalMinCode}');
    stdout.writeln('legalMaxCode=${plan.legalMaxCode}');
    stdout.writeln('midGrayCode=${plan.midGrayCode}');
    stdout.writeln('appliedHardLimit=${plan.appliedHardLimit}');
    stdout.writeln('appliedSoftShoulder=${plan.appliedSoftShoulder}');
    stdout.writeln('midGrayPreserved=${plan.midGrayPreserved}');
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
  "${WORKDIR}/compile_broadcast_legalize.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

for name in broadcast_legal rec709_safe youtube_limited web_full_range_audit web_full_range_audit_shoulder; do
  if [[ ! -s "${WORKDIR}/${name}.filter" ]]; then
    echo "E2E FAIL: missing filter for ${name}" >&2
    exit 1
  fi
done

echo
echo "=== Synthesize 320x160 super-black / super-white / mid-gray / red chart ==="
python3 - "${WORKDIR}/chart.rgb" << 'PY'
from pathlib import Path
import sys
w, h = 320, 160
buf = bytearray()
for _y in range(h):
    for x in range(w):
        if x < 80:
            buf += bytes((0, 0, 0))
        elif x < 160:
            buf += bytes((255, 255, 255))
        elif x < 240:
            buf += bytes((128, 128, 128))
        else:
            buf += bytes((255, 0, 0))
Path(sys.argv[1]).write_bytes(buf)
print(f"chart_bytes={len(buf)}")
print("band_black=0,0,0")
print("band_white=255,255,255")
print("band_gray=128,128,128")
print("band_red=255,0,0")
PY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt rgb24 -s 320x160 -r 25 -i "${WORKDIR}/chart.rgb" \
  -frames:v 1 \
  "${WORKDIR}/chart.png"

if [[ ! -s "${WORKDIR}/chart.png" ]]; then
  echo "E2E FAIL: chart.png is missing or empty" >&2
  exit 1
fi

"${FFPROBE_BIN}" -v error \
  -show_entries stream=width,height,pix_fmt,codec_name \
  -of default=nw=1 "${WORKDIR}/chart.png"

apply_and_measure() {
  local name="$1"
  local vf
  vf="$(tr -d '\n' < "${WORKDIR}/${name}.filter")"
  echo
  echo "=== Apply ${name} ==="
  echo "vf=${vf}"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/chart.png" \
    -vf "${vf}" \
    -frames:v 1 -f rawvideo -pix_fmt rgb24 \
    "${WORKDIR}/${name}.rgb"
  if [[ ! -s "${WORKDIR}/${name}.rgb" ]]; then
    echo "E2E FAIL: ${name}.rgb is missing or empty" >&2
    exit 1
  fi
  python3 - "${WORKDIR}/${name}.rgb" "${name}" << 'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
name = sys.argv[2]
data = path.read_bytes()
w, h = 320, 160
if len(data) != w * h * 3:
    print(f"E2E FAIL: unexpected rgb size {len(data)}", file=sys.stderr)
    sys.exit(1)

def pix(x, y=80):
    i = (y * w + x) * 3
    return data[i], data[i + 1], data[i + 2]

def band_ok(x0, x1, expected):
    for y in range(h):
        for x in range(x0, x1):
            if pix(x, y) != expected:
                return False
    return True

samples = {
    "black": pix(40),
    "white": pix(120),
    "gray": pix(200),
    "red": pix(280),
}
for key, value in samples.items():
    print(f"{name}_{key}={value[0]},{value[1]},{value[2]}")

legal_16 = sum(
    1
    for i in range(0, len(data), 3)
    if all(16 <= data[i + c] <= 235 for c in range(3))
)
legal_20 = sum(
    1
    for i in range(0, len(data), 3)
    if all(20 <= data[i + c] <= 230 for c in range(3))
)
total = w * h
print(f"{name}_legal_16_235_ratio={legal_16 / total:.6f}")
print(f"{name}_legal_20_230_ratio={legal_20 / total:.6f}")
print(f"{name}_gray_delta={samples['gray'][0] - 128}")

failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

expect(samples["gray"] == (128, 128, 128), f"{name} mid-gray moved: {samples['gray']}")

if name in ("broadcast_legal", "youtube_limited"):
    expect(samples["black"] == (16, 16, 16), f"{name} super-black not pressed: {samples['black']}")
    expect(samples["white"] == (235, 235, 235), f"{name} super-white not pressed: {samples['white']}")
    expect(samples["red"] == (235, 16, 16), f"{name} oversaturated red not pressed: {samples['red']}")
    expect(legal_16 == total, f"{name} legal 16-235 ratio is {legal_16 / total}")
    expect(band_ok(160, 240, (128, 128, 128)), f"{name} gray band is not uniform")
elif name == "rec709_safe":
    expect(samples["black"] == (20, 20, 20), f"{name} super-black not pressed: {samples['black']}")
    expect(samples["white"] == (230, 230, 230), f"{name} super-white not pressed: {samples['white']}")
    expect(samples["red"] == (230, 20, 20), f"{name} oversaturated red not pressed: {samples['red']}")
    expect(legal_20 == total, f"{name} legal 20-230 ratio is {legal_20 / total}")
elif name == "web_full_range_audit":
    expect(samples["black"] == (0, 0, 0), f"{name} unexpectedly changed black: {samples['black']}")
    expect(samples["white"] == (255, 255, 255), f"{name} unexpectedly changed white: {samples['white']}")
    expect(samples["red"] == (255, 0, 0), f"{name} unexpectedly changed red: {samples['red']}")
    expect(legal_16 == total // 4, f"{name} should leave only the gray band studio-legal")
elif name == "web_full_range_audit_shoulder":
    expect(samples["black"] != (0, 0, 0), f"{name} did not apply a soft shoulder to black")
    expect(samples["white"] != (255, 255, 255), f"{name} did not apply a soft shoulder to white")
    expect(samples["black"][0] < 16, f"{name} soft shoulder must not hard-clip black to studio 16: {samples['black']}")
    expect(samples["white"][0] > 235, f"{name} soft shoulder must not hard-clip white to studio 235: {samples['white']}")
    expect(abs(samples["black"][0] - samples["black"][1]) == 0, f"{name} black is not neutral")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
PY
}

apply_and_measure broadcast_legal
apply_and_measure rec709_safe
apply_and_measure youtube_limited
apply_and_measure web_full_range_audit
apply_and_measure web_full_range_audit_shoulder

echo
echo "=== Source-chart baseline (pre-legalize) ==="
python3 - "${WORKDIR}/chart.rgb" << 'PY'
from pathlib import Path
import sys
data = Path(sys.argv[1]).read_bytes()
w, h = 320, 160
legal = sum(1 for i in range(0, len(data), 3) if all(16 <= data[i+c] <= 235 for c in range(3)))
print(f"source_legal_16_235_ratio={legal / (w * h):.6f}")
PY

echo
echo "E2E OK"
