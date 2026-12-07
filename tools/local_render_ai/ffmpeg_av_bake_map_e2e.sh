#!/usr/bin/env bash
# Increment 37.04 — A/V dual bake -map honesty + coverage notes on the
# real FfmpegRenderExecutor encode / executePlan paths.
#
# Verifies:
#   - video-only / audio-only / dual bake hang -map [vout] / [aout]
#   - ExportPreset.isAudioOnly ignores valid video bake with
#     audioOnlyIgnoredVideoFilterComplex coverage note; illegal video
#     still fails first
#   - missing audio track + audio bake ⇒ EXPORT_BAKE_AUDIO_TRACK_MISSING
#   - default video chain raw SHA lock
#     c33f94baa191b72f514840df4a5f6353ab2fa0e8ccc53c4f0584ebd6e301ee44
#     (72 frames / 160x90 / 3.000 s); domain order + colorhold gbrp sandwich
#   - official stereo board WAV
#     e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187
#     → dynaudnorm_mild then apad_1s WAV
#     76e454f29b2d593e828cdba0d4f37dda57348893246fbb9160a8ec3d948244ed
#   - H.264 with vs without bake differ (measured on this host)
#
# Exclusive workdir: STUDIO_P37_AV_BAKE_MAP_E2E_DIR
# Do NOT share the default /tmp prefix with STUDIO_P37_FFMPEG_BAKE_APPLY_E2E_DIR.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P37_AV_BAKE_MAP_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P37_AV_BAKE_MAP_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P37_AV_BAKE_MAP_E2E_DIR}/e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p37_av_bake_map_e2e.XXXXXX)"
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
echo "STUDIO_P37_AV_BAKE_MAP_E2E_DIR=${STUDIO_P37_AV_BAKE_MAP_E2E_DIR:-}"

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
EXPECTED_BOARD_SHA="e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187"
EXPECTED_AUDIO_BAKE_SHA="76e454f29b2d593e828cdba0d4f37dda57348893246fbb9160a8ec3d948244ed"
# Independently measured on this host with /usr/bin/ffmpeg 7.1.5 via
# FfmpegRenderExecutor (do not invent; re-probe if encode settings change).
EXPECTED_H264_NONE_SHA="2df4ea62e77d31a99b0f847b6dd88be8372773a336beebab841c16f8f00b1549"
EXPECTED_H264_MILD_SHA="57360519d0f2d956de41ac40e5bae57982eec7e1053f7095c0f0bfe3ef95ae94"
EXPECTED_H264_CHAIN_SHA="79465ad8fbe619980229c8ec3c3a68b37e14912cd117a324847373b3500af95f"
EXPECTED_H264_DUAL_SHA="b907884353f5d4a7d68810afeae33b12c9b64b2a62af5c9f49998fce1e68f333"

MILD_GRAPH='[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]'
DEFAULT_GRAPH='[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[fb0];[fb0]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[fb1];[fb1]crop=160:90:80:45,format=yuv420p[d2_v1];[d2_v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]'
AUDIO_GRAPH='[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]'

echo
echo "=== Synthesize ${WIDTH}x${HEIGHT} ${FPS} fps ${DURATION_S}s plate ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "testsrc2=size=${WIDTH}x${HEIGHT}:rate=${FPS}:duration=${DURATION_S},format=yuv420p" \
  -frames:v "${FRAMES}" -f rawvideo -pix_fmt yuv420p \
  "${WORKDIR}/src.yuv"
SRC_SHA="$(sha256sum "${WORKDIR}/src.yuv" | awk '{print $1}')"
echo "source_raw_sha256=${SRC_SHA}"
if [[ "${SRC_SHA}" != "${EXPECTED_SOURCE_SHA}" ]]; then
  echo "E2E FAIL: source plate SHA mismatch got=${SRC_SHA}" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f rawvideo -pix_fmt yuv420p -s "${WIDTH}x${HEIGHT}" -r "${FPS}" \
  -i "${WORKDIR}/src.yuv" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=${DURATION_S}" \
  -c:v ffv1 -c:a pcm_s16le -shortest \
  "${WORKDIR}/src.mkv"

echo
echo "=== Default video chain raw lock (geometry + SHA) ==="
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
if [[ "${DEFAULT_SHA}" != "${EXPECTED_DEFAULT_RAW_SHA}" ]]; then
  echo "E2E FAIL: default-chain raw SHA mismatch got=${DEFAULT_SHA}" >&2
  exit 1
