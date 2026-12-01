# YuE2 Linux CPU spike

Official `multimodal-art-projection/YuE` (`yue2-infer` 0.1.6 at
`1116bea76032bee5668e5f097294d082fa0b84f0`) CPU run path for the
installed `yue2-3b@1.0.0` snapshot (`m-a-p/YuE2-3B` + `m-a-p/YuE2-Vae`).
Weights live under `/workspace/studio-model-packs` and are never
committed. The toolchain lives under `/workspace/toolchains/yue2-src`
and `/workspace/toolchains/yue2-runtime`.

This is not a V-018 pass. Listening-review medians are not invented.
Official YuE2-Vae emits a 48 kHz stereo mix; vocal/instrumental audio
stems are not an official YuE2-3B + YuE2-Vae decode API. Cover follows
the official `cot="melody"` + supplied ABC path and is not turned into
a generic cover interface.

- Setup: `tools/spikes/yue2/setup_runtime.sh`
- Runner: `tools/spikes/yue2/studio_yue2_run.py`
- Wrapper: `/workspace/toolchains/yue2-runtime/bin/studio-yue2-run`
- Probe: `tools/spikes/yue2/run_probe.py --report /external/path.json`
