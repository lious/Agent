#!/usr/bin/env bash
# espeak-ng speech + white noise -> local RNNoise enhancer -> JSON report check.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P8_AUDIO_E2E_DIR:-/tmp/studio_p8_audio_denoise_e2e}"
PY="${STUDIO_P8_AUDIO_PYTHON:-}"
if [[ -z "${PY}" ]]; then
  if [[ -x /workspace/venv-audio/bin/python ]]; then
    PY=/workspace/venv-audio/bin/python
  else
    echo "E2E FAIL: /workspace/venv-audio/bin/python is missing. Create it with:" >&2
    echo "  python3 -m venv /workspace/venv-audio && /workspace/venv-audio/bin/pip install -r tools/local_audio_ai/requirements.txt" >&2
    exit 1
  fi
fi

for tool in espeak-ng ffmpeg ffprobe; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

# Real spoken sentences with leading, mid, and trailing silence so the
# noise-floor measurement can use quiet frames rather than speech.
espeak-ng -v en-us -s 150 -w "${WORKDIR}/s1.wav" \
  "Hello, this is a podcast test of local voice enhancement."
espeak-ng -v en-us -s 150 -w "${WORKDIR}/s2.wav" \
  "There is a pause here, and then more speech follows."

ffmpeg -y -hide_banner -loglevel error -i "${WORKDIR}/s1.wav" -ac 1 -ar 48000 -c:a pcm_s16le "${WORKDIR}/s1_48k.wav"
ffmpeg -y -hide_banner -loglevel error -i "${WORKDIR}/s2.wav" -ac 1 -ar 48000 -c:a pcm_s16le "${WORKDIR}/s2_48k.wav"
ffmpeg -y -hide_banner -loglevel error -f lavfi -i anullsrc=r=48000:cl=mono -t 0.8 -c:a pcm_s16le "${WORKDIR}/sil.wav"

cat > "${WORKDIR}/concat.txt" <<EOF
file '${WORKDIR}/sil.wav'
file '${WORKDIR}/s1_48k.wav'
file '${WORKDIR}/sil.wav'
file '${WORKDIR}/s2_48k.wav'
file '${WORKDIR}/sil.wav'
EOF
ffmpeg -y -hide_banner -loglevel error -f concat -safe 0 -i "${WORKDIR}/concat.txt" -c copy "${WORKDIR}/clean.wav"

DURATION="$(ffprobe -v error -show_entries format=duration -of default=nk=1:nw=1 "${WORKDIR}/clean.wav")"
ffmpeg -y -hide_banner -loglevel error -i "${WORKDIR}/clean.wav" \
  -filter_complex "anoisesrc=d=${DURATION}:c=white:a=0.05:r=48000[n];[0][n]amix=inputs=2:duration=first:dropout_transition=0:normalize=0" \
  -c:a pcm_s16le "${WORKDIR}/noisy.wav"

REPORT="${WORKDIR}/report.json"
OUTPUT="${WORKDIR}/enhanced.wav"

"${PY}" "${ROOT}/tools/local_audio_ai/enhance_voice.py" \
  --input "${WORKDIR}/noisy.wav" \
  --output "${OUTPUT}" \
  --report "${REPORT}" \
  --preset podcast \
  --strength 1.0 \
  --model-dir /workspace/models/audio \
  --model std \
  --download-model \
  --json > "${WORKDIR}/stdout.json"

if [[ ! -s "${OUTPUT}" ]]; then
  echo "E2E FAIL: enhanced WAV missing or empty: ${OUTPUT}" >&2
  exit 1
fi
if [[ ! -s "${REPORT}" ]]; then
  echo "E2E FAIL: JSON report missing or empty: ${REPORT}" >&2
  exit 1
fi

"${PY}" - "${REPORT}" "${OUTPUT}" << 'PY'
import json, sys, wave
from pathlib import Path

report_path = Path(sys.argv[1])
wav_path = Path(sys.argv[2])
report = json.loads(report_path.read_text(encoding="utf-8"))

errors = []
if report.get("ok") is not True:
    errors.append(f"ok is not true: {report.get('ok')!r} error={report.get('errorCode')} {report.get('message')}")

reduction = report.get("noiseFloorReductionDb")
try:
    reduction_f = float(reduction)
except (TypeError, ValueError):
    reduction_f = None
    errors.append(f"noiseFloorReductionDb is not a number: {reduction!r}")
else:
    if reduction_f < 6.0:
        errors.append(f"noiseFloorReductionDb {reduction_f:.4f} dB is below the 6.0 dB threshold")

rate = report.get("sampleRate") or 0
duration = report.get("durationSec") or 0
channels = report.get("channels") or 0
if not isinstance(rate, int) or rate < 8000 or rate > 192000:
    errors.append(f"illegal sampleRate: {rate!r}")
if not isinstance(duration, (int, float)) or duration < 0.5 or duration > 60:
    errors.append(f"illegal durationSec: {duration!r}")
if not isinstance(channels, int) or channels < 1:
    errors.append(f"illegal channels: {channels!r}")

if not wav_path.is_file() or wav_path.stat().st_size <= 44:
    errors.append(f"output wav missing or too small: {wav_path}")
else:
    with wave.open(str(wav_path), "rb") as handle:
        if handle.getnframes() <= 0 or handle.getframerate() <= 0:
            errors.append("output wav has no frames or zero sample rate")

# Honesty: this e2e fixture is designed for the RNNoise path.
if report.get("performsModelInference") is not True:
    errors.append(
        "performsModelInference is not true; e2e expects real FFmpeg arnndn / RNNoise inference"
    )
if not report.get("engineId"):
    errors.append("engineId is empty")

if errors:
    print("E2E FAIL:", file=sys.stderr)
    for item in errors:
        print(f"  - {item}", file=sys.stderr)
    print(json.dumps(report, ensure_ascii=False, indent=2), file=sys.stderr)
    sys.exit(1)

print(
    "E2E measured "
    f"engineId={report.get('engineId')} "
    f"performsModelInference={report.get('performsModelInference')} "
    f"noiseFloorReductionDb={reduction_f:.4f} "
    f"sampleRate={rate} "
    f"durationSec={duration} "
    f"channels={channels}"
)
PY

echo "E2E OK"
