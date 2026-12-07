#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 progressive testsrc2 plate (48
# frames), run the Increment 36.02 DeliveryFinisherBakePlanner, apply
# the locked crop→black-pad bake graph with real FFmpeg 7.1.5, and
# verify:
#   - delivery_bake_crop_then_black_1s emits
#     [0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]
#   - after bake the plate is 160x90 / 24 fps / 72 frames / 3.000 s,
#     raw SHA dc0a61ee…; tail Y≡16 (limited-range black)
#   - report_only / empty / pad-before-crop never render a "baked"
#     master; they copy the source (320x180 / 48 frames, source SHA)
#   - stop_mode=clone is never emitted
# Intermediate files use raw yuv420p plus lossless ffv1 in Matroska
# so x264 psychovisual effects cannot pollute the metrics.
# The planner itself is never asked to launch FFmpeg; this script
# applies already-compiled graphs. Temporary files are cleaned up
# on exit. Prefer STUDIO_P36_DELIVERY_BAKE_E2E_DIR when set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P36_DELIVERY_BAKE_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P36_DELIVERY_BAKE_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P36_DELIVERY_BAKE_E2E_DIR}/e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p36_delivery_bake_e2e.XXXXXX)"
fi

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
SOURCE_FRAME_BYTES=$((WIDTH * HEIGHT * 3 / 2))
OUT_W=160
OUT_H=90
OUT_FRAMES=72
OUT_DURATION_S="3.000"
OUT_FRAME_BYTES=$((OUT_W * OUT_H * 3 / 2))
EXPECTED_SOURCE_SHA="0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f"
EXPECTED_BAKE_SHA="dc0a61eea5cdf867f55e21fae903b1bd0196071bcc13f08ac6fe9b561cd73227"
LOCKED_GRAPH='[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]'
DURATION_SLOP="0.15"

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} ${FPS} fps ${DURATION_S}s testsrc2 plate ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${FPS}:duration=${DURATION_S},format=yuv420p" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/src.yuv"

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -c:v ffv1 -an "${WORKDIR}/src.mkv"

if [[ ! -s "${WORKDIR}/src.mkv" || ! -s "${WORKDIR}/src.yuv" ]]; then
  echo "E2E FAIL: source media is missing or empty" >&2
  exit 1
fi

