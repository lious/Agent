#!/usr/bin/env bash
# Phase 38.02 — homogeneous multi-input bake apply + inhomogeneous reject.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
if [[ -n "${STUDIO_P38_MULTI_INPUT_BAKE_E2E_DIR:-}" ]]; then
  mkdir -p "${STUDIO_P38_MULTI_INPUT_BAKE_E2E_DIR}"
  WORKDIR="$(mktemp -d "${STUDIO_P38_MULTI_INPUT_BAKE_E2E_DIR%/}/e2e.XXXXXX")"
else
  WORKDIR="$(mktemp -d /tmp/studio_p38_multi_input_bake_e2e.XXXXXX)"
fi
trap 'rm -rf "${WORKDIR}"' EXIT

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"
FFMPEG_BIN="/usr/bin/ffmpeg"
FFPROBE_BIN="/usr/bin/ffprobe"
echo "Using $($FFMPEG_BIN -version | head -1)"
echo "workdir=${WORKDIR}"
echo "STUDIO_P38_MULTI_INPUT_BAKE_E2E_DIR=${STUDIO_P38_MULTI_INPUT_BAKE_E2E_DIR:-}"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  (cd "${ROOT}" && dart pub get)
fi

"$FFMPEG_BIN" -y -hide_banner -loglevel error \
  -f lavfi -i smptebars=s=320x180:d=1 -f lavfi -i sine=f=440:d=1 \
  -pix_fmt yuv420p -c:v libx264 -c:a aac -ar 48000 -ac 2 -shortest \
  "${WORKDIR}/a.mp4"
"$FFMPEG_BIN" -y -hide_banner -loglevel error \
  -f lavfi -i smptehdbars=s=320x180:d=1 -f lavfi -i sine=f=660:d=1 \
  -pix_fmt yuv420p -c:v libx264 -c:a aac -ar 48000 -ac 2 -shortest \
  "${WORKDIR}/b.mp4"
"$FFMPEG_BIN" -y -hide_banner -loglevel error \
  -f lavfi -i smptebars=s=640x360:d=1 -f lavfi -i sine=f=440:d=1 \
  -pix_fmt yuv420p -c:v libx264 -c:a aac -ar 48000 -ac 2 -shortest \
  "${WORKDIR}/big.mp4"

cat > "${WORKDIR}/run_multi_input_bake.dart" << 'DART'
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';

Future<String> shaOf(String path) async =>
    sha256.convert(await File(path).readAsBytes()).toString();

Future<void> main(List<String> args) async {
  if (args.length != 3) {
    stderr.writeln('usage: run_multi_input_bake.dart <work> <ffmpeg> <ffprobe>');
    exit(1);
  }
  final work = args[0];
  final ffmpeg = args[1];
  final ffprobe = args[2];
  final outDir = Directory('$work/out')..createSync(recursive: true);
  final executor = FfmpegRenderExecutor(
    outputDirectory: outDir.path,
    ffmpeg: ffmpeg,
    ffprobe: ffprobe,
  );
  const mild =
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]';
  final a = '$work/a.mp4';
  final b = '$work/b.mp4';
  final big = '$work/big.mp4';
  List<RenderInputClip> dual(String p0, String p1) => [
        RenderInputClip(
          path: p0,
          timelineStartUs: 0,
          durationUs: 1000000,
          hasVideo: true,
          hasAudio: true,
        ),
        RenderInputClip(
          path: p1,
          timelineStartUs: 1000000,
          durationUs: 1000000,
          hasVideo: true,
          hasAudio: true,
        ),
      ];
  RenderExecutionRequest req({
    required String id,
    required String output,
    required List<RenderInputClip> inputs,
    String video = '',
  }) =>
      RenderExecutionRequest(
        jobId: id,
        preset: ExportPreset.h264,
        outputPath: output,
        inputs: inputs,
        fingerprint: 'p38-$id',
        range: InterchangeRange(
          start: InterchangeTime.zero,
          end: InterchangeTime.rational(2000000, 1000000),
        ),
        videoFilterComplex: video,
      );

  final none = await executor.execute(
    req(id: 'none', output: '${outDir.path}/none.mp4', inputs: dual(a, b)),
  );
  final mildOut = await executor.execute(
    req(
      id: 'mild',
      output: '${outDir.path}/mild.mp4',
      inputs: dual(a, b),
      video: mild,
    ),
  );
  final noneSha = await shaOf(none.outputPath);
  final mildSha = await shaOf(mildOut.outputPath);
  if (noneSha == mildSha) {
    stderr.writeln('E2E FAIL: homogeneous bake did not change H.264 bytes');
    exit(2);
  }
  stdout.writeln('h264_none_sha256=$noneSha');
  stdout.writeln('h264_mild_sha256=$mildSha');
  stdout.writeln('note_mild=${mildOut.encoderNote}');

  var rejected = false;
  try {
    await executor.execute(
      req(
        id: 'mis',
        output: '${outDir.path}/mis.mp4',
        inputs: dual(a, big),
        video: mild,
      ),
    );
  } on RenderExecutionException catch (e) {
    rejected = e.code == 'EXPORT_BAKE_MULTI_INPUT_INHOMOGENEOUS';
    stdout.writeln('mismatch_code=${e.code}');
  }
  if (!rejected) {
    stderr.writeln('E2E FAIL: mismatched geometry must be rejected');
    exit(3);
  }
  if (File('${outDir.path}/mis.mp4').existsSync()) {
    stderr.writeln('E2E FAIL: partial mismatch output must be cleaned');
    exit(4);
  }
  stdout.writeln('executor_multi_input_bake_ok=true');
}
DART

(cd "${ROOT}" && dart run --packages=.dart_tool/package_config.json \
  "${WORKDIR}/run_multi_input_bake.dart" "${WORKDIR}" "${FFMPEG_BIN}" "${FFPROBE_BIN}")

echo "E2E OK: Phase 38 multi-input bake homogeneity"
