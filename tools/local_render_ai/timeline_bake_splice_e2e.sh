#!/usr/bin/env bash
# Increment 37.03 — timeline filtergraph splice of Phase 36 finisher
# bake pads. Compiles TimelineFiltergraphRequest with/without bake,
# asserts single [vout]/[aout], fingerprint divergence, colorhold
# sandwich integrity, and illegal-graph refusal. Optionally applies
# the spliced video graph with FFmpeg 7.1.5 against a 320x180 plate.
# The compiler itself never launches FFmpeg.
# Honor STUDIO_P37_TIMELINE_BAKE_E2E_DIR when set.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P37_TIMELINE_BAKE_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P37_TIMELINE_BAKE_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P37_TIMELINE_BAKE_E2E_DIR%/}/studio_p37_timeline_bake_e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p37_timeline_bake_e2e.XXXXXX)"
fi

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe sha256sum; do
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
HEIGHT=180
FPS=24
DURATION=2
FRAMES=48

echo
echo "=== Compile timeline ± bake graphs ==="
cat > "${WORKDIR}/compile_timeline_bake.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_media_cache/studio_media_cache.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_timeline_bake.dart <output-dir>');
    exit(2);
  }
  final outDir = args.single;
  const compiler = TimelineFiltergraphCompiler();
  const lockedRed =
      '[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]';
  const lockedBlue =
      '[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]';
  const lockedAudio =
      '[0:a]dynaudnorm=f=10:g=3:p=0.5[x];[x]apad=pad_dur=1[aout]';

  TimelineFiltergraphRequest req({
    String video = '',
    String audio = '',
  }) =>
      TimelineFiltergraphRequest(
        outputPath: '$outDir/out.mp4',
        clips: const [
          TimelineClipSpec(
            id: 'solo',
            path: 'INPUT_PLACEHOLDER',
            durationUs: 2000000,
          ),
        ],
        videoFilterComplex: video,
        audioFilterComplex: audio,
      );

  final none = compiler.compile(req());
  final red = compiler.compile(req(video: lockedRed));
  final blue = compiler.compile(req(video: lockedBlue));
  final both = compiler.compile(req(video: lockedRed, audio: lockedAudio));

  String? illegalCode;
  try {
    compiler.compile(
      req(video: '[0:v]tpad=stop_mode=clone:stop_duration=1[vout]'),
    );
  } on TimelineFiltergraphException catch (e) {
    illegalCode = e.code;
  }

  String? insufficientCode;
  try {
    compiler.compile(req(video: '[0:v]format=yuv420p[vtmp]'));
  } on TimelineFiltergraphException catch (e) {
    insufficientCode = e.code;
  }

  final report = <String, Object?>{
    'noneFilterComplex': none.filterComplex,
    'noneFingerprint': none.fingerprintCanonicalJson,
    'redFilterComplex': red.filterComplex,
    'redFingerprint': red.fingerprintCanonicalJson,
    'blueFilterComplex': blue.filterComplex,
    'blueFingerprint': blue.fingerprintCanonicalJson,
    'bothFilterComplex': both.filterComplex,
    'bothMaps': [
      for (var i = 0; i < both.argv.length; i++)
        if (both.argv[i] == '-map' && i + 1 < both.argv.length) both.argv[i + 1],
    ],
    'illegalCode': illegalCode,
    'insufficientCode': insufficientCode,
    'redHasSandwich': red.filterComplex.contains(
      'format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]',
    ),
    'redMapsVout': red.argv.contains('[vout]'),
    'noneMapsV0': none.argv.contains('[v0]'),
  };
  File('$outDir/report.json').writeAsStringSync(jsonEncode(report));
  stdout.writeln('compiled ok');
}
DART

dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/compile_timeline_bake.dart" "${WORKDIR}"

