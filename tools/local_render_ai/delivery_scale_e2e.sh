#!/usr/bin/env bash
# Synthesize a 2.000 s 24 fps 320x180 progressive testsrc2 plate (48
# frames), run the Increment 33.02 DeliveryScalePlanner, apply planned
# `scale` + `setsar=1` graphs with real FFmpeg 7.1.5, and verify:
#   - after scale_640x360 the plate is 640x360 / 24 fps / 48 frames /
#     2.000 s, pixel SHA 7bf11c94…, SAR 1:1
#   - after scale_1920x1080 the plate is 1920x1080 / 48 frames /
#     2.000 s, pixel SHA 90dbac55…
#   - report_only / empty / odd specs never render a "scaled" master;
#     they copy the source (320x180 / 48 frames, source SHA)
#   - lanczos / bilinear / bicubic 2x boards have the locked distinct
#     SHAs and are not interchangeable
#   - the same 640x360 target via crop or pad is not treated as a pass
#   - scale=320:180 (any common flags) and a bare scale are identity
#     on this source and are never used as the apply or report_only
#     graph
# Intermediate files use raw yuv420p plus lossless ffv1 in Matroska
# so x264 psychovisual effects cannot pollute the metrics.
# The planner itself is never asked to launch FFmpeg; this script
# applies already-compiled graphs. Temporary files are cleaned up
# on exit.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_delivery_scale_e2e.XXXXXX)"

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
EXPECTED_SOURCE_SHA="0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f"
EXPECTED_LANCZOS_640_SHA="7bf11c94ba22dd09cbb687665e829bd08438c888e81aaeb169e692f2d6a5ddb4"
EXPECTED_BILINEAR_640_SHA="45f2280eb46af0a06025203de564ff8b04f019af6891eb197fcb70db5b26c097"
EXPECTED_BICUBIC_640_SHA="c27c8a69d0b829418946ef11f524c617b208b7009185d2caf6857d27263f16b9"
EXPECTED_LANCZOS_1920_SHA="90dbac557ba3b848aec459afe392df3bad1e13b7b8d5d01469f5630e74087fe4"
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
echo "=== Compile delivery scale plans (caller-declared only) ==="
cat > "${WORKDIR}/compile_delivery_scale.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_delivery_scale.dart OUT_DIR');
    exit(1);
  }
  final outDir = Directory(args.first);
  const planner = DeliveryScalePlanner();

  void writePlan(String name, DeliveryScalePlan plan) {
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
                'flags': applied.flags?.id,
                'fromPresetDefaults': applied.fromPresetDefaults,
                'sourceWidth': applied.sourceWidth,
                'sourceHeight': applied.sourceHeight,
                'targetWidth': applied.targetWidth,
                'targetHeight': applied.targetHeight,
                'outputWidth': applied.outputWidth,
                'outputHeight': applied.outputHeight,
                'scaleFilter': applied.scaleFilter,
              },
        'filterGraph': plan.filterGraph,
      }),
    );
    stdout.writeln(
      'plan $name ok=${plan.ok} issues=${plan.issues.length} '
      'graph_chars=${plan.filterGraph.length} '
      'target=${applied == null ? "none" : "${applied.targetWidth}x${applied.targetHeight}"}',
    );
  }

  DeliveryScaleRequest req({
    required String presetId,
    num? targetWidth,
    num? targetHeight,
    String? flags,
  }) {
    return DeliveryScaleRequest(
      width: 320,
      height: 180,
      fps: 24,
      durationMs: 2000,
      presetId: presetId,
      targetWidth: targetWidth,
      targetHeight: targetHeight,
      flags: flags,
    );
  }

  writePlan(
    'scale_640x360',
    planner.plan(req(presetId: 'scale_640x360')),
  );
  writePlan(
    'scale_1920x1080',
    planner.plan(req(presetId: 'scale_1920x1080')),
  );
  writePlan(
    'flags_bilinear',
    planner.plan(
      req(
        presetId: 'scale_640x360',
        targetWidth: 640,
        targetHeight: 360,
        flags: 'bilinear',
      ),
    ),
  );
  writePlan(
    'flags_bicubic',
    planner.plan(
      req(
        presetId: 'scale_640x360',
        targetWidth: 640,
        targetHeight: 360,
        flags: 'bicubic',
      ),
    ),
  );
  writePlan(
    'report_only',
    planner.plan(
      req(presetId: 'report_only', targetWidth: 640, targetHeight: 360),
    ),
  );

  final empty = planner.plan(req(presetId: 'report_only'));
  writePlan('empty_spec', empty);
  if (empty.ok || empty.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: missing scale spec must not produce an OK graph',
    );
    exit(1);
  }
  if (empty.insufficientScaleIssue == null) {
    stderr.writeln(
      'E2E FAIL: empty spec must return insufficientScaleSpec',
    );
    exit(1);
  }

  final odd = planner.plan(
    req(presetId: 'scale_1920x1080', targetWidth: 1921, targetHeight: 1080),
  );
  writePlan('odd_spec', odd);
  if (odd.ok || odd.filterGraph.isNotEmpty) {
    stderr.writeln(
      'E2E FAIL: odd scale spec must not produce an OK graph',
    );
    exit(1);
  }
  if (odd.invalidScaleIssue == null) {
    stderr.writeln('E2E FAIL: odd spec must return invalidScaleSpec');
    exit(1);
  }
  if (odd.filterGraph.contains('scale')) {
    stderr.writeln('E2E FAIL: odd spec must not emit scale');
    exit(1);
  }

  const expected = <String, String>{
    'scale_640x360':
        '[0:v]scale=640:360:flags=lanczos,setsar=1,format=yuv420p[vout]',
    'scale_1920x1080':
        '[0:v]scale=1920:1080:flags=lanczos,setsar=1,format=yuv420p[vout]',
    'flags_bilinear':
        '[0:v]scale=640:360:flags=bilinear,setsar=1,format=yuv420p[vout]',
    'flags_bicubic':
        '[0:v]scale=640:360:flags=bicubic,setsar=1,format=yuv420p[vout]',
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
      'force_original_aspect_ratio',
      'enable=',
      'fps=',
      'setpts',
      'zoompan',
      'crop=',
      'pad=',
      'letterbox_crop',
      'fillborders',
      'delogo',
    ]) {
      if (lower.contains(banned)) {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} filter graph uses banned token $banned',
        );
        exit(1);
      }
    }
    if (graph.isNotEmpty) {
      if (!graph.contains('flags=')) {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} must write flags=',
        );
        exit(1);
      }
      if (graph.contains('scale=320:180') || graph == '[0:v]scale[vout]') {
        stderr.writeln(
          'E2E FAIL: plan ${entry.key} must not use an identity scale graph',
        );
        exit(1);
      }
    }
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_delivery_scale.dart" \
  "${WORKDIR}") | tee "${WORKDIR}/compile.log"

