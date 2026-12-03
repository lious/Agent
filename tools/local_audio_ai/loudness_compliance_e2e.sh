#!/usr/bin/env bash
# Synthesize a 48 kHz stereo fixture, run two-pass FFmpeg loudnorm to
# EBU R128, and ask LoudnessComplianceAuditor to certify the result.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P12_LOUDNESS_E2E_DIR:-/tmp/studio_p12_loudness_e2e}"

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

for tool in dart ffmpeg ffprobe python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

# 5 s, 48 kHz stereo f32le, multi-tone bed at a clearly off-target
# level (around -10 LUFS rather than EBU -23).
ffmpeg -y -hide_banner -loglevel error \
  -f lavfi -i "aevalsrc=0.40*sin(2*PI*220*t)+0.28*sin(2*PI*1000*t)+0.18*sin(2*PI*3500*t):s=48000:d=5,aformat=channel_layouts=stereo" \
  -ar 48000 -ac 2 -c:a pcm_f32le \
  "${WORKDIR}/input.wav"

echo "Synthesized input WAV:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -of default=nw=1 "${WORKDIR}/input.wav"

PACKAGE_CONFIG="${ROOT}/.dart_tool/package_config.json"
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "Resolving Dart packages in ${ROOT}"
  (cd "${ROOT}" && dart pub get)
fi
if [[ ! -f "${PACKAGE_CONFIG}" ]]; then
  echo "E2E FAIL: package_config.json was not created at ${PACKAGE_CONFIG}" >&2
  exit 1
fi

extract_loudnorm_json() {
  local log_file="$1"
  local out_file="$2"
  python3 - "$log_file" "$out_file" << 'PY'
import json, sys
log_path, out_path = sys.argv[1], sys.argv[2]
text = open(log_path, encoding="utf-8", errors="replace").read()
start = text.rfind("{")
end = text.rfind("}")
if start < 0 or end <= start:
    raise SystemExit(f"no JSON object in {log_path}")
obj = json.loads(text[start:end + 1])
required = ("input_i", "input_tp", "input_lra", "input_thresh", "target_offset")
missing = [key for key in required if key not in obj]
if missing:
    raise SystemExit(f"loudnorm JSON missing {missing}: {obj}")
with open(out_path, "w", encoding="utf-8") as fh:
    json.dump(obj, fh, indent=2)
    fh.write("\n")
print(
    "input_i={input_i} input_tp={input_tp} input_lra={input_lra} "
    "input_thresh={input_thresh} target_offset={target_offset}".format(**obj)
)
PY
}

echo
echo "=== Pass 1: measure input with FFmpeg loudnorm ==="
ffmpeg -hide_banner -nostats \
  -i "${WORKDIR}/input.wav" \
  -af "loudnorm=I=-23:TP=-1.0:LRA=11:print_format=json" \
  -f null - >"${WORKDIR}/pass1.log" 2>&1 || {
  echo "E2E FAIL: pass 1 ffmpeg failed" >&2
  cat "${WORKDIR}/pass1.log" >&2
  exit 1
}
extract_loudnorm_json "${WORKDIR}/pass1.log" "${WORKDIR}/pass1.json"

