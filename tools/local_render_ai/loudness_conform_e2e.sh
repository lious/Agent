#!/usr/bin/env bash
# Synthesize a 20 s 48 kHz stereo programme that is known-too-loud
# (~-10 LUFS, true peak near 0 dBTP), compile a two-pass loudnorm
# plan in Dart, run it through FFmpeg 7.1.5, and assert the output
# falls inside the delivery-target tolerance window.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
WORKDIR="${STUDIO_P21_LOUDNESS_CONFORM_E2E_DIR:-/tmp/studio_p21_loudness_conform_e2e}"

export PATH="/workspace/toolchains/flutter/bin:/workspace/toolchains/flutter/bin/cache/dart-sdk/bin:${PATH}"

cleanup() {
  rm -rf "${WORKDIR}"
}
trap cleanup EXIT

for tool in dart ffmpeg ffprobe python3; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "E2E FAIL: required tool not found: ${tool}" >&2
    exit 1
  fi
done

FFMPEG_VERSION="$(ffmpeg -version 2>&1 | head -n 1)"
echo "Using ${FFMPEG_VERSION}"
if [[ ! "${FFMPEG_VERSION}" =~ ^ffmpeg\ version\ 7\.1 ]]; then
  echo "E2E FAIL: expected FFmpeg 7.1.x, got ${FFMPEG_VERSION}" >&2
  exit 1
fi

rm -rf "${WORKDIR}"
mkdir -p "${WORKDIR}"

# 20.0 s, 48 kHz stereo float WAV. A 1 kHz tone at amplitude 0.28
# with a 40 ms near-full-scale burst every second, so integrated
# loudness lands around -10 LUFS while true peak stays near 0 dBTP.
# pcm_f32le keeps those levels intact for ebur128 / astats.
ffmpeg -y -hide_banner -loglevel error -f lavfi \
  -i 'aevalsrc=exprs=if(lt(mod(t\,1)\,0.04)\,0.98\,0.28)*sin(2*PI*1000*t)|if(lt(mod(t\,1)\,0.04)\,0.98\,0.28)*sin(2*PI*1000*t):s=48000:d=20' \
  -ar 48000 -ac 2 -c:a pcm_f32le \
  "${WORKDIR}/input.wav"

echo "Synthesized 20.0 s 48 kHz stereo test WAV:"
ffprobe -v error -select_streams a:0 \
  -show_entries stream=sample_rate,channels,duration,codec_name \
  -show_entries format=duration,size \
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

cat > "${WORKDIR}/compile_conform.dart" << 'DART'
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart';

void usage() {
  stderr.writeln(
    'usage: compile_conform.dart plan <presetId> <I> <S> <LRA> <TP> [thresh] <plan.json> <first.txt> <second.txt>',
  );
  stderr.writeln(
    '       compile_conform.dart second-pass <presetId> <I> <LRA> <TP> <thresh> <offset> <second.txt>',
  );
}