for name in scale_640x360 scale_1920x1080 flags_bilinear flags_bicubic; do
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
    echo "${name}_render_mode=scale"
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

apply_graph "scale_640x360" 640 360
apply_graph "scale_1920x1080" 1920 1080
apply_graph "flags_bilinear" 640 360
apply_graph "flags_bicubic" 640 360
apply_graph "report_only" 320 180
apply_graph "empty_spec" 320 180
apply_graph "odd_spec" 320 180

python3 - "$WORKDIR" "$EXPECTED_SOURCE_SHA" "$EXPECTED_LANCZOS_640_SHA" \
  "$EXPECTED_BILINEAR_640_SHA" "$EXPECTED_BICUBIC_640_SHA" \
  "$EXPECTED_LANCZOS_1920_SHA" << 'PYSHA'
import hashlib
import sys
from pathlib import Path

workdir = Path(sys.argv[1])
source_sha, lanczos640, bilinear640, bicubic640, lanczos1920 = sys.argv[2:7]
expected = {
    "scale_640x360": (lanczos640, 640, 360, "1:1"),
    "scale_1920x1080": (lanczos1920, 1920, 1080, "1:1"),
    "flags_bilinear": (bilinear640, 640, 360, "1:1"),
    "flags_bicubic": (bicubic640, 640, 360, "1:1"),
    "report_only": (source_sha, 320, 180, None),
    "empty_spec": (source_sha, 320, 180, None),
    "odd_spec": (source_sha, 320, 180, None),
}
shas = {}
for name, (want_sha, want_w, want_h, want_sar) in expected.items():
    raw = (workdir / f"{name}.yuv").read_bytes()
    got = hashlib.sha256(raw).hexdigest()
    shas[name] = got
    if got != want_sha:
        print(f"E2E FAIL: {name} SHA {got} != {want_sha}", file=sys.stderr)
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
    if want_sar is not None and field("sample_aspect_ratio") not in {want_sar, "1/1"}:
        print(f"E2E FAIL: {name} SAR {field('sample_aspect_ratio')} != {want_sar}", file=sys.stderr)
        sys.exit(1)
    if want_sar is not None and field("display_aspect_ratio") not in {"16:9", "16/9"}:
        print(f"E2E FAIL: {name} DAR {field('display_aspect_ratio')} != 16:9", file=sys.stderr)
        sys.exit(1)