cat > "${WORKDIR}/audit.dart" << 'DART'
import 'dart:convert';
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void main(List<String> args) {
  if (args.length != 3) {
    stderr.writeln(
      'usage: audit.dart <pass.json> <preset-id> <report.json>',
    );
    exit(2);
  }
  final measured = jsonDecode(File(args[0]).readAsStringSync())
      as Map<String, Object?>;
  final preset = LoudnessStandardPreset.byId(args[1]);
  double read(String key) {
    final raw = measured[key];
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.parse(raw);
    throw FormatException('missing loudnorm field $key');
  }

  const auditor = LoudnessComplianceAuditor();
  final report = auditor.audit(
    integratedLufs: read('input_i'),
    loudnessRangeLu: read('input_lra'),
    truePeakDbtp: read('input_tp'),
    measuredThreshLufs: read('input_thresh'),
    targetOffset: read('target_offset'),
    preset: preset,
  );
  File(args[2]).writeAsStringSync('${report.toCanonicalJson()}\n');
  stdout.writeln(
    'auditor status=${report.status} compliant=${report.compliant} '
    'gainAdjustmentDb=${report.correction.gainAdjustmentDb.toStringAsFixed(2)} '
    'limiterRequired=${report.correction.limiterRequired}',
  );
  stdout.writeln('remediationZh=${report.remediationZh}');
  stdout.writeln('remediationEn=${report.remediationEn}');
  stdout.writeln('loudnorm=${report.correction.loudnorm.filterString}');
  stdout.writeln('AUDITOR_COMPLIANT=${report.compliant}');
}
DART

echo
echo "=== Auditor on input (expect noncompliant vs EBU R128) ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/audit.dart" \
  "${WORKDIR}/pass1.json" ebu-r128 "${WORKDIR}/audit_input.json") \
  | tee "${WORKDIR}/audit_input.log"
if ! grep -q 'AUDITOR_COMPLIANT=false' "${WORKDIR}/audit_input.log"; then
  echo "E2E FAIL: input was not flagged as noncompliant by the auditor" >&2
  exit 1
fi

python3 - "${WORKDIR}/pass1.json" "${WORKDIR}/pass2_filter.txt" << 'PY'
import json, sys
measured = json.load(open(sys.argv[1], encoding="utf-8"))

def fmt(key, digits):
    return format(float(measured[key]), f".{digits}f")

filt = (
    "loudnorm="
    "I=-23.0:TP=-1.0:LRA=11.0:"
    f"measured_I={fmt('input_i', 2)}:"
    f"measured_LRA={fmt('input_lra', 2)}:"
    f"measured_TP={fmt('input_tp', 2)}:"
    f"measured_thresh={fmt('input_thresh', 2)}:"
    f"offset={fmt('target_offset', 2)}:"
    "linear=true:print_format=json"
)
open(sys.argv[2], "w", encoding="utf-8").write(filt)
print(f"pass2 filter: {filt}")
PY

PASS2_FILTER="$(cat "${WORKDIR}/pass2_filter.txt")"
echo
echo "=== Pass 2: linear loudnorm to EBU R128 ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/input.wav" \
  -af "${PASS2_FILTER}" \
  -ar 48000 -ac 2 -c:a pcm_f32le \
  "${WORKDIR}/normalized_ebu.wav" >"${WORKDIR}/pass2.log" 2>&1 || {
  echo "E2E FAIL: pass 2 ffmpeg failed" >&2
  cat "${WORKDIR}/pass2.log" >&2
  exit 1
}

echo
echo "=== Secondary measurement of the EBU-normalized WAV ==="
ffmpeg -hide_banner -nostats \
  -i "${WORKDIR}/normalized_ebu.wav" \
  -af "loudnorm=I=-23:TP=-1.0:LRA=11:print_format=json" \
  -f null - >"${WORKDIR}/verify_ebu.log" 2>&1 || {
  echo "E2E FAIL: verification ffmpeg failed" >&2
  cat "${WORKDIR}/verify_ebu.log" >&2
  exit 1
}
extract_loudnorm_json "${WORKDIR}/verify_ebu.log" "${WORKDIR}/verify_ebu.json"

echo
echo "=== Auditor on EBU-normalized output (expect compliant) ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/audit.dart" \
  "${WORKDIR}/verify_ebu.json" ebu-r128 "${WORKDIR}/audit_ebu.json") \
  | tee "${WORKDIR}/audit_ebu.log"
if ! grep -q 'AUDITOR_COMPLIANT=true' "${WORKDIR}/audit_ebu.log"; then
  echo "E2E FAIL: auditor did not accept the EBU-normalized file" >&2
  exit 1
fi