void main(List<String> args) {
  if (args.isEmpty) {
    usage();
    exit(2);
  }
  if (args[0] == 'plan') {
    if (args.length != 9 && args.length != 10) {
      usage();
      exit(2);
    }
    final hasThresh = args.length == 10;
    final presetId = LoudnessConformPresetId.fromId(args[1]);
    final thresh = hasThresh ? double.parse(args[6]) : null;
    final planPath = hasThresh ? args[7] : args[6];
    final firstPath = hasThresh ? args[8] : args[7];
    final secondPath = hasThresh ? args[9] : args[8];
    const planner = LoudnessConformPlanner();
    final plan = planner.plan(
      input: LoudnessConformInput(
        integratedLufs: double.parse(args[2]),
        shortTermLufs: double.parse(args[3]),
        loudnessRangeLu: double.parse(args[4]),
        truePeakDbTp: double.parse(args[5]),
        measuredThreshLufs: thresh,
      ),
      presetId: presetId,
    );
    if (!plan.recommendTwoPass) {
      stderr.writeln('E2E FAIL: planner did not recommend two-pass loudnorm');
      exit(1);
    }
    if (!plan.firstPassFilter.startsWith('loudnorm=') ||
        !plan.secondPassFilter.startsWith('loudnorm=') ||
        !plan.secondPassFilter.contains('measured_I=') ||
        !plan.secondPassFilter.contains('linear=true')) {
      stderr.writeln('E2E FAIL: compiled loudnorm filter is malformed');
      stderr.writeln(plan.secondPassFilter);
      exit(1);
    }
    File(planPath).writeAsStringSync('${plan.toCanonicalJson()}\n');
    File(firstPath).writeAsStringSync('${plan.firstPassFilter}\n');
    File(secondPath).writeAsStringSync('${plan.secondPassFilter}\n');
    stdout.writeln('preset=${plan.preset.id.id}');
    stdout.writeln('targetIntegratedLufs=${plan.preset.targetIntegratedLufs}');
    stdout.writeln('truePeakCeilingDbTp=${plan.preset.truePeakCeilingDbTp}');
    stdout.writeln('integratedToleranceLu=${plan.preset.integratedToleranceLu}');
    stdout.writeln('truePeakToleranceDb=${plan.preset.truePeakToleranceDb}');
    stdout.writeln('requiredGainDb=${plan.requiredGainDb}');
    stdout.writeln('limiterRequired=${plan.limiterRequired}');
    stdout.writeln('recommendTwoPass=${plan.recommendTwoPass}');
    stdout.writeln('firstPassFilter=${plan.firstPassFilter}');
    stdout.writeln('secondPassFilter=${plan.secondPassFilter}');
    return;
  }
  if (args[0] == 'second-pass') {
    if (args.length != 8) {
      usage();
      exit(2);
    }
    final preset = LoudnessConformPreset.fromId(args[1]);
    final filter = LoudnessConformFilterSpec.compileSecondPass(
      preset: preset,
      measuredIntegratedLufs: double.parse(args[2]),
      measuredLra: double.parse(args[3]),
      measuredTruePeakDbTp: double.parse(args[4]),
      measuredThreshLufs: double.parse(args[5]),
      offset: double.parse(args[6]),
    );
    File(args[7]).writeAsStringSync('$filter\n');
    stdout.writeln('secondPassFilter=$filter');
    return;
  }
  usage();
  exit(2);
}
DART

measure_programme() {
  local input="$1"
  local prefix="$2"
  local ebu_log="${WORKDIR}/${prefix}_ebur128.log"
  local astats_log="${WORKDIR}/${prefix}_astats.log"
  local out_json="${WORKDIR}/${prefix}_metrics.json"

  ffmpeg -hide_banner -nostats -i "${input}" \
    -af ebur128=peak=true -f null - >"${ebu_log}" 2>&1 || {
    echo "E2E FAIL: ebur128 failed for ${prefix}" >&2
    cat "${ebu_log}" >&2
    exit 1
  }
  ffmpeg -hide_banner -nostats -i "${input}" \
    -af astats=measure_overall=Peak_level+RMS_level:measure_perchannel=none \
    -f null - >"${astats_log}" 2>&1 || {
    echo "E2E FAIL: astats failed for ${prefix}" >&2
    cat "${astats_log}" >&2
    exit 1
  }

  python3 - "${ebu_log}" "${astats_log}" "${out_json}" "${prefix}" << 'PY'
import json, re, sys

ebu_path, astats_path, out_path, label = sys.argv[1:5]
ebu = open(ebu_path, encoding="utf-8", errors="replace").read()
astats = open(astats_path, encoding="utf-8", errors="replace").read()

def must_search(pattern, text, flags=0):
    match = re.search(pattern, text, flags)
    if not match:
        raise SystemExit(f"E2E FAIL: missing {pattern!r} in {label} log")
    return match

integrated = float(must_search(
    r"Integrated loudness:\s+I:\s*([+-]?\d+(?:\.\d+)?)\s*LUFS",
    ebu,
    re.S,
).group(1))
thresh = float(must_search(
    r"Integrated loudness:.*?Threshold:\s*([+-]?\d+(?:\.\d+)?)\s*LUFS",
    ebu,
    re.S,
).group(1))
lra = float(must_search(
    r"Loudness range:\s+LRA:\s*([+-]?\d+(?:\.\d+)?)\s*LU",
    ebu,
    re.S,
).group(1))
true_peak = float(must_search(
    r"True peak:\s+Peak:\s*([+-]?\d+(?:\.\d+)?)\s*dBFS",
    ebu,
    re.S,
).group(1))
short_terms = [
    float(m.group(1))
    for m in re.finditer(r"\bS:\s*([+-]?\d+(?:\.\d+)?)", ebu)
]
short_term = short_terms[-1] if short_terms else integrated
sample_peak = float(must_search(
    r"Peak level dB:\s*([+-]?\d+(?:\.\d+)?)",
    astats,
).group(1))
rms = float(must_search(
    r"RMS level dB:\s*([+-]?\d+(?:\.\d+)?)",
    astats,
).group(1))
payload = {
    "label": label,
    "integrated_lufs": integrated,
    "short_term_lufs": short_term,
    "lra_lu": lra,
    "true_peak_dbtp": true_peak,
    "measured_thresh_lufs": thresh,
    "sample_peak_db": sample_peak,
    "rms_db": rms,
}
json.dump(payload, open(out_path, "w", encoding="utf-8"), indent=2)
print(
    f"{label}: I={integrated:.3f} LUFS  S={short_term:.3f} LUFS  "
    f"LRA={lra:.3f} LU  TP={true_peak:.3f} dBTP  "
    f"thresh={thresh:.3f} LUFS  sample_peak={sample_peak:.3f} dBFS  "
    f"RMS={rms:.3f} dBFS"
)
PY
}

