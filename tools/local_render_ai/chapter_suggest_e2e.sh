#!/usr/bin/env bash
# Generate auto-suggested chapters from synthetic structure cues, mux them
# into a short color-bar video as ffmetadata, then read the chapters back
# with real FFmpeg / FFprobe and confirm start times and titles match
# the planner exactly (first chapter at 0).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_chapter_suggest_e2e.XXXXXX)"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
DART_VERSION="$(dart --version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
echo "Using ${DART_VERSION}"
echo "workdir=${WORKDIR}"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

echo
echo "=== Plan youtube_generic chapters (60s, 3 cuts) ==="
cat > "${WORKDIR}/compile_chapter_suggest.dart" << 'DART'
import 'dart:io';

import 'package:studio_document/studio_document.dart';

void main(List<String> args) {
  if (args.length != 1) {
    stderr.writeln('usage: compile_chapter_suggest.dart <output-dir>');
    exit(2);
  }
  final outDir = args[0];
  const planner = ChapterSuggestPlanner();
  final plan = planner.plan(
    ChapterSuggestRequest(
      programDurationMs: 60000,
      presetId: ChapterSuggestPresetIds.youtubeGeneric,
      captions: [
        ChapterSuggestCue(text: 'Cold Open', startMs: 0, endMs: 8000),
        ChapterSuggestCue(
          text: 'Studio Interview',
          startMs: 20000,
          endMs: 32000,
        ),
        ChapterSuggestCue(
          text: 'Q&A Highlights',
          startMs: 40000,
          endMs: 52000,
        ),
      ],
      pauses: [
        ChapterSuggestPause(startMs: 18000, endMs: 20000),
        ChapterSuggestPause(atMs: 38000, durationMs: 2000),
      ],
      highlights: [
        ChapterSuggestHighlight(
          startMs: 20000,
          endMs: 32000,
          title: 'Studio Interview',
        ),
        ChapterSuggestHighlight(
          startMs: 40000,
          endMs: 52000,
          title: 'Q&A Highlights',
        ),
      ],
    ),
  );
  if (!plan.ok) {
    stderr.writeln('planner failed: ${plan.errorCode}');
    exit(1);
  }
  File('$outDir/plan.json').writeAsStringSync('${plan.canonicalJson}\n');
  File('$outDir/chapters.ffmeta').writeAsStringSync(
    plan.toFfmetadata(title: 'Studio Chapter Suggest E2E'),
  );
  stdout.writeln('ok=${plan.ok}');
  stdout.writeln('presetId=${plan.presetId}');
  stdout.writeln('programDurationMs=${plan.programDurationMs}');
  stdout.writeln('chapterCount=${plan.markers.length}');
  stdout.writeln('canonicalHash=${plan.canonicalHash}');
  stdout.writeln('firstStartMs=${plan.markers.first.startMs}');
  for (final marker in plan.markers) {
    stdout.writeln(
      'marker[${marker.id}]=startMs=${marker.startMs} title=${marker.title}',
    );
  }
}
DART