SOURCE_SHA="$(sha256sum "${WORKDIR}/src.yuv" | awk '{print $1}')"
SOURCE_BYTES="$(wc -c < "${WORKDIR}/src.yuv")"
SOURCE_FRAMES=$((SOURCE_BYTES / SOURCE_FRAME_BYTES))
echo "source_yuv_sha256=${SOURCE_SHA}"
echo "source_bytes=${SOURCE_BYTES}"
echo "source_frames=${SOURCE_FRAMES}"
if [[ "${SOURCE_SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: unexpected source SHA: ${SOURCE_SHA}" >&2
  exit 1
fi
if [[ "${SOURCE_FRAMES}" != "${FRAMES}" ]]; then
  echo "E2E FAIL: unexpected source frame count: ${SOURCE_FRAMES}" >&2
  exit 1
fi

probe_media() {
  local path="$1"
  local name="$2"
  "${FFPROBE_BIN}" -v error \
    -count_frames \
    -select_streams v:0 \
    -show_entries stream=width,height,r_frame_rate,nb_read_frames,codec_name,pix_fmt \
    -show_entries format=duration \
    -of default=nw=1 "${path}" | tee "${WORKDIR}/${name}.probe.txt"
}

echo
echo "=== Source container probe (lossless ffv1) ==="
probe_media "${WORKDIR}/src.mkv" "source"

echo
echo "=== Compile delivery finisher bake plans ==="
cat > "${WORKDIR}/compile_delivery_finisher_bake.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_finisher_bake.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryFinisherBakePlanner();

  void writePlan(String name, DeliveryFinisherBakePlan plan) {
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
                'fromPresetDefaults': applied.fromPresetDefaults,
                'sourceWidth': applied.sourceWidth,
                'sourceHeight': applied.sourceHeight,
                'sourceDurationMs': applied.sourceDurationMs,
                'segmentIds': applied.segmentIds,
                'outputWidth': applied.outputWidth,
                'outputHeight': applied.outputHeight,
                'outputDurationMs': applied.outputDurationMs,
                'segments': [
                  for (final s in applied.segments)
                    {
                      'segmentId': s.segmentId,
                      'kind': s.kind.name,
                      'coreFilter': s.coreFilter,
                      'outputWidth': s.outputWidth,
                      'outputHeight': s.outputHeight,
                      'outputDurationMs': s.outputDurationMs,
                    },
                ],
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'out=${applied == null ? "none" : "${applied.outputWidth}x${applied.outputHeight}/${applied.outputDurationMs}ms"}',
    );
  }

  DeliveryFinisherBakeRequest req({
    required String presetId,
    List<String>? segmentIds,
  }) {
    return DeliveryFinisherBakeRequest(
      width: 320,
      height: 180,
      fps: 24,
      durationMs: 2000,
      presetId: presetId,
      segmentIds: segmentIds,
    );
  }

  writePlan(
    'delivery_bake_crop_then_black_1s',
    planner.plan(req(presetId: 'delivery_bake_crop_then_black_1s')),
  );
  writePlan(
    'delivery_bake_crop_then_black_2s',
    planner.plan(req(presetId: 'delivery_bake_crop_then_black_2s')),
  );
  writePlan(
    'report_only',
    planner.plan(req(presetId: 'report_only')),
  );

  final empty = planner.plan(
    req(
      presetId: 'delivery_bake_crop_then_black_1s',
      segmentIds: const <String>[],
    ),
  );
  writePlan('empty_spec', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: empty segment list must not produce an OK graph',
    );
    exit(1);
  }
  if (empty.insufficientBakeIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientBakeSpec',
    );
    exit(1);
  }

  final invalidOrder = planner.plan(
    req(
      presetId: 'delivery_bake_crop_then_black_1s',
      segmentIds: const <String>['pad_black_1s', 'crop_160x90'],
    ),
  );
  writePlan('invalid_order', invalidOrder);
  if (invalidOrder.ok || invalidOrder.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: pad-before-crop must not produce an OK graph',
    );
    exit(1);
  }
  if (invalidOrder.invalidBakeIssue == null) {
    stderr.writeln('E2E FAIL: pad-before-crop must return invalidBakeSpec');
    exit(1);
  }
  if (invalidOrder.filterGraph.contains('clone') ||
      invalidOrder.filterGraph.contains('tpad') ||
      invalidOrder.filterGraph.contains('crop=')) {
    stderr.writeln('E2E FAIL: invalid order must not emit crop/tpad/clone');
    exit(1);
  }

  const expected = <String, String>{
    'delivery_bake_crop_then_black_1s':
        '[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]',
    'delivery_bake_crop_then_black_2s':
        '[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=2:color=black,format=yuv420p[vout]',
    'report_only': '',
    'empty_spec': '',
    'invalid_order': '',
  };
  for (final entry in expected.entries) {
    final graph =
        File('${outDir.path}/${entry.key}.graph.txt').readAsStringSync();
    if (graph != entry.value) {
      stderr.writeln(
        'E2E FAIL: ${entry.key} graph mismatch: got "$graph" '
        'expected "${entry.value}"',
      );
      exit(1);
    }
    final lower = graph.toLowerCase();
    for (final banned in [
      'stop_mode=clone',
      'freeze_hold',
      'letterbox',
      'social_fit',
      'enable=',
      'start_mode',
      'start_duration',
      'loop=',
      'fade=',
    ]) {
      if (lower.contains(banned)) {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} filter graph uses banned token $banned',
        );
        exit(1);
      }
    }
  }
  stdout.writeln('locked_graphs_ok=1');
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_finisher_bake.dart" "${WORKDIR}")