echo
echo "=== Measure source programme ==="
measure_programme "${WORKDIR}/input.wav" "input"

python3 - "${WORKDIR}/input_metrics.json" << 'PY'
import json, sys
metrics = json.load(open(sys.argv[1], encoding="utf-8"))
failures = []
if metrics["integrated_lufs"] > -6 or metrics["integrated_lufs"] < -16:
    failures.append(
        f"source integrated {metrics['integrated_lufs']:.3f} LUFS is not around -10 LUFS"
    )
if metrics["true_peak_dbtp"] < -3.0:
    failures.append(
        f"source true peak {metrics['true_peak_dbtp']:.3f} dBTP is not near 0 dBTP"
    )
if failures:
    print("E2E FAIL:")
    for item in failures:
        print(f"  - {item}")
    sys.exit(1)
PY

read_metric() {
  python3 - "$1" "$2" << 'PY'
import json, sys
print(json.load(open(sys.argv[1], encoding="utf-8"))[sys.argv[2]])
PY
}

INPUT_I="$(read_metric "${WORKDIR}/input_metrics.json" integrated_lufs)"
INPUT_S="$(read_metric "${WORKDIR}/input_metrics.json" short_term_lufs)"
INPUT_LRA="$(read_metric "${WORKDIR}/input_metrics.json" lra_lu)"
INPUT_TP="$(read_metric "${WORKDIR}/input_metrics.json" true_peak_dbtp)"
INPUT_THRESH="$(read_metric "${WORKDIR}/input_metrics.json" measured_thresh_lufs)"

echo
echo "=== Compile EBU R128 broadcast plan ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_conform.dart" \
  plan ebu_r128_broadcast \
  "${INPUT_I}" "${INPUT_S}" "${INPUT_LRA}" "${INPUT_TP}" "${INPUT_THRESH}" \
  "${WORKDIR}/ebu_plan.json" \
  "${WORKDIR}/ebu_first.txt" \
  "${WORKDIR}/ebu_second_from_plan.txt") \
  | tee "${WORKDIR}/ebu_plan.log"

echo
echo "=== Compile YouTube streaming plan (cheap second preset) ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_conform.dart" \
  plan youtube_streaming \
  "${INPUT_I}" "${INPUT_S}" "${INPUT_LRA}" "${INPUT_TP}" "${INPUT_THRESH}" \
  "${WORKDIR}/yt_plan.json" \
  "${WORKDIR}/yt_first.txt" \
  "${WORKDIR}/yt_second_from_plan.txt") \
  | tee "${WORKDIR}/yt_plan.log"