(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_chapter_suggest.dart" "${WORKDIR}") \
  | tee "${WORKDIR}/compile.log"

if [[ ! -s "${WORKDIR}/plan.json" || ! -s "${WORKDIR}/chapters.ffmeta" ]]; then
  echo "E2E FAIL: planner did not write plan.json / chapters.ffmeta" >&2
  exit 1
fi

echo
echo "=== Synthesize 60s 25fps 320x180 color bars + silence ==="
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "smptebars=size=320x180:rate=25:duration=60" \
  -f lavfi -i "anullsrc=channel_layout=stereo:sample_rate=48000" \
  -t 60 \
  -c:v libx264 -preset ultrafast -pix_fmt yuv420p \
  -c:a aac -b:a 64k \
  -shortest \
  -movflags +faststart \
  "${WORKDIR}/plate.mp4"

if [[ ! -s "${WORKDIR}/plate.mp4" ]]; then
  echo "E2E FAIL: plate.mp4 is missing or empty" >&2
  exit 1
fi

ffprobe -v error \
  -show_entries stream=codec_name,duration \
  -show_entries format=duration \
  -of default=nw=1 "${WORKDIR}/plate.mp4"

echo
echo "=== Mux ffmetadata chapters into media ==="
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/plate.mp4" \
  -i "${WORKDIR}/chapters.ffmeta" \
  -map_metadata 1 \
  -c copy \
  "${WORKDIR}/chaptered.mp4"

if [[ ! -s "${WORKDIR}/chaptered.mp4" ]]; then
  echo "E2E FAIL: chaptered.mp4 is missing or empty" >&2
  exit 1
fi

echo
echo "=== FFprobe chapter readback ==="
ffprobe -v error \
  -show_chapters \
  -print_format json \
  "${WORKDIR}/chaptered.mp4" \
  | tee "${WORKDIR}/ffprobe_chapters.json"

echo
echo "=== FFmpeg ffmetadata dump readback ==="
ffmpeg -y -hide_banner -loglevel error \
  -i "${WORKDIR}/chaptered.mp4" \
  -f ffmetadata \
  "${WORKDIR}/readback.ffmeta"

if [[ ! -s "${WORKDIR}/readback.ffmeta" ]]; then
  echo "E2E FAIL: readback.ffmeta is missing or empty" >&2
  exit 1
fi
cat "${WORKDIR}/readback.ffmeta"

echo
echo "=== Compare planned chapters to FFprobe / ffmetadata ==="
python3 - "${WORKDIR}" << 'PY'
import json
import sys
from pathlib import Path

work = Path(sys.argv[1])
plan = json.loads((work / "plan.json").read_text())
probe = json.loads((work / "ffprobe_chapters.json").read_text())
readback = (work / "readback.ffmeta").read_text()

markers = plan.get("markers") or []
chapters = probe.get("chapters") or []

if not plan.get("ok"):
    print("E2E FAIL: plan.ok is not true", file=sys.stderr)
    sys.exit(1)

if not markers:
    print("E2E FAIL: plan has no markers", file=sys.stderr)
    sys.exit(1)

failed = False
chapter_count = len(chapters)
planned_count = len(markers)

print(f"planned_chapter_count={planned_count}")
print(f"ffprobe_chapter_count={chapter_count}")

if chapter_count != planned_count:
    print(
        f"E2E FAIL: ffprobe chapter count {chapter_count} != planned {planned_count}",
        file=sys.stderr,
    )
    failed = True

matches = 0
first_start_ok = False

def ms_from_probe(ch):
    if "start" in ch and "time_base" in ch:
        num, den = ch["time_base"].split("/")
        return int(round(int(ch["start"]) * int(num) * 1000 / int(den)))
    start_time = float(ch.get("start_time", "nan"))
    return int(round(start_time * 1000))

for index, marker in enumerate(markers):
    planned_start = int(marker["startMs"])
    planned_title = marker["title"]
    actual_start = None
    actual_title = None
    start_time = None
    if index < len(chapters):
        ch = chapters[index]
        actual_start = ms_from_probe(ch)
        start_time = ch.get("start_time")
        tags = ch.get("tags") or {}
        actual_title = tags.get("title")
    start_match = actual_start == planned_start
    title_match = actual_title == planned_title
    item_ok = start_match and title_match
    if item_ok:
        matches += 1
    if index == 0 and planned_start == 0 and actual_start == 0:
        first_start_ok = True
    status = "MATCH" if item_ok else "MISMATCH"
    print(
        f"chapter[{index}] status={status} "
        f"planned_start_ms={planned_start} "
        f"ffprobe_start_ms={actual_start} "
        f"ffprobe_start_time={start_time} "
        f"planned_title={planned_title!r} "
        f"ffprobe_title={actual_title!r}"
    )
    if not item_ok:
        failed = True

# Confirm titles also appear in the dumped ffmetadata.
missing_in_dump = []
for marker in markers:
    title = marker["title"]
    if title not in readback:
        missing_in_dump.append(title)
if missing_in_dump:
    print(
        f"E2E FAIL: ffmetadata dump missing titles: {missing_in_dump}",
        file=sys.stderr,
    )
    failed = True

all_match = matches == planned_count and chapter_count == planned_count
print(f"chapters_all_match={str(all_match).lower()}")
print(f"first_chapter_start_is_zero={str(first_start_ok).lower()}")
print(f"ffmetadata_titles_present={str(not missing_in_dump).lower()}")
print(f"programDurationMs={plan.get('programDurationMs')}")
print(f"presetId={plan.get('presetId')}")
print(f"canonicalHash={plan.get('canonicalHash', '')}")

if not first_start_ok:
    print("E2E FAIL: first chapter did not start at 0", file=sys.stderr)
    failed = True

if failed:
    sys.exit(1)

print("E2E OK")
print(
    f"metrics: chapter_count={chapter_count} "
    f"all_match={str(all_match).lower()} "
    f"first_start_ms=0 "
    f"titles_ok=true"
)
PY
