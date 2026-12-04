#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 progressive testsrc2 plate (48
# frames), run the Increment 34.02 DeliveryCropPlanner, apply planned
# `crop=W:H:X:Y` graphs with real FFmpeg 7.1.5, and verify:
#   - after crop_160x90 the plate is 160x90 / 24 fps / 48 frames /
#     2.000 s, pixel SHA a4f33bfe… (1036800 bytes); the apply graph
#     is the locked crop=160:90:80:45 form (not crop=160:90)
#   - after crop_160x90_topleft the pixel SHA is 8bf42a57… and is
#     distinct from the centered crop
#   - report_only / empty / odd specs never render a "cropped"
#     master; they copy the source (320x180 / 48 frames, source SHA)
#   - a bare crop and same-size crop=320:180 are identity on this
#     source and are never used as the apply or report_only graph
#   - local crop=161:91 silently becomes 160x90 and may share the
#     centered SHA; the planner rejects odds and that SHA is not
#     treated as proof of an odd-sized output
#   - scale=160:90:flags=lanczos,setsar=1,format=yuv420p SHA
#     89e529b4… is not equal to the centered crop and is not a pass
#   - oversized crop=640:360 fails filter init (exit -22) and is
#     not a pass
# Intermediate files use raw yuv420p plus lossless ffv1 in Matroska
# so x264 psychovisual effects cannot pollute the metrics.
# The planner itself is never asked to launch FFmpeg; this script
# applies already-compiled graphs. Temporary files are cleaned up
# on exit. Prefer STUDIO_P34_DELIVERY_CROP_E2E_DIR when set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P34_DELIVERY_CROP_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P34_DELIVERY_CROP_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P34_DELIVERY_CROP_E2E_DIR}/e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p34_delivery_crop_e2e.XXXXXX)"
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
CROP_W=160
CROP_H=90
CROP_FRAME_BYTES=$((CROP_W * CROP_H * 3 / 2))
EXPECTED_SOURCE_SHA="0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f"
EXPECTED_CENTER_SHA="a4f33bfe03eff75131df9ea5f05b11784db55c48b120111f6f275bead4d3a4e1"
EXPECTED_TOPLEFT_SHA="8bf42a57fee1d394fe0f78fd27a1a638360a3214a85bf517eb42cb9e149dd3d9"
EXPECTED_SCALE_CONTRAST_SHA="89e529b458abb23672628a8363904715fdb95044b65133257936c4fa8c026f80"
EXPECTED_CENTER_BYTES=1036800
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
    -show_entries stream=width,height,r_frame_rate,nb_read_frames,codec_name,pix_fmt,sample_aspect_ratio,display_aspect_ratio \
    -show_entries format=duration \
    -of default=nw=1 "${path}" | tee "${WORKDIR}/${name}.probe.txt"
}

echo
echo "=== Source container probe (lossless ffv1) ==="
probe_media "${WORKDIR}/src.mkv" "source"