FIRST_FILTER="$(tr -d '\n' < "${WORKDIR}/ebu_first.txt")"
if [[ -z "${FIRST_FILTER}" ]]; then
  echo "E2E FAIL: compiled first-pass filter was empty" >&2
  exit 1
fi
echo "First-pass -af graph: ${FIRST_FILTER}"

echo
echo "=== FFmpeg loudnorm first pass (measure) ==="
ffmpeg -hide_banner -nostats -i "${WORKDIR}/input.wav" \
  -af "${FIRST_FILTER}" -f null - >"${WORKDIR}/loudnorm_pass1.log" 2>&1 || {
  echo "E2E FAIL: ffmpeg rejected the first-pass loudnorm filter" >&2
  cat "${WORKDIR}/loudnorm_pass1.log" >&2
  exit 1
}

python3 - "${WORKDIR}/loudnorm_pass1.log" "${WORKDIR}/loudnorm_pass1.json" << 'PY'
import json, re, sys
text = open(sys.argv[1], encoding="utf-8", errors="replace").read()
match = None
for match in re.finditer(r"\{[^{}]+\}", text):
    pass
if match is None:
    raise SystemExit("E2E FAIL: no loudnorm JSON block in first-pass log")
payload = json.loads(match.group(0))
required = (
    "input_i",
    "input_lra",
    "input_tp",
    "input_thresh",
    "target_offset",
)
for key in required:
    if key not in payload:
        raise SystemExit(f"E2E FAIL: first-pass JSON missing {key}")
json.dump(payload, open(sys.argv[2], "w", encoding="utf-8"), indent=2)
print(
    "loudnorm pass1: "
    f"input_i={payload['input_i']}  input_tp={payload['input_tp']}  "
    f"input_lra={payload['input_lra']}  input_thresh={payload['input_thresh']}  "
    f"target_offset={payload['target_offset']}"
)
PY

PASS1_I="$(read_metric "${WORKDIR}/loudnorm_pass1.json" input_i)"
PASS1_LRA="$(read_metric "${WORKDIR}/loudnorm_pass1.json" input_lra)"
PASS1_TP="$(read_metric "${WORKDIR}/loudnorm_pass1.json" input_tp)"
PASS1_THRESH="$(read_metric "${WORKDIR}/loudnorm_pass1.json" input_thresh)"
PASS1_OFFSET="$(read_metric "${WORKDIR}/loudnorm_pass1.json" target_offset)"

echo
echo "=== Compile second-pass filters from loudnorm measurements ==="
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_conform.dart" \
  second-pass ebu_r128_broadcast \
  "${PASS1_I}" "${PASS1_LRA}" "${PASS1_TP}" "${PASS1_THRESH}" "${PASS1_OFFSET}" \
  "${WORKDIR}/ebu_second.txt") \
  | tee "${WORKDIR}/ebu_second.log"
(cd "${ROOT}" && dart --packages="${PACKAGE_CONFIG}" \
  "${WORKDIR}/compile_conform.dart" \
  second-pass youtube_streaming \
  "${PASS1_I}" "${PASS1_LRA}" "${PASS1_TP}" "${PASS1_THRESH}" "${PASS1_OFFSET}" \
  "${WORKDIR}/yt_second.txt") \
  | tee "${WORKDIR}/yt_second.log"

EBU_FILTER="$(tr -d '\n' < "${WORKDIR}/ebu_second.txt")"
YT_FILTER="$(tr -d '\n' < "${WORKDIR}/yt_second.txt")"
if [[ -z "${EBU_FILTER}" || -z "${YT_FILTER}" ]]; then
  echo "E2E FAIL: compiled second-pass filter was empty" >&2
  exit 1
fi
echo "EBU second-pass -af graph: ${EBU_FILTER}"
echo "YouTube second-pass -af graph: ${YT_FILTER}"

