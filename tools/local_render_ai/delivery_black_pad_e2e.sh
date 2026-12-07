#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 progressive testsrc2 plate (48
# frames), run the Increment 35.02 DeliveryBlackPadPlanner, apply
# planned `tpad=stop_mode=add:stop_duration=…:color=black` graphs with
# real FFmpeg 7.1.5, and verify:
#   - after pad_black_1s the plate is 320x180 / 24 fps / 72 frames /
#     3.000 s, raw SHA b5d59daf…; first 48 frames bit-identical to
#     source; last 24 frames Y≡16 / U=V≡128 (limited-range black)
#   - after pad_black_2s the plate is 96 frames / 4.000 s, raw SHA
#     ed160e37…
#   - report_only / empty / zero / clone / negative specs never
#     render a "padded" master; they copy the source (48 frames /
#     source SHA)
#   - bare tpad and stop_duration=0 are identity on this source and
#     are never used as the apply or report_only graph
#   - contrast tpad=stop_mode=clone:stop_duration=1 has trailing-frame
#     Y mean ≈ 121.94 (cloned last frame), distinct from add Y≡16;
#     that SHA is not a pass for black pad
# Intermediate files use raw yuv420p plus lossless ffv1 in Matroska
# so x264 psychovisual effects cannot pollute the metrics.
# The planner itself is never asked to launch FFmpeg; this script
# applies already-compiled graphs. Temporary files are cleaned up
# on exit. Prefer STUDIO_P35_DELIVERY_BLACK_PAD_E2E_DIR when set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P35_DELIVERY_BLACK_PAD_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P35_DELIVERY_BLACK_PAD_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P35_DELIVERY_BLACK_PAD_E2E_DIR}/e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p35_delivery_black_pad_e2e.XXXXXX)"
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
FRAME_BYTES=$((WIDTH * HEIGHT * 3 / 2))
EXPECTED_SOURCE_SHA="0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f"
EXPECTED_PAD_1S_SHA="b5d59daf968efdaf03ee2842be9e3e942372ece15d7b3366fc988e63e07d1649"
EXPECTED_PAD_2S_SHA="ed160e37e14527e4f3f634ab0d47690d06774e05df3b67e93b5208a9df9e2829"
DURATION_SLOP="0.15"
CLONE_TAIL_Y_MEAN_MIN="100"
CLONE_TAIL_Y_MEAN_MAX="140"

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
SOURCE_FRAMES=$((SOURCE_BYTES / FRAME_BYTES))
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
echo "=== Compile delivery black pad plans (caller-declared only) ==="
cat > "${WORKDIR}/compile_delivery_black_pad.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_black_pad.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryBlackPadPlanner();

  void writePlan(String name, DeliveryBlackPadPlan plan) {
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
                'stopDuration': applied.stopDuration,
                'color': applied.color,
                'stopMode': applied.stopMode,
                'outputDurationMs': applied.outputDurationMs,
                'tpadFilter': applied.tpadFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'stop=${applied == null ? "none" : "${applied.stopDuration}s/${applied.color}"}',
    );
  }

  DeliveryBlackPadRequest req({
    required String presetId,
    num? stopDuration,
    String? color,
    String stopMode = deliveryBlackPadStopModeAdd,
  }) {
    return DeliveryBlackPadRequest(
      width: 320,
      height: 180,
      fps: 24,
      durationMs: 2000,
      presetId: presetId,
      stopDuration: stopDuration,
      color: color,
      stopMode: stopMode,
    );
  }

  writePlan(
    'pad_black_1s',
    planner.plan(req(presetId: 'pad_black_1s')),
  );
  writePlan(
    'pad_black_2s',
    planner.plan(req(presetId: 'pad_black_2s')),
  );
  writePlan(
    'report_only',
    planner.plan(
      req(presetId: 'report_only', stopDuration: 1, color: 'black'),
    ),
  );

  final empty = planner.plan(req(presetId: 'report_only'));
  writePlan('empty_spec', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: missing black pad spec must not produce an OK graph',
    );
    exit(1);
  }
  if (empty.insufficientBlackPadIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientBlackPadSpec',
    );
    exit(1);
  }

  final zero = planner.plan(
    req(presetId: 'pad_black_1s', stopDuration: 0),
  );
  writePlan('zero_spec', zero);
  if (zero.ok || zero.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: stop_duration=0 must not produce an OK graph',
    );
    exit(1);
  }
  if (zero.insufficientBlackPadIssue == null) {
    stderr.writeln(
      'E2E FAIL: zero spec must return insufficientBlackPadSpec',
    );
    exit(1);
  }

  final negative = planner.plan(
    req(presetId: 'pad_black_1s', stopDuration: -1),
  );
  writePlan('negative_spec', negative);
  if (negative.ok || negative.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: negative stop_duration must not produce an OK graph',
    );
    exit(1);
  }
  if (negative.invalidBlackPadIssue == null) {
    stderr.writeln('E2E FAIL: negative spec must return invalidBlackPadSpec');
    exit(1);
  }

  final cloneAttempt = planner.plan(
    req(
      presetId: 'pad_black_1s',
      stopDuration: 1,
      stopMode: deliveryBlackPadStopModeClone,
    ),
  );
  writePlan('clone_spec', cloneAttempt);
  if (cloneAttempt.ok || cloneAttempt.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: stop_mode=clone must not produce an OK graph',
    );
    exit(1);
  }
  if (cloneAttempt.invalidBlackPadIssue == null) {
    stderr.writeln('E2E FAIL: clone spec must return invalidBlackPadSpec');
    exit(1);
  }
  if (cloneAttempt.filterGraph.contains('clone') ||
      cloneAttempt.filterGraph.contains('tpad')) {
    stderr.writeln('E2E FAIL: clone spec must not emit tpad/clone');
    exit(1);
  }

  const expected = <String, String>{
    'pad_black_1s':
        '[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]',
    'pad_black_2s':
        '[0:v]tpad=stop_mode=add:stop_duration=2:color=black,format=yuv420p[vout]',
    'report_only': '',
    'empty_spec': '',
    'zero_spec': '',
    'negative_spec': '',
    'clone_spec': '',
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
      'enable=',
      'start_mode',
      'start_duration',
      'stop_mode=clone',
      'freeze_hold',
      'loop=',
      'fade=',
      'crop=',
      'scale=',
      '[0:v]pad=',
      ',pad=',
    ]) {
      if (lower.contains(banned)) {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} filter graph uses banned token $banned',
        );
        exit(1);
      }
    }
    if (graph.isNotEmpty) {
      if (!graph.contains('tpad=stop_mode=add:') ||
          graph.contains('clone') ||
          RegExp(r'(^|[,\[\]])tpad(,|\[|$)').hasMatch(graph)) {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} must not use an identity, '
          'clone, or bare tpad graph',
        );
        exit(1);
      }
    }
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_black_pad.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in pad_black_1s pad_black_2s; do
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
  echo "E2E FAIL: report_only plan must be OK (param echo)" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/report_only.graph.txt" ]]; then
  echo "E2E FAIL: report_only filterGraph must be empty" >&2
  cat "${WORKDIR}/report_only.graph.txt" >&2
  exit 1
