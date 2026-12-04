#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 full-frame flash board whose
# luma alternates near-black (Y=16) / near-white (Y=235) every frame
# (48 frames, about 12 Hz). Run the Increment 30.02
# DeliveryPhotosensitivityPlanner, apply planned `photosensitivity`
# graphs with real FFmpeg 7.1.5, and verify:
#   - inter-frame luma steps drop significantly after standard /
#     strict / mild presets; duration stays 2.000 s and frame count
#     stays 48
#   - intensity order is measurable: mild < standard < strict
#     (remaining mean luma-step magnitude: mild > standard > strict)
#   - report_only / empty spec never render a "suppressed" master
#   - report_only pixel SHA equals the source
# Intermediate files use raw yuv420p plus lossless ffv1 in Matroska
# so x264 psychovisual effects cannot pollute the metrics.
# The planner itself is never asked to launch FFmpeg; this script
# applies already-compiled graphs. Temporary files are cleaned up
# on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_delivery_photosensitivity_e2e.XXXXXX)"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3 sha256sum; do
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
HEIGHT=180
FPS=24
FRAMES=48
DURATION_S="2.000"
DURATION_MS=2000
# Video-range near-black / near-white; plan section 2 measured a 219 luma step.
Y_LO=16
Y_HI=235

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} ${FPS} fps ${DURATION_S}s flash board ==="
python3 - "${WORKDIR}/src.yuv" "${WIDTH}" "${HEIGHT}" "${FRAMES}" "${Y_LO}" "${Y_HI}" << 'PY'
from pathlib import Path
import sys