render_second_pass() {
  local filter="$1"
  local output="$2"
  local log="$3"
  ffmpeg -y -hide_banner -nostats -i "${WORKDIR}/input.wav" \
    -af "${filter}" -ar 48000 -ac 2 -c:a pcm_f32le \
    "${output}" >"${log}" 2>&1 || {
    echo "E2E FAIL: ffmpeg rejected the second-pass loudnorm filter" >&2
    cat "${log}" >&2
    exit 1
  }
  if [[ ! -s "${output}" ]]; then
    echo "E2E FAIL: ${output} is missing or empty" >&2
    exit 1
  fi
}

echo
echo "=== Render two-pass loudnorm outputs ==="
render_second_pass "${EBU_FILTER}" "${WORKDIR}/ebu_output.wav" "${WORKDIR}/ebu_render.log"
render_second_pass "${YT_FILTER}" "${WORKDIR}/yt_output.wav" "${WORKDIR}/yt_render.log"

echo
echo "=== Measure outputs ==="
measure_programme "${WORKDIR}/ebu_output.wav" "ebu_output"
measure_programme "${WORKDIR}/yt_output.wav" "yt_output"

python3 - "${WORKDIR}" << 'PY'
import json, sys
from pathlib import Path

work = Path(sys.argv[1])

def load(name):
    return json.loads((work / name).read_text(encoding="utf-8"))

failures = []
source = load("input_metrics.json")
ebu = load("ebu_output_metrics.json")
youtube = load("yt_output_metrics.json")
ebu_plan = load("ebu_plan.json")
yt_plan = load("yt_plan.json")
ebu_filter = (work / "ebu_second.txt").read_text(encoding="utf-8").strip()
yt_filter = (work / "yt_second.txt").read_text(encoding="utf-8").strip()

def check(label, metrics, plan):
    target_i = float(plan["preset"]["targetIntegratedLufs"])
    tol_i = float(plan["preset"]["integratedToleranceLu"])
    ceiling = float(plan["preset"]["truePeakCeilingDbTp"])
    tol_tp = float(plan["preset"]["truePeakToleranceDb"])
    integrated = float(metrics["integrated_lufs"])
    true_peak = float(metrics["true_peak_dbtp"])
    delta = integrated - target_i
    print(
        f"{label}: I={integrated:.3f} LUFS (target {target_i:.1f} ±{tol_i:.1f}, "
        f"delta {delta:+.3f} LU)  LRA={float(metrics['lra_lu']):.3f} LU  "
        f"TP={true_peak:.3f} dBTP (ceiling {ceiling:.1f} +{tol_tp:.1f})"
    )
    if abs(delta) > tol_i:
        failures.append(
            f"{label} integrated {integrated:.3f} LUFS is outside "
            f"{target_i:.1f} ±{tol_i:.1f} LU"
        )
    if true_peak > ceiling + tol_tp:
        failures.append(
            f"{label} true peak {true_peak:.3f} dBTP exceeds "
            f"ceiling {ceiling:.1f} + {tol_tp:.1f} dB"
        )

print(
    "Source: "
    f"I={source['integrated_lufs']:.3f} LUFS  "
    f"S={source['short_term_lufs']:.3f} LUFS  "
    f"LRA={source['lra_lu']:.3f} LU  "
    f"TP={source['true_peak_dbtp']:.3f} dBTP"
)
check("EBU R128 broadcast", ebu, ebu_plan)
check("YouTube streaming", youtube, yt_plan)
print(f"Applied EBU filter: {ebu_filter}")
print(f"Applied YouTube filter: {yt_filter}")

if failures:
    print("E2E FAIL:")
    for item in failures:
        print(f"  - {item}")
    sys.exit(1)

print(
    "E2E OK  "
    f"src_I={source['integrated_lufs']:.3f} LUFS  "
    f"src_TP={source['true_peak_dbtp']:.3f} dBTP  "
    f"ebu_I={ebu['integrated_lufs']:.3f} LUFS  "
    f"ebu_TP={ebu['true_peak_dbtp']:.3f} dBTP  "
    f"yt_I={youtube['integrated_lufs']:.3f} LUFS  "
    f"yt_TP={youtube['true_peak_dbtp']:.3f} dBTP"
)
PY
