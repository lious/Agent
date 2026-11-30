# Increment 4.53 reviews

## What landed

A real Linux official hexgrad/kokoro 0.9.4 + official hexgrad/misaki
0.9.4 G2P run path that loads the already-installed official
`kokoro-82m@1.0.0` pack through `packages/studio_model_install`.
Unknown phonemes raise `PHONEME_UNSUPPORTED`. Inference network
requests are 0. English OOD-word fallback uses system Debian
espeak-ng 1.52.0 (GPL-3); that data was not copied into the Studio
pack or the git work tree and was not relicensed as Apache-2.0.

## What was measured

On this Linux cloud host, with official voice `af_heart` and ten
English lines, splice had no NaN or clip (peak 0.4849). Unknown
phoneme `$` raised `PHONEME_UNSUPPORTED`. Offline network request
count was 0. English net-text re-recognition CER along the
already-official whisper.cpp 1.9.6 + `whisper-base@1.0.0` path was
0.0414 (≤ 0.10). The only recognized substitutions were digits
(`twenty three` → `23`). Official Chinese gold was not invented, so
a Chinese CER is not reported.

## What was not claimed

The human intelligibility median was not invented and was not
measured. V-014 remains planned. I-049 remains partial. 87-task
counts stay 0 complete / 62 partial / 12 planned / 13 blocked. TTS
is not singing. The pack was not re-downloaded, not signed, and not
marked licensed or granted. sherpa-onnx `kokoro-multi-lang-v1_0`,
v0.19, and unofficial quantizations were not used.