if len({shas["scale_640x360"], shas["flags_bilinear"], shas["flags_bicubic"]}) != 3:
    print("E2E FAIL: lanczos/bilinear/bicubic 2x SHAs must be distinct", file=sys.stderr)
    sys.exit(1)
if shas["report_only"] != source_sha or shas["empty_spec"] != source_sha or shas["odd_spec"] != source_sha:
    print("E2E FAIL: copy_source cases must keep the source SHA", file=sys.stderr)
    sys.exit(1)
if shas["scale_640x360"] == source_sha:
    print("E2E FAIL: scale_640x360 must not be identity with the source", file=sys.stderr)
    sys.exit(1)
print("sha_and_sar_ok=1")
print(f"lanczos_640_sha={shas['scale_640x360']}")
print(f"bilinear_640_sha={shas['flags_bilinear']}")
print(f"bicubic_640_sha={shas['flags_bicubic']}")
print(f"lanczos_1920_sha={shas['scale_1920x1080']}")
PYSHA

echo
echo "=== Identity controls (must match source; never used as apply proof) ==="
for graph_name in identity_same_size identity_bare; do
  if [[ "${graph_name}" == "identity_same_size" ]]; then
    ident_graph="[0:v]scale=320:180:flags=lanczos,format=yuv420p[vout]"
  else
    ident_graph="[0:v]scale,format=yuv420p[vout]"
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
for name in scale_640x360 scale_1920x1080 report_only empty_spec odd_spec; do
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  if [[ "${graph}" == "[0:v]scale=320:180:flags=lanczos,format=yuv420p[vout]" || \
        "${graph}" == "[0:v]scale[vout]" || \
        "${graph}" == "[0:v]scale,format=yuv420p[vout]" || \
        "${graph}" == "scale" || \
        "${graph}" == "[0:v]scale=320:180:flags=lanczos,setsar=1,format=yuv420p[vout]" ]]; then
    echo "E2E FAIL: ${name} must not use an identity scale graph: ${graph}" >&2
    exit 1
  fi
done