fi
if [[ "${DEFAULT_BYTES}" != "1555200" ]]; then
  echo "E2E FAIL: default-chain byte size mismatch got=${DEFAULT_BYTES}" >&2
  exit 1
fi

echo
echo "=== Official stereo board + mild→apad_1s WAV locks ==="
"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -f lavfi -i "sine=frequency=440:sample_rate=48000:duration=3,volume=-12dB" \
  -f lavfi -i "sine=frequency=880:sample_rate=48000:duration=3,volume=-12dB" \
  -filter_complex "[0:a][1:a]join=inputs=2:channel_layout=stereo" \
  -c:a pcm_s16le "${WORKDIR}/board.wav"
BOARD_SHA="$(sha256sum "${WORKDIR}/board.wav" | awk '{print $1}')"
echo "board_wav_sha256=${BOARD_SHA}"
if [[ "${BOARD_SHA}" != "${EXPECTED_BOARD_SHA}" ]]; then
  echo "E2E FAIL: board WAV SHA mismatch got=${BOARD_SHA}" >&2
  exit 1
fi

"${FFMPEG_BIN}" -y -hide_banner -loglevel error \
  -i "${WORKDIR}/board.wav" \
  -filter_complex "${AUDIO_GRAPH}" -map '[aout]' \
  -c:a pcm_s16le "${WORKDIR}/audio_bake.wav"
AUDIO_BAKE_SHA="$(sha256sum "${WORKDIR}/audio_bake.wav" | awk '{print $1}')"
echo "audio_bake_wav_sha256=${AUDIO_BAKE_SHA}"
if [[ "${AUDIO_BAKE_SHA}" != "${EXPECTED_AUDIO_BAKE_SHA}" ]]; then
  echo "E2E FAIL: audio bake WAV SHA mismatch got=${AUDIO_BAKE_SHA}" >&2
  exit 1
fi
AUDIO_DUR="$("${FFPROBE_BIN}" -v error -show_entries format=duration -of default=nw=1:nk=1 "${WORKDIR}/audio_bake.wav")"
AUDIO_RATE="$("${FFPROBE_BIN}" -v error -select_streams a:0 -show_entries stream=sample_rate -of default=nw=1:nk=1 "${WORKDIR}/audio_bake.wav")"
AUDIO_CH="$("${FFPROBE_BIN}" -v error -select_streams a:0 -show_entries stream=channels -of default=nw=1:nk=1 "${WORKDIR}/audio_bake.wav")"
AUDIO_TS="$("${FFPROBE_BIN}" -v error -select_streams a:0 -show_entries stream=duration_ts -of default=nw=1:nk=1 "${WORKDIR}/audio_bake.wav")"
echo "audio_bake_duration=${AUDIO_DUR} sample_rate=${AUDIO_RATE} channels=${AUDIO_CH} duration_ts=${AUDIO_TS}"
if [[ "${AUDIO_DUR}" != "4.000000" || "${AUDIO_RATE}" != "48000" || "${AUDIO_CH}" != "2" || "${AUDIO_TS}" != "192000" ]]; then
  echo "E2E FAIL: audio bake geometry mismatch" >&2
  exit 1
fi

echo
echo "=== Drive FfmpegRenderExecutor dual-map harness ==="
cat > "${WORKDIR}/run_av_bake_map.dart" << 'DART'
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
const audioGraph =
    '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:'
    'coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];'
    '[a1]apad=pad_dur=1[aout]';

Future<String> shaOf(String path) async =>
    sha256.convert(await File(path).readAsBytes()).toString();