echo
echo "=== Compile delivery crop plans (caller-declared only) ==="
cat > "${WORKDIR}/compile_delivery_crop.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_crop.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryCropPlanner();

  void writePlan(String name, DeliveryCropPlan plan) {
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
                'targetWidth': applied.targetWidth,
                'targetHeight': applied.targetHeight,
                'x': applied.x,
                'y': applied.y,
                'outputWidth': applied.outputWidth,
                'outputHeight': applied.outputHeight,
                'cropFilter': applied.cropFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'target=${applied == null ? "none" : "${applied.targetWidth}x${applied.targetHeight}@${applied.x},${applied.y}"}',
    );
  }

  DeliveryCropRequest req({
    required String presetId,
    num? targetWidth,
    num? targetHeight,
    num? x,
    num? y,
  }) {
    return DeliveryCropRequest(
      width: 320,
      height: 180,
      fps: 24,
      durationMs: 2000,
      presetId: presetId,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      x: x,
      y: y,
    );
  }

  writePlan(
    'crop_160x90',
    planner.plan(req(presetId: 'crop_160x90')),
  );
  writePlan(
    'crop_160x90_topleft',
    planner.plan(req(presetId: 'crop_160x90_topleft')),
  );
  writePlan(
    'report_only',
    planner.plan(
      req(presetId: 'report_only', targetWidth: 160, targetHeight: 90),
    ),
  );

  final empty = planner.plan(req(presetId: 'report_only'));
  writePlan('empty_spec', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: missing crop spec must not produce an OK graph',
    );
    exit(1);
  }
  if (empty.insufficientCropIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientCropSpec',
    );
    exit(1);
  }

  final odd = planner.plan(
    req(presetId: 'crop_160x90', targetWidth: 161, targetHeight: 91),
  );
  writePlan('odd_spec', odd);
  if (odd.ok || odd.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: odd crop spec must not produce an OK graph',
    );
    exit(1);
  }
  if (odd.invalidCropIssue == null) {
    stderr.writeln('E2E FAIL: odd spec must return invalidCropSpec');
    exit(1);
  }
  if (odd.filterGraph.contains('crop')) {
    stderr.writeln('E2E FAIL: odd spec must not emit crop');
    exit(1);
  }

  const expected = <String, String>{
    'crop_160x90':
        '[0:v]crop=160:90:80:45,format=yuv420p[vout]',
    'crop_160x90_topleft':
        '[0:v]crop=160:90:0:0,format=yuv420p[vout]',
    'report_only': '',
    'empty_spec': '',
    'odd_spec': '',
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
      'keep_aspect',
      'enable=',
      'fps=',
      'setpts',
      'zoompan',
      'scale=',
      'pad=',
      'setsar',
      'letterbox_crop',
      'social_fit',
      'fillborders',
      'delogo',
      'iw',
      'ih',
      '(in_w-out_w)/2',
      '(in_h-out_h)/2',
    ]) {
      if (lower.contains(banned)) {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} filter graph uses banned token $banned',
        );
        exit(1);
      }
    }
    if (graph.isNotEmpty) {
      if (graph.contains('crop=160:90,') ||
          graph == '[0:v]crop=160:90,format=yuv420p[vout]' ||
          graph.contains('crop=320:180') ||
          graph == '[0:v]crop[vout]') {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} must not use an identity or origin-omitted crop graph',
        );
        exit(1);
      }
    }
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_crop.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in crop_160x90 crop_160x90_topleft; do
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
  echo "E2E FAIL: report_only plan must be OK (target echo)" >&2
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
if [[ "$(cat "${WORKDIR}/odd_spec.ok.txt")" != "false" ]]; then
  echo "E2E FAIL: odd_spec plan must not be OK" >&2
  exit 1
fi
if [[ -s "${WORKDIR}/odd_spec.graph.txt" ]]; then
  echo "E2E FAIL: odd_spec filterGraph must be empty" >&2
  exit 1
fi

CENTER_GRAPH="$(cat "${WORKDIR}/crop_160x90.graph.txt")"
if [[ "${CENTER_GRAPH}" == "[0:v]crop=160:90,format=yuv420p[vout]" ]]; then
  echo "E2E FAIL: crop_160x90 must write the locked origin 80:45, not crop=160:90" >&2
  exit 1
fi
if [[ "${CENTER_GRAPH}" != "[0:v]crop=160:90:80:45,format=yuv420p[vout]" ]]; then
  echo "E2E FAIL: crop_160x90 graph is not the locked form: ${CENTER_GRAPH}" >&2
  exit 1
fi

