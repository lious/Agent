#!/usr/bin/env bash
# Increment 37.02 — apply Phase 36 finisher-bake graphs on the real
# FfmpegRenderExecutor.encode path.
#
# Verifies:
#   - empty bake ⇒ no -filter_complex (bit-compatible with bake-less H.264)
#   - mild bake ⇒ different H.264 bytes than bake-less on the same preset
#   - default video chain (motion mild → colorhold_red → crop→black 1s)
#     matches Phase 36 geometry: 72 frames / 160x90 / 3.000 s; the locked
#     filter graph itself yields raw yuv420p SHA
#     c33f94baa191b72f514840df4a5f6353ab2fa0e8ccc53c4f0584ebd6e301ee44
#   - illegal graphs surface invalidExportBakeSpec /
#     insufficientExportBakeSpec and leave no stage output
#   - multi-input + bake fails explicitly (never silently drops bake)
#
# Exclusive workdir: STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR
# Planner/contract never launches FFmpeg; this script and the executor do.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR}/e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p37_ffmpeg_bake_apply_e2e.XXXXXX)"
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
echo "ffprobe_bin=${FFPROBE_BIN}"
echo "workdir=${WORKDIR}"
echo "STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR=${STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR:-}"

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
DURATION_S="2.000"
FRAMES=48
OUT_W=160
OUT_H=90
OUT_FRAMES=72
OUT_DURATION_S="3.000"
EXPECTED_SOURCE_SHA="0380538398ff91d8628e3fb1000622f1c0ff28f8ff654c680b87d1d60964284f"
EXPECTED_DEFAULT_RAW_SHA="c33f94baa191b72f514840df4a5f6353ab2fa0e8ccc53c4f0584ebd6e301ee44"
EXPECTED_MILD_RAW_SHA="a2ff394254bb56c4c9fa45f05848c194aae55bf8850e1a71cfcfa6a44ee41b42"
MILD_GRAPH='[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]'
DEFAULT_GRAPH='[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[fb0];[fb0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[fb1];[fb1]crop=160:90:80:45,format=yuv420p[d2_v1];[d2_v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]'

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} ${FPS} fps ${DURATION_S}s testsrc2 plate ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${FPS}:duration=${DURATION_S},format=yuv420p" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/src.yuv"
SRC_SHA="$(sha256sum "${WORKDIR}/src.yuv" | awk '{print $1}')"
echo "source_raw_sha256=${SRC_SHA}"
if [[ "${SRC_SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: source plate SHA mismatch" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=${DURATION_S}" \
  -c:v ffv1 -c:a pcm_s16le -shortest \
  "${WORKDIR}/src.mkv"

echo
echo "=== Lossless apply locked graphs (raw SHA locks) ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "${MILD_GRAPH}" -map '[vout]' \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/mild.yuv"
MILD_SHA="$(sha256sum "${WORKDIR}/mild.yuv" | awk '{print $1}')"
echo "mild_raw_sha256=${MILD_SHA}"
if [[ "${MILD_SHA}" != "${EXPECTED_MILD_RAW_SHA}" ]]; then
  echo "E2E FAIL: mild raw SHA mismatch" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -filter_complex "${DEFAULT_GRAPH}" -map '[vout]' \
  -frames:v "${OUT_FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/default.yuv"
DEFAULT_SHA="$(sha256sum "${WORKDIR}/default.yuv" | awk '{print $1}')"
DEFAULT_BYTES="$(wc -c < "${WORKDIR}/default.yuv" | tr -d ' ')"
echo "default_raw_sha256=${DEFAULT_SHA}"
echo "default_raw_bytes=${DEFAULT_BYTES}"
echo "default_frames=${OUT_FRAMES}"
echo "default_size=${OUT_W}x${OUT_H}"
if [[ "${DEFAULT_SHA}" != "${EXPECTED_DEFAULT_RAW_SHA}" ]]; then
  echo "E2E FAIL: default-chain raw SHA mismatch" >&2
  exit 1
fi
if [[ "${DEFAULT_BYTES}" != "1555200" ]]; then
  echo "E2E FAIL: default-chain byte size mismatch" >&2
  exit 1
fi

echo
echo "=== Drive FfmpegRenderExecutor via Dart harness ==="
cat > "${WORKDIR}/run_executor_bake.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';

const mildGraph =
    '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]';
const defaultGraph =
    '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[fb0];'
    '[fb0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[fb1];'
    '[fb1]crop=160:90:80:45,format=yuv420p[d2_v1];'
    '[d2_v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]';

Future<String> shaOf(String path) async =>
    sha256.convert(await File(path).readAsBytes()).toString();

Future<Map<String, dynamic>> probe(String path) async {
  final result = await Process.run('/usr/bin/ffprobe', [
    '-v',
    'error',
    '-count_frames',
    '-select_streams',
    'v:0',
    '-show_entries',
    'stream=width,height,nb_read_frames:format=duration',
    '-of',
    'json',
    path,
  ]);
  if (result.exitCode != 0) {
    stderr.writeln(result.stderr);
    exit(1);
  }
  return jsonDecode(result.stdout as String) as Map<String, dynamic>;
}

RenderExecutionRequest req({
  required String jobId,
  required String source,
  required String output,
  String video = '',
  String audio = '',
  int durationUs = 2000000,
  List<RenderInputClip>? inputs,
}) {
  return RenderExecutionRequest(
    jobId: jobId,
    preset: ExportPreset.h264,
    outputPath: output,
    inputs: inputs ??
        [
          RenderInputClip(
            path: source,
            timelineStartUs: 0,
            durationUs: durationUs,
            hasVideo: true,
            hasAudio: true,
          ),
        ],
    fingerprint: 'e2e-$jobId',
    range: InterchangeRange(
      start: InterchangeTime.zero,
      end: InterchangeTime.rational(durationUs, 1000000),
    ),
    videoFilterComplex: video,
    audioFilterComplex: audio,
  );
}

Future<void> main(List<String> args) async {
  if (args.length != 2) {
    stderr.writeln('usage: run_executor_bake.dart <src.mkv> <out-dir>');
    exit(2);
  }
  final source = args[0];
  final outDir = args[1];
  await Directory(outDir).create(recursive: true);
  final executor = FfmpegRenderExecutor(
    outputDirectory: outDir,
    ffmpeg: '/usr/bin/ffmpeg',
    ffprobe: '/usr/bin/ffprobe',
  );

  final none = await executor.execute(
    req(jobId: 'none', source: source, output: '$outDir/none.mp4'),
  );
  final empty = await executor.execute(
    req(
      jobId: 'empty',
      source: source,
      output: '$outDir/empty.mp4',
      video: '',
      audio: '  ',
    ),
  );
  final mild = await executor.execute(
    req(
      jobId: 'mild',
      source: source,
      output: '$outDir/mild.mp4',
      video: mildGraph,
    ),
  );
  final chain = await executor.execute(
    req(
      jobId: 'chain',
      source: source,
      output: '$outDir/chain.mp4',
      video: defaultGraph,
    ),
  );

  final noneSha = await shaOf(none.outputPath);
  final emptySha = await shaOf(empty.outputPath);
  final mildSha = await shaOf(mild.outputPath);
  final chainSha = await shaOf(chain.outputPath);

  if (noneSha != emptySha) {
    stderr.writeln('E2E FAIL: empty bake not bit-compatible with bake-less');
    exit(1);
  }
  if (noneSha == mildSha) {
    stderr.writeln('E2E FAIL: mild bake H.264 matched bake-less');
    exit(1);
  }
  if (noneSha == chainSha) {
    stderr.writeln('E2E FAIL: default-chain H.264 matched bake-less');
    exit(1);
  }

  final chainProbe = await probe(chain.outputPath);
  final stream = (chainProbe['streams'] as List).first as Map;
  final width = stream['width'];
  final height = stream['height'];
  final frames = int.parse('${stream['nb_read_frames']}');
  final duration = double.parse('${(chainProbe['format'] as Map)['duration']}');
  if (width != 160 || height != 90 || frames != 72) {
    stderr.writeln(
      'E2E FAIL: chain geometry got ${width}x${height} frames=$frames',
    );
    exit(1);
  }
  if ((duration - 3.0).abs() > 0.2) {
    stderr.writeln('E2E FAIL: chain duration=$duration');
    exit(1);
  }

  // Illegal graphs must fail with contract codes and leave no output.
  for (final case_ in <(String, String, String)>[
    (
      'clone',
      '[0:v]tpad=stop_mode=clone:stop_duration=1,format=yuv420p[vout]',
      'invalidExportBakeSpec',
    ),
    (
      'badpad',
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vtmp]',
      'insufficientExportBakeSpec',
    ),
  ]) {
    final out = '$outDir/${case_.$1}.mp4';
    try {
      await executor.execute(
        req(jobId: case_.$1, source: source, output: out, video: case_.$2),
      );
      stderr.writeln('E2E FAIL: expected ${case_.$3} for ${case_.$1}');
      exit(1);
    } on RenderExecutionException catch (e) {
      if (e.code != case_.$3) {
        stderr.writeln('E2E FAIL: ${case_.$1} code=${e.code} want ${case_.$3}');
        exit(1);
      }
    }
    if (await File(out).exists()) {
      stderr.writeln('E2E FAIL: partial output left for ${case_.$1}');
      exit(1);
    }
  }

  // Multi-input + bake must fail explicitly.
  try {
    await executor.execute(
      req(
        jobId: 'multi',
        source: source,
        output: '$outDir/multi.mp4',
        video: mildGraph,
        inputs: [
          RenderInputClip(
            path: source,
            timelineStartUs: 0,
            durationUs: 1000000,
            hasVideo: true,
            hasAudio: true,
          ),
          RenderInputClip(
            path: source,
            timelineStartUs: 1000000,
            sourceInUs: 1000000,
            durationUs: 1000000,
            hasVideo: true,
            hasAudio: true,
          ),
        ],
      ),
    );
    stderr.writeln('E2E FAIL: multi-input bake should have failed');
    exit(1);
  } on RenderExecutionException catch (e) {
    if (e.code != 'EXPORT_BAKE_MULTI_INPUT_UNSUPPORTED') {
      stderr.writeln('E2E FAIL: multi code=${e.code}');
      exit(1);
    }
  }

  stdout.writeln('executor_none_h264_sha256=$noneSha');
  stdout.writeln('executor_empty_h264_sha256=$emptySha');
  stdout.writeln('executor_mild_h264_sha256=$mildSha');
  stdout.writeln('executor_default_chain_h264_sha256=$chainSha');
  stdout.writeln('executor_default_chain_width=$width');
  stdout.writeln('executor_default_chain_height=$height');
  stdout.writeln('executor_default_chain_frames=$frames');
  stdout.writeln(
    'executor_default_chain_duration_s=${duration.toStringAsFixed(3)}',
  );
  stdout.writeln('executor_bake_apply_ok=1');
}
DART

dart run --packages="${PACKAGE_CONFIG}" "${WORKDIR}/run_executor_bake.dart" \
  "${WORKDIR}/src.mkv" "${WORKDIR}/executor_out"

echo
echo "E2E PASS: ffmpeg export bake apply (37.02)"
echo "locked_default_raw_sha256=${EXPECTED_DEFAULT_RAW_SHA}"
echo "locked_mild_raw_sha256=${EXPECTED_MILD_RAW_SHA}"
echo "locked_source_raw_sha256=${EXPECTED_SOURCE_SHA}"