python3 - "${WORKDIR}/verify_ebu.json" << 'PY'
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
i = float(m["input_i"])
tp = float(m["input_tp"])
err = abs(i - (-23.0))
print(f"verify integrated={i:.3f} LUFS  true_peak={tp:.3f} dBTP  |I+23|={err:.3f} LU")
if err > 1.0:
    raise SystemExit(f"E2E FAIL: integrated LUFS error {err:.3f} exceeds 1.0 LU")
if tp > -1.0 + 1e-6:
    raise SystemExit(f"E2E FAIL: true peak {tp:.3f} dBTP exceeds -1.0 dBTP")
print("EBU R128 numeric tolerances OK")
PY

# Optional second target: YouTube -14 LUFS from the same source.
python3 - "${WORKDIR}/pass1.json" "${WORKDIR}/pass2_youtube_filter.txt" << 'PY'
import json, sys
measured = json.load(open(sys.argv[1], encoding="utf-8"))

def fmt(key, digits):
    return format(float(measured[key]), f".{digits}f")

filt = (
    "loudnorm="
    "I=-14.0:TP=-1.0:LRA=11.0:"
    f"measured_I={fmt('input_i', 2)}:"
    f"measured_LRA={fmt('input_lra', 2)}:"
    f"measured_TP={fmt('input_tp', 2)}:"
    f"measured_thresh={fmt('input_thresh', 2)}:"
    f"offset={fmt('target_offset', 2)}:"
    "linear=true:print_format=json"
)
open(sys.argv[2], "w", encoding="utf-8").write(filt)
print(f"youtube pass2 filter: {filt}")
PY

echo
echo "=== Optional YouTube -14 LUFS pass from the same source ==="
ffmpeg -y -hide_banner -nostats \
  -i "${WORKDIR}/input.wav" \
  -af "$(cat "${WORKDIR}/pass2_youtube_filter.txt")" \
  -ar 48000 -ac 2 -c:a pcm_f32le \
  "${WORKDIR}/normalized_youtube.wav" >"${WORKDIR}/pass2_youtube.log" 2>&1 || {
  echo "E2E FAIL: YouTube pass 2 ffmpeg failed" >&2
  cat "${WORKDIR}/pass2_youtube.log" >&2
  exit 1
}
ffmpeg -hide_banner -nostats \
  -i "${WORKDIR}/normalized_youtube.wav" \
  -af "loudnorm=I=-14:TP=-1.0:LRA=11:print_format=json" \
  -f null - >"${WORKDIR}/verify_youtube.log" 2>&1 || {
  echo "E2E FAIL: YouTube verification ffmpeg failed" >&2
  cat "${WORKDIR}/verify_youtube.log" >&2
  exit 1
}
extract_loudnorm_json "${WORKDIR}/verify_youtube.log" "${WORKDIR}/verify_youtube.json"
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" "${WORKDIR}/audit.dart" \
  "${WORKDIR}/verify_youtube.json" youtube "${WORKDIR}/audit_youtube.json") \
  | tee "${WORKDIR}/audit_youtube.log"
if ! grep -q 'AUDITOR_COMPLIANT=true' "${WORKDIR}/audit_youtube.log"; then
  echo "E2E FAIL: auditor did not accept the YouTube-normalized file" >&2
  exit 1
fi
python3 - "${WORKDIR}/verify_youtube.json" << 'PY'
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
i = float(m["input_i"])
tp = float(m["input_tp"])
err = abs(i - (-14.0))
print(f"youtube integrated={i:.3f} LUFS  true_peak={tp:.3f} dBTP  |I+14|={err:.3f} LU")
if err > 1.0:
    raise SystemExit(f"E2E FAIL: YouTube LUFS error {err:.3f} exceeds 1.0 LU")
if tp > -1.0 + 1e-6:
    raise SystemExit(f"E2E FAIL: YouTube true peak {tp:.3f} dBTP exceeds -1.0 dBTP")
print("YouTube numeric tolerances OK")
PY

echo
echo "E2E OK"