apply_graph() {
  local name="$1"
  local expect_w="$2"
  local expect_h="$3"
  local graph
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  echo
  echo "=== Apply ${name} ==="
  echo "filter_graph=${graph}"
  if [[ -z "${graph}" ]]; then
    cp "${WORKDIR}/src.yuv" "${WORKDIR}/${name}.yuv"
    cp "${WORKDIR}/src.mkv" "${WORKDIR}/${name}.mkv"
    echo "${name}_render_mode=copy_source"
  else
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
      -i "${WORKDIR}/src.yuv" \
      -filter_complex "${graph}" -map "[vout]" \
      -frames:v "${FRAMES}" -c:v ffv1 -an \
      "${WORKDIR}/${name}.mkv"
    "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
      -i "${WORKDIR}/${name}.mkv" \
      -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
      "${WORKDIR}/${name}.yuv"
    echo "${name}_render_mode=crop"
  fi
  if [[ ! -s "${WORKDIR}/${name}.yuv" ]]; then
    echo "E2E FAIL: ${name}.yuv is missing or empty" >&2
    exit 1
  fi

  probe_media "${WORKDIR}/${name}.mkv" "${name}"
  local duration out_w out_h sar dar fps_text sha bytes frame_bytes frames
  duration="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  out_w="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=width -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  out_h="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=height -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  sar="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=sample_aspect_ratio -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  dar="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=display_aspect_ratio -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  fps_text="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=r_frame_rate -of default=nk=1:nw=1 "${WORKDIR}/${name}.mkv")"
  sha="$(sha256sum "${WORKDIR}/${name}.yuv" | awk '{print $1}')"
  bytes="$(wc -c < "${WORKDIR}/${name}.yuv")"
  frame_bytes=$((expect_w * expect_h * 3 / 2))
  frames=$((bytes / frame_bytes))
  echo "${name}_duration=${duration}"
  echo "${name}_size=${out_w}x${out_h}"
  echo "${name}_fps=${fps_text}"
  echo "${name}_frames=${frames}"
  echo "${name}_sar=${sar}"
  echo "${name}_dar=${dar}"
  echo "${name}_yuv_sha256=${sha}"
  echo "${name}_bytes=${bytes}"

  python3 - "${name}" "${duration}" "${DURATION_S}" "${DURATION_SLOP}" \
    "${out_w}" "${out_h}" "${expect_w}" "${expect_h}" \
    "${frames}" "${FRAMES}" "${fps_text}" "${FPS}" \
    "${sha}" << 'PYMETRICS'
import sys
name, duration_s, expect_dur, slop, out_w, out_h, expect_w, expect_h, frames, expect_frames, fps_text, expect_fps, sha = sys.argv[1:]
duration = float(duration_s)
expect_duration = float(expect_dur)
if abs(duration - expect_duration) > float(slop):
    print(f"E2E FAIL: {name} duration {duration} not within {slop}s of {expect_duration}", file=sys.stderr)
    sys.exit(1)
if out_w != expect_w or out_h != expect_h:
    print(f"E2E FAIL: {name} size {out_w}x{out_h} != {expect_w}x{expect_h}", file=sys.stderr)
    sys.exit(1)
if int(frames) != int(expect_frames):
    print(f"E2E FAIL: {name} frames {frames} != {expect_frames}", file=sys.stderr)
    sys.exit(1)
ok_fps = fps_text in {str(expect_fps), f"{expect_fps}/1", "24/1"}
if not ok_fps:
    print(f"E2E FAIL: {name} fps {fps_text} != {expect_fps}", file=sys.stderr)
    sys.exit(1)
print(f"{name}_metrics_ok=1")
print(f"{name}_sha256={sha}")
PYMETRICS
}

apply_graph "crop_160x90" 160 90
apply_graph "crop_160x90_topleft" 160 90
apply_graph "report_only" 320 180
apply_graph "empty_spec" 320 180
apply_graph "odd_spec" 320 180

python3 - "$WORKDIR" "$EXPECTED_SOURCE_SHA" "$EXPECTED_CENTER_SHA" \
  "$EXPECTED_TOPLEFT_SHA" "$EXPECTED_CENTER_BYTES" << 'PYSHA'
import hashlib
import sys
from pathlib import Path

workdir = Path(sys.argv[1])
source_sha, center_sha, topleft_sha, center_bytes = sys.argv[2:6]
expected = {
    "crop_160x90": (center_sha, 160, 90, int(center_bytes)),
    "crop_160x90_topleft": (topleft_sha, 160, 90, int(center_bytes)),
    "report_only": (source_sha, 320, 180, None),
    "empty_spec": (source_sha, 320, 180, None),
    "odd_spec": (source_sha, 320, 180, None),
}
shas = {}
for name, (want_sha, want_w, want_h, want_bytes) in expected.items():
    raw = (workdir / f"{name}.yuv").read_bytes()
    got = hashlib.sha256(raw).hexdigest()
    shas[name] = got
    if got != want_sha:
        print(f"E2E FAIL: {name} SHA {got} != {want_sha}", file=sys.stderr)
        sys.exit(1)
    if want_bytes is not None and len(raw) != want_bytes:
        print(f"E2E FAIL: {name} bytes {len(raw)} != {want_bytes}", file=sys.stderr)
        sys.exit(1)
    probe = (workdir / f"{name}.probe.txt").read_text()
    def field(key):
        for line in probe.splitlines():
            if line.startswith(key + "="):
                return line.split("=", 1)[1]
        return ""
    if field("width") != str(want_w) or field("height") != str(want_h):
        print(f"E2E FAIL: {name} probed size {field('width')}x{field('height')} != {want_w}x{want_h}", file=sys.stderr)
        sys.exit(1)