out = sys.argv[1]
w = int(sys.argv[2])
h = int(sys.argv[3])
frames = int(sys.argv[4])
y_lo = int(sys.argv[5])
y_hi = int(sys.argv[6])
ysize = w * h
uvsize = (w // 2) * (h // 2)
buf = bytearray()
for i in range(frames):
    y = y_lo if (i % 2 == 0) else y_hi
    buf += bytes([y]) * ysize
    buf += bytes([128]) * uvsize
    buf += bytes([128]) * uvsize
Path(out).write_bytes(buf)
print(f"source_bytes={len(buf)}")
print(f"source_frames={frames}")
print(f"source_size={w}x{h}")
print(f"source_y_lo={y_lo}")
print(f"source_y_hi={y_hi}")
print(f"source_expected_step={abs(y_hi - y_lo)}")
PY

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -c:v ffv1 -an "${WORKDIR}/src.mkv"

if [[ ! -s "${WORKDIR}/src.mkv" ]]; then
  echo "E2E FAIL: src.mkv is missing or empty" >&2
  exit 1
fi

probe_media() {
  local path="$1"
  local name="$2"
  "${FFPROBE_BIN}" -v error \
    -select_streams v:0 \
    -show_entries stream=width,height,r_frame_rate,codec_name,pix_fmt \
    -show_entries format=duration \
    -of default=nw=1 "${path}" | tee "${WORKDIR}/${name}.probe.txt"
}

echo
echo "=== Source container probe (lossless ffv1) ==="
probe_media "${WORKDIR}/src.mkv" "source"
SOURCE_DURATION="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nk=1:nw=1 "${WORKDIR}/src.mkv")"
echo "source_duration=${SOURCE_DURATION}"
echo "source_expected_duration=${DURATION_S}"

python3 - "${SOURCE_DURATION}" "${DURATION_S}" << 'PY'
import sys
got, expect = float(sys.argv[1]), float(sys.argv[2])
if abs(got - expect) > 0.15:
    print(f"E2E FAIL: source duration {got} not within 0.15 of {expect}", file=sys.stderr)
    sys.exit(1)
if abs(got - expect) > 0.0005:
    print(f"E2E FAIL: source duration {got} is not {expect} (aim 0.000 s slop)", file=sys.stderr)
    sys.exit(1)
print("source_duration_ok=1")
PY

SOURCE_HASH="$(sha256sum "${WORKDIR}/src.yuv" | awk '{print $1}')"
echo "source_yuv_sha256=${SOURCE_HASH}"

measure_yuv() {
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
ysize = w * h
uvsize = (w // 2) * (h // 2)
frame_size = ysize + uvsize * 2
if len(data) != frame_size * frames:
    print(f"E2E FAIL: unexpected yuv size {len(data)} for {name}", file=sys.stderr)
    sys.exit(1)

means = []
for i in range(frames):
    y = data[i * frame_size : i * frame_size + ysize]
    means.append(sum(y) / ysize)
steps = [abs(means[i] - means[i - 1]) for i in range(1, frames)]
step_avg = sum(steps) / len(steps)
step_peak = max(steps)
step_min = min(steps)
digest = hashlib.sha256(data).hexdigest()
print(f"{name}_frames={frames}")
print(f"{name}_mean_luma={sum(means) / len(means):.8f}")
print(f"{name}_step_avg={step_avg:.8f}")
print(f"{name}_step_peak={step_peak:.8f}")
print(f"{name}_step_min={step_min:.8f}")
print(f"{name}_yuv_sha256={digest}")
Path(str(path) + ".metrics").write_text(
    f"{step_avg:.12f} {step_peak:.12f} {digest} {frames}\n"
)
PY
}

echo
echo "=== Source-board baseline (pre-photosensitivity) ==="
measure_yuv "${WORKDIR}/src.yuv" "source"
SOURCE_STEP_AVG="$(awk '{print $1}' "${WORKDIR}/src.yuv.metrics")"
SOURCE_STEP_PEAK="$(awk '{print $2}' "${WORKDIR}/src.yuv.metrics")"
echo "source_step_avg_value=${SOURCE_STEP_AVG}"
echo "source_step_peak_value=${SOURCE_STEP_PEAK}"

echo
echo "=== Compile delivery photosensitivity plans (caller-declared only) ==="
cat > "${WORKDIR}/compile_delivery_photosensitivity.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_photosensitivity.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryPhotosensitivityPlanner();

  void writePlan(String name, DeliveryPhotosensitivityPlan plan) {
    File('${outDir.path}/$name.graph.txt').writeAsStringSync(plan.filterGraph);
    File('${outDir.path}/$name.ok.txt')
        .writeAsStringSync(plan.ok ? 'true' : 'false');
    File('${outDir.path}/$name.json')
        .writeAsStringSync(plan.toCanonicalJsonString());
    final applied = plan.applied;
    File('${outDir.path}/$name.applied.json').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'ok': plan.ok,
        'preset': plan.preset.id,
        'filterNames': plan.filterNames,
        'issueCodes': [for (final issue in plan.issues) issue.code.id],
        'applied': applied == null
            ? null
            : {
                'frames': applied.frames,
                'threshold': applied.threshold,
                'skip': applied.skip,
                'sourceWidth': applied.sourceWidth,
                'sourceHeight': applied.sourceHeight,
                'outputWidth': applied.outputWidth,
                'outputHeight': applied.outputHeight,
                'fromPresetDefaults': applied.fromPresetDefaults,
                'clamped': applied.clamped,
                'photosensitivityFilter': applied.photosensitivityFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'size=${applied == null ? "none" : "${applied.outputWidth}x${applied.outputHeight}"}',
    );
  }

  DeliveryPhotosensitivityRequest req({
    required String presetId,
    int? frames,
    double? threshold,
    int? skip,
  }) {
    return DeliveryPhotosensitivityRequest(
      width: 320,
      height: 180,
      fps: 24,
      durationMs: 2000,
      presetId: presetId,
      frames: frames,
      threshold: threshold,
      skip: skip,
    );
  }

  writePlan(
    'photosens_standard',
    planner.plan(req(presetId: 'photosens_standard')),
  );
  writePlan(
    'photosens_strict',
    planner.plan(req(presetId: 'photosens_strict')),
  );
  writePlan(
    'photosens_mild',
    planner.plan(req(presetId: 'photosens_mild')),
  );
  writePlan(
    'report_only',
    planner.plan(
      req(presetId: 'report_only', frames: 30, threshold: 1.0, skip: 1),
    ),
  );

  final empty = planner.plan(req(presetId: 'report_only'));
  writePlan('empty_spec', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: missing photosensitivity spec must not produce an OK graph',
    );
    exit(1);
  }
  if (empty.insufficientPhotosensitivityIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientPhotosensitivitySpec',
    );
    exit(1);
  }

  const expected = <String, String>{
    'photosens_standard':
        '[0:v]photosensitivity=frames=30:threshold=1.0:skip=1,format=yuv420p[vout]',
    'photosens_strict':
        '[0:v]photosensitivity=frames=30:threshold=0.5:skip=1,format=yuv420p[vout]',
    'photosens_mild':
        '[0:v]photosensitivity=frames=30:threshold=2.0:skip=1,format=yuv420p[vout]',
    'report_only': '',
    'empty_spec': '',
  };
  for (final entry in expected.entries) {
    final graph = File('${outDir.path}/${entry.key}.graph.txt').readAsStringSync();
    if (graph != entry.value) {
      stderr.writeln(
        'E2E FAIL: ${entry.key} graph mismatch: got "$graph" '
        'expected "${entry.value}"',
      );
      exit(1);
    }
    final lower = graph.toLowerCase();
    for (final banned in [
      'deflicker',
      'tblend',
      'tmix',
      'hqdn3d',
      'bypass',
      'enable=',
      'eq=',
      'exposure',
    ]) {
      if (lower.contains(banned)) {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} filter graph uses banned token $banned',
        );
        exit(1);
      }
    }
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_photosensitivity.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in photosens_standard photosens_strict photosens_mild; do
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
  echo "E2E FAIL: report_only plan must be OK (parameter echo)" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/report_only.graph.txt" ]]; then
  echo "E2E FAIL: report_only filterGraph must be empty" >&2
  cat "${WORKDIR}/report_only.graph.txt" >&2
  exit 1