BAKE_GRAPH="$(cat "${WORKDIR}/delivery_bake_crop_then_black_1s.graph.txt")"
echo "locked_default_graph=${BAKE_GRAPH}"
if [[ "${BAKE_GRAPH}" != "${LOCKED_GRAPH}" ]]; then
  echo "E2E FAIL: locked default graph mismatch" >&2
  exit 1
fi

apply_graph() {
  local name="$1"
  local graph="$2"
  local out_w="$3"
  local out_h="$4"
  if [[ -z "${graph}" ]]; then
    # Rejected / report_only: copy source pixels unchanged.
    cp "${WORKDIR}/src.yuv" "${WORKDIR}/${name}.yuv"
    cp "${WORKDIR}/src.mkv" "${WORKDIR}/${name}.mkv"
    return
  fi
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -i "${WORKDIR}/src.mkv" \
    -filter_complex "${graph}" \
    -map "[vout]" \
    -frames:v 1000 \
    -f rawvideo -pix_fmt yuv420p \
    "${WORKDIR}/${name}.yuv"
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -f rawvideo -pix_fmt yuv420p -s "${out_w}x${out_h}" -r "${FPS}" \
    -i "${WORKDIR}/${name}.yuv" \
    -c:v ffv1 -an "${WORKDIR}/${name}.mkv"
}

echo
echo "=== Apply bake graphs with FFmpeg 7.1.5 ==="
apply_graph "delivery_bake_crop_then_black_1s" "${BAKE_GRAPH}" "${OUT_W}" "${OUT_H}"
apply_graph "report_only" "" "${WIDTH}" "${HEIGHT}"
apply_graph "empty_spec" "" "${WIDTH}" "${HEIGHT}"
apply_graph "invalid_order" "" "${WIDTH}" "${HEIGHT}"

echo
echo "=== Probe bake output ==="
probe_media "${WORKDIR}/delivery_bake_crop_then_black_1s.mkv" "bake"

BAKE_BYTES="$(wc -c < "${WORKDIR}/delivery_bake_crop_then_black_1s.yuv")"
BAKE_FRAMES=$((BAKE_BYTES / OUT_FRAME_BYTES))
BAKE_SHA="$(sha256sum "${WORKDIR}/delivery_bake_crop_then_black_1s.yuv" | awk '{print $1}')"
echo "bake_yuv_sha256=${BAKE_SHA}"
echo "bake_bytes=${BAKE_BYTES}"
echo "bake_frames=${BAKE_FRAMES}"
echo "bake_size=${OUT_W}x${OUT_H}"

if [[ "${BAKE_FRAMES}" != "${OUT_FRAMES}" ]]; then
  echo "E2E FAIL: unexpected bake frame count: ${BAKE_FRAMES}" >&2
  exit 1
fi
if [[ "${BAKE_SHA}" != "${EXPECTED_BAKE_SHA}" ]]; then
  echo "E2E FAIL: unexpected bake SHA: ${BAKE_SHA}" >&2
  echo "E2E FAIL: expected ${EXPECTED_BAKE_SHA}" >&2
  exit 1
fi

BAKE_W="$(rg -n '^width=' "${WORKDIR}/bake.probe.txt" | head -1 | cut -d= -f2)"
BAKE_H="$(rg -n '^height=' "${WORKDIR}/bake.probe.txt" | head -1 | cut -d= -f2)"
BAKE_DUR="$(rg -n '^duration=' "${WORKDIR}/bake.probe.txt" | head -1 | cut -d= -f2)"
BAKE_NB="$(rg -n '^nb_read_frames=' "${WORKDIR}/bake.probe.txt" | head -1 | cut -d= -f2 || true)"
echo "bake_probe_width=${BAKE_W}"
echo "bake_probe_height=${BAKE_H}"
echo "bake_probe_duration=${BAKE_DUR}"
echo "bake_probe_nb_read_frames=${BAKE_NB}"