if shas["crop_160x90"] == shas["crop_160x90_topleft"]:
    print("E2E FAIL: centered and topleft crop SHAs must be distinct", file=sys.stderr)
    sys.exit(1)
if shas["report_only"] != source_sha or shas["empty_spec"] != source_sha or shas["odd_spec"] != source_sha:
    print("E2E FAIL: copy_source cases must keep the source SHA", file=sys.stderr)
    sys.exit(1)
if shas["crop_160x90"] == source_sha or shas["crop_160x90_topleft"] == source_sha:
    print("E2E FAIL: apply crops must not be identity with the source", file=sys.stderr)
    sys.exit(1)
print("sha_ok=1")
print(f"center_sha={shas['crop_160x90']}")
print(f"topleft_sha={shas['crop_160x90_topleft']}")
PYSHA

echo
echo "=== Identity controls (must match source; never used as apply proof) ==="
for graph_name in identity_same_size identity_bare; do
  if [[ "${graph_name}" == "identity_same_size" ]]; then
    ident_graph="[0:v]crop=320:180,format=yuv420p[vout]"
  else
    ident_graph="[0:v]crop,format=yuv420p[vout]"
  fi
  "${FFMPEG_BIN}" -y -hide_banner -loglevel error \
    -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
    -i "${WORKDIR}/src.yuv" \
    -filter_complex "${ident_graph}" -map "[vout]" \
    -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
    "${WORKDIR}/${graph_name}.yuv"
  ident_sha="$(sha256sum "${WORKDIR}/${graph_name}.yuv" | awk '{print $1}')"
  echo "${graph_name}_graph=${ident_graph}"
  echo "${graph_name}_sha256=${ident_sha}"
  if [[ "${ident_sha}" != "${EXPECTED_SOURCE_SHA}" ]]; then
    echo "E2E FAIL: ${graph_name} must be bit-level identity with the source" >&2
    exit 1
  fi
done
# Confirm planned apply / report graphs are not those identity graphs.
for name in crop_160x90 crop_160x90_topleft report_only empty_spec odd_spec; do
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  if [[ "${graph}" == "[0:v]crop=320:180,format=yuv420p[vout]" || \
        "${graph}" == "[0:v]crop=320:180:0:0,format=yuv420p[vout]" || \
        "${graph}" == "[0:v]crop[vout]" || \
        "${graph}" == "[0:v]crop,format=yuv420p[vout]" || \
        "${graph}" == "crop" ]]; then
    echo "E2E FAIL: ${name} must not use an identity crop graph: ${graph}" >&2
    exit 1
  fi
done
echo "identity_controls_ok=1"

echo
echo "=== Origin-omitted crop=160:90 is bit-identical to the locked center, but is not the apply graph ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "[0:v]crop=160:90,format=yuv420p[vout]" -map "[vout]" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/crop_160x90_no_origin.yuv"
NO_ORIGIN_SHA="$(sha256sum "${WORKDIR}/crop_160x90_no_origin.yuv" | awk '{print $1}')"
echo "crop_160x90_no_origin_sha256=${NO_ORIGIN_SHA}"
if [[ "${NO_ORIGIN_SHA}" != "${EXPECTED_CENTER_SHA}" ]]; then
  echo "E2E FAIL: crop=160:90 without origin should be bit-identical to the centered crop on this board" >&2
  exit 1
fi
if [[ "${CENTER_GRAPH}" == "[0:v]crop=160:90,format=yuv420p[vout]" ]]; then
  echo "E2E FAIL: apply graph must still write 80:45 even though crop=160:90 is bit-identical" >&2
  exit 1
fi