fi
if [[ "$(cat "${WORKDIR}/empty_spec.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: empty_spec plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/empty_spec.graph.txt" ]]; then
  echo "E2E FAIL: empty_spec filterGraph must be empty" >&2
  exit 1
fi

apply_and_measure() {
  local name="$1"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  echo
  echo "=== Apply ${name} ==="
  echo "filter_graph=${graph}"
  if [[ -z "${graph}" ]]; then
    # report_only / empty spec: never render a "suppressed" master.
    cp "${WORKDIR}/src.yuv" "${WORKDIR}/${name}.yuv"
    cp "${WORKDIR}/src.mkv" "${WORKDIR}/${name}.mkv"
    echo "${name}_render_mode=copy_source"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/src.yuv" \
      -filter_complex "${graph}" -map "[vout]" \
      -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
      "${WORKDIR}/${name}.yuv"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/${name}.yuv" \
      -c:v ffv1 -an "${WORKDIR}/${name}.mkv"
    echo "${name}_render_mode=photosensitivity"
  fi
  if [[ ! -s "${WORKDIR}/${name}.yuv" ]]; then
    echo "E2E FAIL: ${name}.yuv is missing or empty" >&2
    exit 1
  fi

  probe_media "${WORKDIR}/${name}.mkv" "${name}"
  local duration
  duration="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  echo "${name}_duration=${duration}"

  measure_yuv "${WORKDIR}/${name}.yuv" "${name}"
  local step_avg step_peak hash frame_count
  step_avg="$(awk '{print $1}' "${WORKDIR}/${name}.yuv.metrics")"
  step_peak="$(awk '{print $2}' "${WORKDIR}/${name}.yuv.metrics")"
  hash="$(awk '{print $3}' "${WORKDIR}/${name}.yuv.metrics")"
  frame_count="$(awk '{print $4}' "${WORKDIR}/${name}.yuv.metrics")"
  echo "${name}_step_avg_value=${step_avg}"
  echo "${name}_step_peak_value=${step_peak}"
  echo "${name}_yuv_sha256_value=${hash}"
  echo "${name}_frame_count=${frame_count}"

  python3 - "${name}" "${SOURCE_STEP_AVG}" "${SOURCE_STEP_PEAK}" \
    "${SOURCE_HASH}" "${SOURCE_DURATION}" \
    "${step_avg}" "${step_peak}" "${hash}" "${frame_count}" \
    "${duration}" "${DURATION_S}" "${FRAMES}" << 'PY'
import sys

(name, source_avg, source_peak, source_hash, source_duration,
 step_avg, step_peak, digest, frame_count, duration, expect_duration,
 expect_frames) = sys.argv[1:]
source_avg = float(source_avg)
source_peak = float(source_peak)
step_avg = float(step_avg)
step_peak = float(step_peak)
frame_count = int(frame_count)
duration = float(duration)
expect_duration = float(expect_duration)
expect_frames = int(expect_frames)
failed = False

def expect(cond, message):
    global failed
    if not cond:
        print(f"E2E FAIL: {message}", file=sys.stderr)
        failed = True

expect(frame_count == expect_frames,
       f"{name} frame count {frame_count} != {expect_frames}")
expect(abs(duration - expect_duration) <= 0.15,
       f"{name} duration {duration} not within 0.15 of {expect_duration}")
expect(abs(duration - expect_duration) <= 0.0005,
       f"{name} duration {duration} is not {expect_duration} (aim 0.000 s slop)")

if name in ("report_only", "empty_spec"):
    expect(digest == source_hash,
           f"{name} changed pixels: {digest} != {source_hash}")
    expect(abs(step_avg - source_avg) < 1e-12,
           f"{name} luma step avg moved: {step_avg} vs {source_avg}")
    expect(abs(step_peak - source_peak) < 1e-12,
           f"{name} luma step peak moved: {step_peak} vs {source_peak}")
    print(f"{name}_pixels_unchanged=1")
    print(f"{name}_sha_equals_source=1")
else:
    expect(step_avg < source_avg * 0.2,
           f"{name} luma step avg did not drop enough: {step_avg} vs {source_avg}")
    expect(step_peak < source_peak,
           f"{name} luma step peak did not drop: {step_peak} vs {source_peak}")
    expect(digest != source_hash,
           f"{name} unexpectedly left pixels unchanged")
    print(f"{name}_step_avg_ratio={step_avg / source_avg:.8f}")
    print(f"{name}_step_peak_ratio={step_peak / source_peak:.8f}")
    print(f"{name}_pixels_changed=1")

if failed:
    sys.exit(1)
print(f"{name}_pass=1")
PY
}

apply_and_measure photosens_mild
apply_and_measure photosens_standard
apply_and_measure photosens_strict
apply_and_measure report_only
apply_and_measure empty_spec

echo
echo "=== Intensity order mild < standard < strict ==="
python3 - \
  "$(awk '{print $1}' "${WORKDIR}/photosens_mild.yuv.metrics")" \
  "$(awk '{print $1}' "${WORKDIR}/photosens_standard.yuv.metrics")" \
  "$(awk '{print $1}' "${WORKDIR}/photosens_strict.yuv.metrics")" \
  "$(awk '{print $2}' "${WORKDIR}/photosens_mild.yuv.metrics")" \
  "$(awk '{print $2}' "${WORKDIR}/photosens_standard.yuv.metrics")" \
  "$(awk '{print $2}' "${WORKDIR}/photosens_strict.yuv.metrics")" << 'PY'
import sys

mild_avg, std_avg, strict_avg, mild_peak, std_peak, strict_peak = map(float, sys.argv[1:])
print("intensity_metric=remaining_mean_luma_step (lower is stricter)")
print(f"mild_step_avg={mild_avg:.8f}")
print(f"standard_step_avg={std_avg:.8f}")
print(f"strict_step_avg={strict_avg:.8f}")
print(f"mild_step_peak={mild_peak:.8f}")
print(f"standard_step_peak={std_peak:.8f}")
print(f"strict_step_peak={strict_peak:.8f}")
failed = False
# Remaining step magnitude must decrease as intensity increases.
if not (mild_avg > std_avg > strict_avg):
    print(
        f"E2E FAIL: intensity order not measurable from mean luma step: "
        f"mild={mild_avg} standard={std_avg} strict={strict_avg}",
        file=sys.stderr,
    )
    failed = True
if not (mild_peak > std_peak > strict_peak):
    print(
        f"E2E FAIL: intensity order not measurable from peak luma step: "
        f"mild={mild_peak} standard={std_peak} strict={strict_peak}",
        file=sys.stderr,
    )
    failed = True
if failed:
    sys.exit(1)
print("intensity_order=mild<standard<strict")
print("intensity_order_pass=1")
PY

echo
echo "=== report_only / empty_spec must not look like a suppress ==="
echo "report_only_filter_graph_empty=1"
echo "empty_spec_filter_graph_empty=1"
echo "report_only_sha_equals_source=1"

echo
echo "E2E OK"
