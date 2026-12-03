#!/usr/bin/env bash
# Real English captions -> local Argos Translate en->zh -> JSON contract check.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="$(mktemp -d /tmp/studio_p9_local_translate_e2e.XXXXXX)"
cleanup() { rm -rf "${WORKDIR}"; }
trap cleanup EXIT

PY="${STUDIO_P9_TRANSLATE_PYTHON:-}"
if [[ -z "${PY}" ]]; then
  if [[ -x /workspace/venv-translate/bin/python ]]; then
    PY=/workspace/venv-translate/bin/python
  else
    echo "E2E FAIL: /workspace/venv-translate/bin/python is missing. Create it with:" >&2
    echo "  python3 -m venv /workspace/venv-translate && /workspace/venv-translate/bin/pip install -r tools/local_translate/requirements.txt" >&2
    exit 1
  fi
fi

MODEL_DIR="${STUDIO_TRANSLATE_MODEL_DIR:-/workspace/models/translate}"
if [[ ! -d "${MODEL_DIR}/argos-packages" ]]; then
  echo "E2E FAIL: model cache missing: ${MODEL_DIR}/argos-packages" >&2
  echo "Install the official Argos en->zh package into ${MODEL_DIR} (outside git)." >&2
  exit 1
fi

INPUT="${WORKDIR}/input.json"
OUTPUT="${WORKDIR}/output.json"

cat > "${INPUT}" <<'JSON'
{
  "sourceLang": "en",
  "targetLang": "zh",
  "segments": [
    {
      "id": "c1",
      "startMs": 0,
      "endMs": 1480,
      "sourceText": "Hello, welcome to the show.",
      "words": [
        {"text": "Hello", "startMs": 0, "endMs": 400},
        {"text": "welcome", "startMs": 400, "endMs": 900},
        {"text": "to", "startMs": 900, "endMs": 1100},
        {"text": "the", "startMs": 1100, "endMs": 1250},
        {"text": "show.", "startMs": 1250, "endMs": 1480}
      ]
    },
    {
      "id": "c2",
      "startMs": 1600,
      "endMs": 3125,
      "sourceText": "Today we will talk about local offline translation."
    },
    {
      "id": "c3",
      "startMs": 3200,
      "endMs": 4550,
      "sourceText": "Please keep these times unchanged."
    },
    {
      "id": "c4",
      "startMs": 4700,
      "endMs": 5900,
      "sourceText": "Thank you for watching.",
      "manuallyEdited": false,
      "manualFields": []
    }
  ]
}
JSON

"${PY}" "${ROOT}/tools/local_translate/translate_captions.py" \
  --input "${INPUT}" \
  --output "${OUTPUT}" \
  --source-lang en \
  --target-lang zh \
  --model-dir "${MODEL_DIR}" \
  > "${WORKDIR}/stdout.json"

if [[ ! -s "${OUTPUT}" ]]; then
  echo "E2E FAIL: output JSON missing or empty: ${OUTPUT}" >&2
  exit 1
fi

"${PY}" - "${INPUT}" "${OUTPUT}" << 'PY'
import json, re, sys
from pathlib import Path

input_path = Path(sys.argv[1])
output_path = Path(sys.argv[2])
source = json.loads(input_path.read_text(encoding="utf-8"))
report = json.loads(output_path.read_text(encoding="utf-8"))
cjk = re.compile(r"[\u4e00-\u9fff]")
errors = []

if report.get("ok") is not True:
    errors.append(f"ok is not true: {report.get('ok')!r} error={report.get('errorCode')} {report.get('message')}")
if report.get("performsModelInference") is not True:
    errors.append("performsModelInference is not true; e2e expects real Argos Translate inference")
if not report.get("modelId"):
    errors.append("modelId is empty")
if report.get("sourceLang") != "en":
    errors.append(f"sourceLang is not 'en': {report.get('sourceLang')!r}")
if report.get("targetLang") != "zh":
    errors.append(f"targetLang is not 'zh': {report.get('targetLang')!r}")
if not report.get("engine"):
    errors.append("engine is empty")

in_segs = source["segments"]
out_segs = report.get("segments")
if not isinstance(out_segs, list) or len(out_segs) != len(in_segs):
    errors.append(f"segment count mismatch: in={len(in_segs)} out={out_segs!r}")
else:
    for src, dst in zip(in_segs, out_segs):
        if dst.get("id") != src["id"]:
            errors.append(f"id changed: {src['id']!r} -> {dst.get('id')!r}")
        if dst.get("startMs") != src["startMs"] or dst.get("endMs") != src["endMs"]:
            errors.append(
                f"timestamps not preserved for {src['id']}: "
                f"in=({src['startMs']},{src['endMs']}) out=({dst.get('startMs')},{dst.get('endMs')})"
            )
        if dst.get("sourceText") != src["sourceText"]:
            errors.append(f"sourceText changed for {src['id']}")
        translated = dst.get("translatedText") or ""
        if not isinstance(translated, str) or not translated.strip():
            errors.append(f"empty translatedText for {src['id']}: {translated!r}")
        elif not cjk.search(translated):
            errors.append(f"translatedText for {src['id']} has no CJK: {translated!r}")
        if "words" in src and dst.get("words") != src["words"]:
            errors.append(f"words payload was not preserved for {src['id']}")

if errors:
    print("E2E FAIL:", file=sys.stderr)
    for item in errors:
        print(f"  - {item}", file=sys.stderr)
    print(json.dumps(report, ensure_ascii=False, indent=2), file=sys.stderr)
    sys.exit(1)

print(
    "E2E measured "
    f"engine={report.get('engine')} "
    f"modelId={report.get('modelId')} "
    f"performsModelInference={report.get('performsModelInference')} "
    f"elapsedMs={report.get('elapsedMs')} "
    f"segments={len(out_segs)}"
)
for dst in out_segs:
    print(f"  {dst['id']} {dst['startMs']}-{dst['endMs']} -> {dst['translatedText']}")
PY

echo "E2E OK"