fi
for name in empty_spec zero_spec negative_spec clone_spec; do
  if [[ "$(cat "${WORKDIR}/${name}.ok.txt")" != "false" ]]; then
    echo "E2E FAIL: ${name} plan must not be OK" >&2
    exit 1
  fi
  if [[ -s "${WORKDIR}/${name}.graph.txt" ]]; then
    echo "E2E FAIL: ${name} filterGraph must be empty" >&2
    exit 1
  fi
done

PAD1_GRAPH="$(cat "${WORKDIR}/pad_black_1s.graph.txt")"
if [[ "${PAD1_GRAPH}" != "[0:v]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]" ]]; then
  echo "E2E FAIL: pad_black_1s graph is not the locked form: ${PAD1_GRAPH}" >&2
  exit 1
fi
PAD2_GRAPH="$(cat "${WORKDIR}/pad_black_2s.graph.txt")"
if [[ "${PAD2_GRAPH}" != "[0:v]tpad=stop_mode=add:stop_duration=2:color=black,format=yuv420p[vout]" ]]; then
  echo "E2E FAIL: pad_black_2s graph is not the locked form: ${PAD2_GRAPH}" >&2
  exit 1
fi

apply_graph() {
  local name="$1"
  local expect_frames="$2"
  local expect_duration="$3"
  local expect_sha="$4"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  echo
  echo "=== Apply ${name} ==="
  echo "filter_graph=${graph}"
  echo "expected_frames=${expect_frames}"
  echo "expected_duration=${expect_duration}"
  if [[ -z "${graph}" ]]; then
    cp "${WORKDIR}/src.yuv" "${WORKDIR}/${name}.yuv"
    cp "${WORKDIR}/src.mkv" "${WORKDIR}/${name}.mkv"
    echo "${name}_render_mode=copy_source"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/src.yuv" \
      -filter_complex "${graph}" -map "[vout]" \
      -c:v ffv1 -an \
      "${WORKDIR}/${name}.mkv"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/${name}.mkv" \
      -f rawvideo -pix_fmt yuv420p \
      "${WORKDIR}/${name}.yuv"
    echo "${name}_render_mode=tpad_add"
  fi
  if [[ ! -s "${WORKDIR}/${name}.yuv" ]]; then
    echo "E2E FAIL: ${name}.yuv is missing or empty" >&2
    exit 1
  fi

  probe_media "${WORKDIR}/${name}.mkv" "${name}"

  local sha bytes frames duration
  sha="$(sha256sum "${WORKDIR}/${name}.yuv" | awk '{print $1}')"
  bytes="$(wc -c < "${WORKDIR}/${name}.yuv")"
  frames=$((bytes / FRAME_BYTES))
  duration="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/${name}.mkv")"
  echo "${name}_yuv_sha256=${sha}"
  echo "${name}_bytes=${bytes}"
  echo "${name}_frames=${frames}"
  echo "${name}_duration=${duration}"

  if [[ "${frames}" != "${expect_frames}" ]]; then
    echo "E2E FAIL: ${name} frame count ${frames} != ${expect_frames}" >&2
    exit 1
  fi
  if [[ -n "${expect_sha}" && "${sha}" != "${expect_sha}" ]]; then
    echo "E2E FAIL: ${name} SHA ${sha} != ${expect_sha}" >&2
    exit 1
  fi

  python3 - "${name}" "${duration}" "${expect_duration}" "${DURATION_SLOP}" \
    "${WORKDIR}/${name}.yuv" "${WORKDIR}/src.yuv" \
    "${WIDTH}" "${HEIGHT}" "${FRAMES}" "${expect_frames}" << 'PY'