Future<Map<String, dynamic>> probe(String path) async {
  final result = await Process.run('/usr/bin/ffprobe', [
    '-v',
    'error',
    '-count_frames',
    '-show_streams',
    '-show_format',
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
  ExportPreset preset = ExportPreset.h264,
  String video = '',
  String audio = '',
  int durationUs = 2000000,
  bool hasAudio = true,
}) {
  return RenderExecutionRequest(
    jobId: jobId,
    preset: preset,
    outputPath: output,
    inputs: [
      RenderInputClip(
        path: source,
        timelineStartUs: 0,
        durationUs: durationUs,
        hasVideo: true,
        hasAudio: hasAudio,
      ),
    ],
    fingerprint: 'e2e-av-$jobId',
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
    stderr.writeln('usage: run_av_bake_map.dart <src.mkv> <out-dir>');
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
  final dual = await executor.execute(
    req(
      jobId: 'dual',
      source: source,
      output: '$outDir/dual.mp4',
      video: defaultGraph,
      audio: audioGraph,
    ),
  );
  final audioOnly = await executor.execute(
    req(
      jobId: 'ao',
      source: source,
      output: '$outDir/ao.m4a',
      preset: ExportPreset.audioOnly,
      video: mildGraph,
      audio: audioGraph,
    ),
  );

  final noneSha = await shaOf(none.outputPath);
  final mildSha = await shaOf(mild.outputPath);
  final chainSha = await shaOf(chain.outputPath);
  final dualSha = await shaOf(dual.outputPath);

  stdout.writeln('h264_none_sha256=$noneSha');
  stdout.writeln('h264_mild_sha256=$mildSha');
  stdout.writeln('h264_chain_sha256=$chainSha');
  stdout.writeln('h264_dual_sha256=$dualSha');
  stdout.writeln('note_mild=${mild.encoderNote}');
  stdout.writeln('note_dual=${dual.encoderNote}');
  stdout.writeln('note_ao=${audioOnly.encoderNote}');

  if (noneSha == mildSha || noneSha == chainSha || noneSha == dualSha) {
    stderr.writeln('E2E FAIL: H.264 with bake matched bake-less');
    exit(1);
  }
  if (mildSha == chainSha) {
    stderr.writeln('E2E FAIL: mild and default-chain H.264 matched');
    exit(1);
  }

  if (!mild.encoderNote!.contains('mappedVideoTerminalVout') ||
      !mild.encoderNote!.contains('mappedPassthroughAudio')) {
    stderr.writeln('E2E FAIL: mild coverage notes missing: ${mild.encoderNote}');
    exit(1);
  }
  if (!dual.encoderNote!.contains('mappedVideoTerminalVout') ||
      !dual.encoderNote!.contains('mappedAudioTerminalAout')) {
    stderr.writeln('E2E FAIL: dual coverage notes missing: ${dual.encoderNote}');
    exit(1);
  }
  if (!audioOnly.encoderNote!
          .contains(exportBakeApplyAudioOnlyIgnoredVideoNote) ||
      !audioOnly.encoderNote!.contains('mappedAudioTerminalAout') ||
      audioOnly.encoderNote!.contains('mappedVideoTerminalVout')) {
    stderr.writeln(
      'E2E FAIL: audioOnly coverage notes wrong: ${audioOnly.encoderNote}',
    );
    exit(1);
  }

  final chainProbe = await probe(chain.outputPath);
  final vstream = (chainProbe['streams'] as List)
      .cast<Map>()
      .firstWhere((s) => s['codec_type'] == 'video');
  final width = vstream['width'];
  final height = vstream['height'];
  final frames = int.parse('${vstream['nb_read_frames']}');
  final duration =
      double.parse('${(chainProbe['format'] as Map)['duration']}');
  if (width != 160 || height != 90 || frames != 72) {
    stderr.writeln(
      'E2E FAIL: chain geometry got ${width}x${height} frames=$frames',
    );
    exit(1);
  }
  if ((duration - 3.0).abs() > 0.25) {
    stderr.writeln('E2E FAIL: chain duration=$duration');
    exit(1);
  }

  // Illegal video under audioOnly must still fail first.
  try {
    await executor.execute(
      req(
        jobId: 'ao-illegal',
        source: source,
        output: '$outDir/ao-illegal.m4a',
        preset: ExportPreset.audioOnly,
        video:
            '[0:v]tpad=stop_mode=clone:stop_duration=1,format=yuv420p[vout]',
        audio: audioGraph,
      ),
    );
    stderr.writeln('E2E FAIL: expected invalidExportBakeSpec for ao-illegal');
    exit(1);
  } on RenderExecutionException catch (e) {
    if (e.code != 'invalidExportBakeSpec') {
      stderr.writeln('E2E FAIL: ao-illegal code=${e.code}');
      exit(1);
    }
  }

  // Audio bake without audio track must fail closed.
  try {
    await executor.execute(
      req(
        jobId: 'noaudio',
        source: source,
        output: '$outDir/noaudio.mp4',
        audio: audioGraph,
        hasAudio: false,
      ),
    );
    stderr.writeln('E2E FAIL: expected EXPORT_BAKE_AUDIO_TRACK_MISSING');
    exit(1);
  } on RenderExecutionException catch (e) {
    if (e.code != 'EXPORT_BAKE_AUDIO_TRACK_MISSING') {
      stderr.writeln('E2E FAIL: noaudio code=${e.code}');
      exit(1);
    }
  }

  // Insufficient terminal (ap_out+dn_out style) rejected by contract.
  try {
    await executor.execute(
      req(
        jobId: 'apdn',
        source: source,
        output: '$outDir/apdn.mp4',
        audio:
            '[0:a]anull[dn_out];[dn_out]anull[ap_out]',
      ),
    );
    stderr.writeln('E2E FAIL: expected insufficientExportBakeSpec for apdn');
    exit(1);
  } on RenderExecutionException catch (e) {
    if (e.code != 'insufficientExportBakeSpec') {
      stderr.writeln('E2E FAIL: apdn code=${e.code}');
      exit(1);
    }
  }

  stdout.writeln('executor_av_bake_map_ok=true');
}
DART

(cd "${ROOT}" && dart run --packages=.dart_tool/package_config.json \
  "${WORKDIR}/run_av_bake_map.dart" "${WORKDIR}/src.mkv" "${WORKDIR}/out") \
  | tee "${WORKDIR}/harness.log"

H264_NONE="$(grep '^h264_none_sha256=' "${WORKDIR}/harness.log" | cut -d= -f2)"
H264_MILD="$(grep '^h264_mild_sha256=' "${WORKDIR}/harness.log" | cut -d= -f2)"
H264_CHAIN="$(grep '^h264_chain_sha256=' "${WORKDIR}/harness.log" | cut -d= -f2)"
H264_DUAL="$(grep '^h264_dual_sha256=' "${WORKDIR}/harness.log" | cut -d= -f2)"

echo "measured_h264_none=${H264_NONE}"
echo "measured_h264_mild=${H264_MILD}"
echo "measured_h264_chain=${H264_CHAIN}"
echo "measured_h264_dual=${H264_DUAL}"

if [[ "${H264_NONE}" != "${EXPECTED_H264_NONE_SHA}" ]]; then
  echo "E2E FAIL: H.264 none SHA mismatch got=${H264_NONE} want=${EXPECTED_H264_NONE_SHA}" >&2
  exit 1
fi
if [[ "${H264_MILD}" != "${EXPECTED_H264_MILD_SHA}" ]]; then
  echo "E2E FAIL: H.264 mild SHA mismatch got=${H264_MILD} want=${EXPECTED_H264_MILD_SHA}" >&2
  exit 1
fi
if [[ "${H264_CHAIN}" != "${EXPECTED_H264_CHAIN_SHA}" ]]; then
  echo "E2E FAIL: H.264 chain SHA mismatch got=${H264_CHAIN} want=${EXPECTED_H264_CHAIN_SHA}" >&2
  exit 1
fi
if [[ "${H264_DUAL}" != "${EXPECTED_H264_DUAL_SHA}" ]]; then
  echo "E2E FAIL: H.264 dual SHA mismatch got=${H264_DUAL} want=${EXPECTED_H264_DUAL_SHA}" >&2
  exit 1
fi

if ! grep -q 'executor_av_bake_map_ok=true' "${WORKDIR}/harness.log"; then
  echo "E2E FAIL: harness did not report ok" >&2
  exit 1
fi

echo
echo "E2E OK: Phase 37.04 A/V bake map honesty"
echo "locked_default_raw_sha=${EXPECTED_DEFAULT_RAW_SHA}"
echo "locked_board_wav_sha=${EXPECTED_BOARD_SHA}"
echo "locked_audio_bake_wav_sha=${EXPECTED_AUDIO_BAKE_SHA}"
echo "locked_h264_none_sha=${EXPECTED_H264_NONE_SHA}"
echo "locked_h264_mild_sha=${EXPECTED_H264_MILD_SHA}"
echo "locked_h264_chain_sha=${EXPECTED_H264_CHAIN_SHA}"
echo "locked_h264_dual_sha=${EXPECTED_H264_DUAL_SHA}"
