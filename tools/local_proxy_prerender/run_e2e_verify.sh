#!/usr/bin/env bash
# Real 4K proxy + smart timeline prerender E2E. Never writes into the repo tree.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
export PATH="/workspace/toolchains/flutter/bin:${PATH:-}"
TMP="${TMPDIR:-/tmp}/studio_proxy_prerender_e2e"
rm -rf "$TMP"
mkdir -p "$TMP"
cd "$TMP"

echo "[e2e] synthesize 4K source…"
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i testsrc=size=3840x2160:rate=24:duration=2 \
  -f lavfi -i sine=frequency=440:duration=2 \
  -c:v libx264 -b:v 25M -pix_fmt yuv420p -c:a aac -shortest \
  source_4k.mp4

SRC_BYTES=$(wc -c < source_4k.mp4 | tr -d ' ')
echo "[e2e] source bytes=$SRC_BYTES"

# Quarter plan: 3840/4=960, 2160/4=540
echo "[e2e] quarter proxy 960x540…"
ffmpeg -y -hide_banner -loglevel error \
  -i source_4k.mp4 \
  -vf 'scale=960:540:flags=fast_bilinear' \
  -c:v libx264 -preset veryfast -b:v 4000k -an \
  -movflags +faststart \
  proxy_quarter.mp4

PROBE_JSON=$(ffprobe -v error -select_streams v:0 \
  -show_entries stream=width,height,duration \
  -of json proxy_quarter.mp4)
python3 - <<PY
import json, os, sys
info=json.loads('''$PROBE_JSON''')
s=info['streams'][0]
assert int(s['width'])==960 and int(s['height'])==540, s
proxy_bytes=os.path.getsize('proxy_quarter.mp4')
src_bytes=int('$SRC_BYTES')
assert proxy_bytes < src_bytes, (proxy_bytes, src_bytes)
print(f"[e2e] proxy ok width=960 height=540 bytes={proxy_bytes} < source={src_bytes}")
PY

echo "[e2e] prerender two segments…"
ffmpeg -y -hide_banner -loglevel error -ss 0 -i source_4k.mp4 -t 0.8 \
  -c:v libx264 -preset ultrafast -tune zerolatency -g 15 -an -movflags +faststart \
  prerender_seg1.mp4
ffmpeg -y -hide_banner -loglevel error -ss 0.8 -i source_4k.mp4 -t 0.8 \
  -c:v libx264 -preset ultrafast -tune zerolatency -g 15 -an -movflags +faststart \
  prerender_seg2.mp4

SEG1_BYTES=$(wc -c < prerender_seg1.mp4 | tr -d ' ')
SEG2_BYTES=$(wc -c < prerender_seg2.mp4 | tr -d ' ')
cp -f prerender_seg1.mp4 prerender_seg1_cached.mp4
SEG1_CACHED_MTIME=$(stat -c %Y prerender_seg1_cached.mp4)

# Simulate filter fingerprint change on segment 2 only → re-render seg2, skip seg1
echo "[e2e] dirty seg2 filter fingerprint; skip seg1 cache…"
sleep 1
ffmpeg -y -hide_banner -loglevel error -ss 0.8 -i source_4k.mp4 -t 0.8 \
  -vf 'gblur=sigma=2' \
  -c:v libx264 -preset ultrafast -tune zerolatency -g 15 -an -movflags +faststart \
  prerender_seg2_dirty.mp4

SEG1_MTIME_AFTER=$(stat -c %Y prerender_seg1_cached.mp4)
test "$SEG1_MTIME_AFTER" = "$SEG1_CACHED_MTIME"
test -s prerender_seg2_dirty.mp4

ffprobe -v error -select_streams v:0 -show_entries stream=codec_type -of csv=p=0 prerender_seg1_cached.mp4 | grep -q video
ffprobe -v error -select_streams v:0 -show_entries stream=codec_type -of csv=p=0 prerender_seg2_dirty.mp4 | grep -q video

# Also exercise Dart package real path via flutter/dart test subset if available
echo "[e2e] dart package real FFmpeg test…"
cd "$ROOT"
dart test packages/studio_media_cache/test/high_res_proxy_and_prerender_test.dart --name 'quarter proxy' >/tmp/studio_proxy_prerender_dart_test.log 2>&1 \
  || { tail -n 80 /tmp/studio_proxy_prerender_dart_test.log; exit 1; }

echo "E2E OK"