echo
echo "=== setsar does not change pixel SHA, but output SAR is 1:1 ==="
# Tag the source as SAR 10:11, then apply the locked 2x lanczos graph.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -vf "setsar=10/11" -c:v ffv1 -an "${WORKDIR}/src_sar1011.mkv"
SRC_SAR="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=sample_aspect_ratio -of default=nk=1:nw=1 "${WORKDIR}/src_sar1011.mkv")"
echo "source_tagged_sar=${SRC_SAR}"
LANCZOS_GRAPH="$(cat "${WORKDIR}/scale_640x360.graph.txt")"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/src_sar1011.mkv" \
  -filter_complex "${LANCZOS_GRAPH}" -map "[vout]" \
  -frames:v "${FRAMES}" -c:v ffv1 -an "${WORKDIR}/scale_640x360_from_sar1011.mkv"
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/scale_640x360_from_sar1011.mkv" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/scale_640x360_from_sar1011.yuv"
SAR1011_SHA="$(sha256sum "${WORKDIR}/scale_640x360_from_sar1011.yuv" | awk '{print $1}')"
SAR1011_OUT_SAR="$("${FFPROBE_BIN}" -v error -select_streams v:0 -show_entries stream=sample_aspect_ratio -of default=nk=1:nw=1 "${WORKDIR}/scale_640x360_from_sar1011.mkv")"
echo "scale_640x360_from_sar1011_sha256=${SAR1011_SHA}"
echo "scale_640x360_from_sar1011_sar=${SAR1011_OUT_SAR}"
if [[ "${SAR1011_SHA}" != "${EXPECTED_LANCZOS_640_SHA}" ]]; then
  echo "E2E FAIL: setsar must not change the 2x lanczos pixel SHA" >&2
  exit 1
fi
if [[ "${SAR1011_OUT_SAR}" != "1:1" && "${SAR1011_OUT_SAR}" != "1/1" ]]; then
  echo "E2E FAIL: output SAR after setsar=1 must be 1:1, got ${SAR1011_OUT_SAR}" >&2
  exit 1
fi

# Pixel SHA without setsar on a 1:1 source should still match.
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "[0:v]scale=640:360:flags=lanczos,format=yuv420p[vout]" -map "[vout]" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/scale_640x360_no_setsar.yuv"
NO_SETSAR_SHA="$(sha256sum "${WORKDIR}/scale_640x360_no_setsar.yuv" | awk '{print $1}')"
echo "scale_640x360_no_setsar_sha256=${NO_SETSAR_SHA}"
if [[ "${NO_SETSAR_SHA}" != "${EXPECTED_LANCZOS_640_SHA}" ]]; then
  echo "E2E FAIL: appending setsar=1 must not change the 2x lanczos pixel SHA" >&2
  exit 1
fi

echo
echo "=== Contrast: crop or pad to the same target must not count as a pass ==="
set +e
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "[0:v]crop=640:360,format=yuv420p[vout]" -map "[vout]" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/contrast_crop.yuv"
CROP_STATUS=$?
set -e
if [[ "${CROP_STATUS}" -eq 0 && -s "${WORKDIR}/contrast_crop.yuv" ]]; then
  CROP_SHA="$(sha256sum "${WORKDIR}/contrast_crop.yuv" | awk '{print $1}')"
  echo "contrast_crop_sha256=${CROP_SHA}"
  if [[ "${CROP_SHA}" == "${EXPECTED_LANCZOS_640_SHA}" ]]; then
    echo "E2E FAIL: crop to 640x360 must not be accepted as the scale pass" >&2
    exit 1
  fi
else
  echo "contrast_crop_status=failed_as_expected"
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "[0:v]pad=640:360:(ow-iw)/2:(oh-ih)/2,format=yuv420p[vout]" -map "[vout]" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/contrast_pad.yuv"
PAD_SHA="$(sha256sum "${WORKDIR}/contrast_pad.yuv" | awk '{print $1}')"
echo "contrast_pad_sha256=${PAD_SHA}"
if [[ "${PAD_SHA}" == "${EXPECTED_LANCZOS_640_SHA}" ]]; then
  echo "E2E FAIL: pad to 640x360 must not be accepted as the scale pass" >&2
  exit 1
fi
if [[ "${PAD_SHA}" == "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: pad contrast produced an unexpected identity SHA" >&2
  exit 1
fi
# Planned graphs themselves must not be crop/pad substitutes.
for name in scale_640x360 scale_1920x1080 flags_bilinear flags_bicubic; do
  graph="$(cat "${WORKDIR}/${name}.graph.txt")"
  if echo "${graph}" | grep -Eq 'crop=|pad='; then
    echo "E2E FAIL: ${name} graph uses crop/pad: ${graph}" >&2
    exit 1
  fi
done
echo "contrast_crop_pad_not_pass=1"

echo
echo "E2E OK"