REPORT_JSON="${WORKDIR}/report.json"
python3 - "$REPORT_JSON" <<'PY'
import json, sys
from pathlib import Path
report = json.loads(Path(sys.argv[1]).read_text())
assert report["noneMapsV0"] is True, report
assert "[vout]" not in report["noneFilterComplex"], report["noneFilterComplex"]
assert report["redMapsVout"] is True, report
assert report["redHasSandwich"] is True, report
assert report["redFingerprint"] != report["noneFingerprint"], "fingerprint must diverge with bake"
assert report["redFingerprint"] != report["blueFingerprint"], "different bake must diverge"
assert report["illegalCode"] == "invalidExportBakeSpec", report
assert report["insufficientCode"] == "insufficientExportBakeSpec", report
assert "[vout]" in report["bothFilterComplex"]
assert "[aout]" in report["bothFilterComplex"]
assert report["bothMaps"] == ["[vout]", "[aout]"], report["bothMaps"]
assert "ebv" not in report["noneFilterComplex"]
print("compiler assertions OK")
print("none_fp_prefix=", report["noneFingerprint"][:120])
print("red_fp_prefix=", report["redFingerprint"][:120])
PY

echo
echo "=== Apply spliced colorhold_red graph with FFmpeg ==="
SRC_YUV="${WORKDIR}/src.yuv"
SRC_MKV="${WORKDIR}/src.mkv"
OUT_YUV="${WORKDIR}/out_red.yuv"

"${FFMPEG_BIN}" -hide_banner -y -f lavfi \
  -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${FPS}:duration=${DURATION}" \
  -f rawvideo -pix_fmt yuv420p "${SRC_YUV}" >/dev/null 2>&1

"${FFMPEG_BIN}" -hide_banner -y -f rawvideo -pix_fmt yuv420p \
  -s "${WIDTH}x${HEIGHT}" -r "${FPS}" -i "${SRC_YUV}" \
  -c:v ffv1 -an "${SRC_MKV}" >/dev/null 2>&1

SPLICED='[0:v]trim=start=0.000000:duration=2.000000,setpts=PTS-STARTPTS,fps=24,format=yuv420p[v0];[v0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]'

"${FFMPEG_BIN}" -hide_banner -y -i "${SRC_MKV}" \
  -filter_complex "${SPLICED}" -map "[vout]" \
  -f rawvideo -pix_fmt yuv420p "${OUT_YUV}" >/dev/null 2>&1

SRC_SHA="$(sha256sum "${SRC_YUV}" | awk '{print $1}')"
OUT_SHA="$(sha256sum "${OUT_YUV}" | awk '{print $1}')"
SRC_BYTES="$(wc -c < "${SRC_YUV}" | tr -d ' ')"
OUT_BYTES="$(wc -c < "${OUT_YUV}" | tr -d ' ')"
echo "src_sha=${SRC_SHA}"
echo "out_sha=${OUT_SHA}"
echo "src_bytes=${SRC_BYTES}"
echo "out_bytes=${OUT_BYTES}"

if [[ "${SRC_SHA}" == "${OUT_SHA}" ]]; then
  echo "E2E FAIL: spliced colorhold output SHA matched source" >&2
  exit 1
fi
if [[ "${OUT_BYTES}" != "${SRC_BYTES}" ]]; then
  echo "E2E FAIL: expected same raw byte count after colorhold-only splice" >&2
  exit 1
fi

OUT_MKV="${WORKDIR}/out_red.mkv"
"${FFMPEG_BIN}" -hide_banner -y -f rawvideo -pix_fmt yuv420p \
  -s "${WIDTH}x${HEIGHT}" -r "${FPS}" -i "${OUT_YUV}" \
  -c:v ffv1 -an "${OUT_MKV}" >/dev/null 2>&1
FRAMES_OUT="$("${FFPROBE_BIN}" -v error -count_frames -select_streams v:0 \
  -show_entries stream=nb_read_frames -of csv=p=0 "${OUT_MKV}")"
echo "frames_out=${FRAMES_OUT}"
if [[ "${FRAMES_OUT}" != "${FRAMES}" ]]; then
  echo "E2E FAIL: expected ${FRAMES} frames, got ${FRAMES_OUT}" >&2
  exit 1
fi

echo "E2E OK"