echo
echo "=== Odd-target field fact: crop=161:91 silently becomes 160x90 (not a pass) ==="
set +e
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "[0:v]crop=161:91,format=yuv420p[vout]" -map "[vout]" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/odd_field.yuv"
ODD_FIELD_STATUS=$?
set -e
if [[ "${ODD_FIELD_STATUS}" -eq 0 && -s "${WORKDIR}/odd_field.yuv" ]]; then
  ODD_FIELD_SHA="$(sha256sum "${WORKDIR}/odd_field.yuv" | awk '{print $1}')"
  ODD_FIELD_BYTES="$(wc -c < "${WORKDIR}/odd_field.yuv")"
  echo "odd_field_sha256=${ODD_FIELD_SHA}"
  echo "odd_field_bytes=${ODD_FIELD_BYTES}"
  echo "odd_field_note=local FFmpeg may shrink crop=161:91 to 160x90; not treated as odd output"
  if [[ "${ODD_FIELD_SHA}" == "${EXPECTED_CENTER_SHA}" ]]; then
    echo "odd_field_matches_centered_sha=1"
  fi
  # Probe the actual written size if we wrap it; raw yuv size of 1036800 means 160x90.
  if [[ "${ODD_FIELD_BYTES}" -eq "${EXPECTED_CENTER_BYTES}" ]]; then
    echo "odd_field_bytes_match_even_160x90=1"
  fi
else
  echo "odd_field_status=failed_or_empty"
fi
if [[ "$(cat "${WORKDIR}/odd_spec.ok.txt")" != "false" || -s "${WORKDIR}/odd_spec.graph.txt" ]]; then
  echo "E2E FAIL: planner must reject odd targets; do not treat the odd-field SHA as odd output" >&2
  exit 1
fi
# copy_source odd_spec must remain the source, not the silently-even SHA.
ODD_SPEC_SHA="$(sha256sum "${WORKDIR}/odd_spec.yuv" | awk '{print $1}')"
if [[ "${ODD_SPEC_SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: odd_spec must stay on the source, not a silently-even crop" >&2
  exit 1
fi
echo "odd_field_not_pass=1"

echo
echo "=== Contrast: scale to the same target must not count as a pass ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "[0:v]scale=160:90:flags=lanczos,setsar=1,format=yuv420p[vout]" -map "[vout]" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/contrast_scale.yuv"
SCALE_SHA="$(sha256sum "${WORKDIR}/contrast_scale.yuv" | awk '{print $1}')"
echo "contrast_scale_sha256=${SCALE_SHA}"
if [[ "${SCALE_SHA}" != "${EXPECTED_SCALE_CONTRAST_SHA}" ]]; then
  echo "E2E FAIL: unexpected scale contrast SHA: ${SCALE_SHA}" >&2
  exit 1
fi
if [[ "${SCALE_SHA}" == "${EXPECTED_CENTER_SHA}" ]]; then
  echo "E2E FAIL: scale to 160x90 must not be accepted as the centered crop pass" >&2
  exit 1
fi
if [[ "${SCALE_SHA}" == "${EXPECTED_TOPLEFT_SHA}" ]]; then
  echo "E2E FAIL: scale to 160x90 must not be accepted as the topleft crop pass" >&2
  exit 1
fi
for name in crop_160x90 crop_160x90_topleft; do
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  if echo "${graph}" | grep -Eq 'scale=|pad=|letterbox_crop|social_fit'; then
    echo "E2E FAIL: ${name} graph uses a scale/pad/letterbox/social_fit stand-in: ${graph}" >&2
    exit 1
  fi
done
echo "contrast_scale_not_pass=1"

echo
echo "=== Oversized crop=640:360 must fail as expected (not a pass) ==="
set +e
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "[0:v]crop=640:360,format=yuv420p[vout]" -map "[vout]" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/oversize.yuv"
OVERSIZE_STATUS=$?
set -e
echo "oversize_crop_status=${OVERSIZE_STATUS}"
if [[ "${OVERSIZE_STATUS}" -eq 0 ]]; then
  echo "E2E FAIL: oversized crop=640:360 was expected to fail filter init" >&2
  exit 1
fi
# FFmpeg reports exit 234 locally for this init failure (wrapped -22).
echo "oversize_crop_failed_as_expected=1"

echo
echo "E2E OK"
