# Local open-source voice denoise and enhance

Increment 8.02 runner for Studio voice cleanup. It reads a real audio file,
runs a local open-source recurrent denoiser, applies a light voice tone chain,
and writes a `studio.localVoiceEnhance.v1` JSON report that
`packages/studio_audio_dsp` can parse.

This package never performs inference inside the Dart library (and the Dart
library never imports `dart:io`). The Python runner is a Linux-side tool.

## Models, licenses, and cache path

Weights are cached **outside the git repository**:

```
/workspace/models/audio/std.rnnn
```

| Asset | Source | License | Notes |
| --- | --- | --- | --- |
| `std.rnnn` (~296 KB) | [richardpl/arnndn-models](https://github.com/richardpl/arnndn-models) `std.rnnn`, originally bundled with [Xiph RNNoise](https://github.com/xiph/rnnoise) | BSD-3-Clause | SHA-256 `6b8943dc4a9b6b24425873992a44f29c0577503276456af46a8854774faeb294` |
| `sh.rnnn` (optional) | [GregorR/rnnoise-models](https://github.com/GregorR/rnnoise-models) `somnolent-hogwash-2018-09-01/sh.rnnn` | See upstream README | SHA-256 `70bb6685eb0c2a1d18e2918dca3fbfbd39317010b1802eb1b6ea73a92f3fdec0` |

Inference is executed by FFmpeg's `arnndn` filter (Recurrent Neural Network
speech denoiser already present in this environment's FFmpeg 7.1 build).
Pass `--download-model` to fetch `std.rnnn` into the cache when it is missing.
The runner refuses a cached file whose SHA-256 does not match the published
weight. **Never commit `.rnnn` / `.onnx` / `.pth` / audio fixtures into git.**

`performsModelInference` is `true` only when `arnndn` actually ran with a
verified `.rnnn` weight. A classical FFmpeg `afftdn` fallback is available
behind `--allow-dsp-fallback`; that path must report
`performsModelInference: false` and `engineId: ffmpeg-afftdn`.

## Setup

```bash
python3 -m venv /workspace/venv-audio
/workspace/venv-audio/bin/pip install -r tools/local_audio_ai/requirements.txt
```

System tools: `ffmpeg` (with the `arnndn` filter), `ffprobe`, and `espeak-ng`
for the end-to-end fixture.

## Run

```bash
/workspace/venv-audio/bin/python tools/local_audio_ai/enhance_voice.py \
  --input /path/to/noisy.wav \
  --output /tmp/enhanced.wav \
  --report /tmp/enhance-report.json \
  --preset podcast \
  --model-dir /workspace/models/audio \
  --download-model
```

Presets: `podcast` (播客口播), `outdoor_interview` (户外采访),
`strong_denoise` (强力降噪), `light_fidelity` (轻度保真). `--strength` is in
`[0, 1]` and scales denoise mix plus the voice EQ / compression amount.

The JSON report (also printed on stdout) includes `ok`, `engineId`,
`performsModelInference`, measured `noiseFloorReductionDb` (quiet-frame
RMS dBFS of input minus output), `sampleRate`, `durationSec`, `channels`,
`preset`, and `outputPath`.

## End-to-end verification

`run_e2e_verify.sh` will:

1. Ask `espeak-ng` for two real spoken sentences and pad them with silence.
2. Mix in white noise under `/tmp` (never the git worktree).
3. Run `enhance_voice.py` with the official RNNoise weight.
4. Require a non-empty output WAV, a parseable report with `ok == true`,
   legal sample rate / duration, and `noiseFloorReductionDb >= 6.0`.

```bash
tools/local_audio_ai/run_e2e_verify.sh
```

Temporary WAV and JSON stay under `/tmp/studio_p8_audio_denoise_e2e` and are
not part of the repository working tree.