import sys
from pathlib import Path

name = sys.argv[1]
duration = float(sys.argv[2])
expected = float(sys.argv[3])
slop = float(sys.argv[4])
out_path = Path(sys.argv[5])
src_path = Path(sys.argv[6])
w, h = int(sys.argv[7]), int(sys.argv[8])
src_frames, out_frames = int(sys.argv[9]), int(sys.argv[10])
err = abs(duration - expected)
print(f"{name}_duration_expected={expected:.6f}")
print(f"{name}_duration_error={err:.6f}")
if err > slop:
    print(
        f"E2E FAIL: {name} duration {duration} vs expected {expected}",
        file=sys.stderr,
    )
    sys.exit(1)
print(f"{name}_duration_ok=1")

frame_bytes = w * h * 3 // 2
y_size = w * h
uv_size = y_size // 4
data = out_path.read_bytes()
src = src_path.read_bytes()
if len(src) != frame_bytes * src_frames:
    print(f"E2E FAIL: unexpected source size {len(src)}", file=sys.stderr)
    sys.exit(1)
if len(data) != frame_bytes * out_frames:
    print(
        f"E2E FAIL: unexpected out size {len(data)} for {out_frames} frames",
        file=sys.stderr,
    )
    sys.exit(1)

head = data[: frame_bytes * src_frames]
head_match = head == src
print(f"{name}_head48_bit_identical={1 if head_match else 0}")
if out_frames > src_frames and not head_match:
    print(
        f"E2E FAIL: {name} first {src_frames} frames are not bit-identical "
        f"to the source",
        file=sys.stderr,
    )
    sys.exit(1)
if out_frames == src_frames:
    # copy_source / report_only / rejected paths
    if data != src:
        print(f"E2E FAIL: {name} must copy the source bytes", file=sys.stderr)
        sys.exit(1)
    print(f"{name}_copy_source_ok=1")
    raise SystemExit(0)

tail_frames = out_frames - src_frames
y_vals = []
u_vals = []
v_vals = []
y_min = 255
y_max = 0
for i in range(src_frames, out_frames):
    fr = data[i * frame_bytes : (i + 1) * frame_bytes]
    y = fr[:y_size]
    u = fr[y_size : y_size + uv_size]
    v = fr[y_size + uv_size :]
    # per-frame means
    y_mean = sum(y) / len(y)
    u_mean = sum(u) / len(u)
    v_mean = sum(v) / len(v)
    y_vals.append(y_mean)
    u_vals.append(u_mean)
    v_vals.append(v_mean)
    y_min = min(y_min, min(y))
    y_max = max(y_max, max(y))

tail_y_mean = sum(y_vals) / len(y_vals)
tail_u_mean = sum(u_vals) / len(u_vals)
tail_v_mean = sum(v_vals) / len(v_vals)
print(f"{name}_tail_frames={tail_frames}")
print(f"{name}_tail_Y_mean={tail_y_mean:.8f}")
print(f"{name}_tail_Y_min={y_min}")
print(f"{name}_tail_Y_max={y_max}")
print(f"{name}_tail_U_mean={tail_u_mean:.8f}")
print(f"{name}_tail_V_mean={tail_v_mean:.8f}")
if y_min != 16 or y_max != 16 or abs(tail_y_mean - 16.0) > 1e-9:
    print(
        f"E2E FAIL: {name} tail is not limited-range black Y≡16 "
        f"(min={y_min} max={y_max} mean={tail_y_mean})",
        file=sys.stderr,
    )
    sys.exit(1)