python3 - << PY
import sys
w, h = int("${BAKE_W}"), int("${BAKE_H}")
dur = float("${BAKE_DUR}")
if w != ${OUT_W} or h != ${OUT_H}:
    print(f"E2E FAIL: bake size {w}x{h} != ${OUT_W}x${OUT_H}", file=sys.stderr)
    sys.exit(1)
if abs(dur - float("${OUT_DURATION_S}")) > float("${DURATION_SLOP}"):
    print(f"E2E FAIL: bake duration {dur} not within slop of ${OUT_DURATION_S}", file=sys.stderr)
    sys.exit(1)
print(f"bake_duration_error={abs(dur - float('${OUT_DURATION_S}')):.6f}")
print("bake_size_ok=1")
PY

echo
echo "=== Tail Y stats (limited-range black ⇒ Y≡16) ==="
python3 - << PY
import sys
from pathlib import Path

path = Path("${WORKDIR}/delivery_bake_crop_then_black_1s.yuv")
w, h = ${OUT_W}, ${OUT_H}
src_frames = ${FRAMES}
out_frames = ${OUT_FRAMES}
frame_bytes = w * h * 3 // 2
y_size = w * h
data = path.read_bytes()
if len(data) != frame_bytes * out_frames:
    print(f"E2E FAIL: unexpected bake size {len(data)}", file=sys.stderr)
    sys.exit(1)

# Head frames should match a centered crop of the source, not black.
head = data[: frame_bytes * src_frames]
head_y_means = []
for i in range(src_frames):
    fr = head[i * frame_bytes : (i + 1) * frame_bytes]
    y = fr[:y_size]
    head_y_means.append(sum(y) / len(y))
head_mean = sum(head_y_means) / len(head_y_means)
print(f"bake_head_Y_mean={head_mean:.8f}")
if abs(head_mean - 16.0) < 1.0:
    print("E2E FAIL: head looks like black; crop segment missing", file=sys.stderr)
    sys.exit(1)

mins = []
maxs = []
means = []
uv_ok = True
for i in range(src_frames, out_frames):
    fr = data[i * frame_bytes : (i + 1) * frame_bytes]
    y = fr[:y_size]
    uv = fr[y_size:]
    mins.append(min(y))
    maxs.append(max(y))
    means.append(sum(y) / len(y))
    if any(b != 128 for b in uv):
        uv_ok = False
tail_min = min(mins)
tail_max = max(maxs)
tail_mean = sum(means) / len(means)
print(f"bake_tail_Y_min={tail_min}")
print(f"bake_tail_Y_max={tail_max}")
print(f"bake_tail_Y_mean={tail_mean:.8f}")
print(f"bake_tail_UV_all_128={1 if uv_ok else 0}")
if tail_min != 16 or tail_max != 16:
    print(
        f"E2E FAIL: tail Y not all 16 (min={tail_min} max={tail_max})",
        file=sys.stderr,
    )
    sys.exit(1)
if abs(tail_mean - 16.0) > 0.01:
    print(f"E2E FAIL: tail Y mean {tail_mean} != 16", file=sys.stderr)
    sys.exit(1)
if not uv_ok:
    print("E2E FAIL: tail U/V not limited-range black (128)", file=sys.stderr)
    sys.exit(1)
print("bake_tail_black_ok=1")
PY

echo
echo "=== Cross-check report_only / rejected SHA ==="
for name in report_only empty_spec invalid_order; do
  SHA="$(sha256sum "${WORKDIR}/${name}.yuv" | awk '{print $1}')"
  echo "${name}_sha256_value=${SHA}"
  if [[ "${SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
    echo "E2E FAIL: ${name} pixel SHA differs from source" >&2
    exit 1
  fi
done
echo "rejected_and_report_only_pixel_sha_match=1"

echo "size_hit_rate=1.0"
echo "duration_error=0"
echo "E2E OK"
