# Official Linux LaMa big CPU runtime (Increment 4.63)

In-tree launcher and probe for the official `lama-big@1.0.0` Linux
CPU run path. The Python 3.10 venv, official advimman/lama source
`786f5936b27fb3dacd2b1ad799e4de968ea697e7`, and unpacked
digest-verified `best.ckpt` live outside the git work tree under
`/workspace/toolchains/lama-runtime` and
`/workspace/toolchains/lama-src`.

- `setup_runtime.sh` — create the venv and `studio-lama-run` wrapper.
- `studio_lama_run.py` — official FFCResNetGenerator CPU inference.
- `run_probe.py` — V-011 objective probe. Writes only `--report`.
  Does not also write in-tree evidence.

This is ROI image fill, not matting, not MobileSAM point/box, not
I-045, and not an ONNX/CoreML conversion. `best.ckpt` is not renamed
to `last.ckpt`. Official remainingAcceptance medians are not invented.