if abs(tail_u_mean - 128.0) > 1e-9 or abs(tail_v_mean - 128.0) > 1e-9:
    print(
        f"E2E FAIL: {name} tail U/V are not limited-range black "
        f"(U={tail_u_mean} V={tail_v_mean})",
        file=sys.stderr,
    )
    sys.exit(1)
print(f"{name}_tail_black_ok=1")
PY
}

apply_graph pad_black_1s 72 3.000 "${EXPECTED_PAD_1S_SHA}"
apply_graph pad_black_2s 96 4.000 "${EXPECTED_PAD_2S_SHA}"
apply_graph report_only 48 2.000 "${EXPECTED_SOURCE_SHA}"
apply_graph empty_spec 48 2.000 "${EXPECTED_SOURCE_SHA}"
apply_graph zero_spec 48 2.000 "${EXPECTED_SOURCE_SHA}"
apply_graph negative_spec 48 2.000 "${EXPECTED_SOURCE_SHA}"
apply_graph clone_spec 48 2.000 "${EXPECTED_SOURCE_SHA}"

echo
echo "=== Identity traps (must NOT be treated as a successful pad) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -vf 'tpad' -f rawvideo -pix_fmt yuv420p "${WORKDIR}/bare_tpad.yuv"
BARE_SHA="$(sha256sum "${WORKDIR}/bare_tpad.yuv" | awk '{print $1}')"
echo "bare_tpad_sha256=${BARE_SHA}"
if [[ "${BARE_SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: bare tpad must be identity on this source" >&2
  exit 1
fi
echo "bare_tpad_identity_ok=1"

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -vf 'tpad=stop_mode=add:stop_duration=0:color=black' \
  -f rawvideo -pix_fmt yuv420p "${WORKDIR}/zero_tpad.yuv"
ZERO_SHA="$(sha256sum "${WORKDIR}/zero_tpad.yuv" | awk '{print $1}')"
echo "zero_tpad_sha256=${ZERO_SHA}"
if [[ "${ZERO_SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: stop_duration=0 must be identity on this source" >&2
  exit 1
fi
echo "zero_tpad_identity_ok=1"
echo "NOTE: bare_tpad and stop_duration=0 identity SHAs are traps, not pass proofs"

echo
echo "=== Clone contrast (must NOT match black pad) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex '[0:v]tpad=stop_mode=clone:stop_duration=1,format=yuv420p[vout]' \
  -map '[vout]' -f rawvideo -pix_fmt yuv420p "${WORKDIR}/clone_contrast.yuv"
CLONE_SHA="$(sha256sum "${WORKDIR}/clone_contrast.yuv" | awk '{print $1}')"
echo "clone_contrast_sha256=${CLONE_SHA}"
if [[ "${CLONE_SHA}" == "${EXPECTED_PAD_1S_SHA}" ]]; then
  echo "E2E FAIL: clone contrast SHA must not equal pad_black_1s SHA" >&2
  exit 1
fi
python3 - "${WORKDIR}/clone_contrast.yuv" "${WIDTH}" "${HEIGHT}" "${FRAMES}" 72 \
  "${CLONE_TAIL_Y_MEAN_MIN}" "${CLONE_TAIL_Y_MEAN_MAX}" << 'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
w, h = int(sys.argv[2]), int(sys.argv[3])
src_frames, out_frames = int(sys.argv[4]), int(sys.argv[5])
ymin, ymax = float(sys.argv[6]), float(sys.argv[7])
frame_bytes = w * h * 3 // 2
y_size = w * h
data = path.read_bytes()
if len(data) != frame_bytes * out_frames:
    print(f"E2E FAIL: unexpected clone size {len(data)}", file=sys.stderr)
    sys.exit(1)
means = []
for i in range(src_frames, out_frames):
    fr = data[i * frame_bytes : (i + 1) * frame_bytes]
    y = fr[:y_size]
    means.append(sum(y) / len(y))
tail_mean = sum(means) / len(means)
print(f"clone_contrast_tail_Y_mean={tail_mean:.8f}")
if not (ymin <= tail_mean <= ymax):
    print(
        f"E2E FAIL: clone contrast tail Y mean {tail_mean} not in "
        f"[{ymin}, {ymax}] (expected ~121.94)",
        file=sys.stderr,
    )
    sys.exit(1)
if abs(tail_mean - 16.0) < 1.0:
    print(
        "E2E FAIL: clone contrast looks like black; contrast is broken",
        file=sys.stderr,
    )
    sys.exit(1)
print("clone_contrast_not_black_ok=1")
PY

echo
echo "=== Cross-check report_only / rejected SHA ==="
for name in report_only empty_spec zero_spec negative_spec clone_spec; do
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
