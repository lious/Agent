# Reviews — Increment 4.49

- Official facebookresearch/demucs v4.0.1
  (`ef66d254cd6d558e207eeff2c4b8d053db2e77dd`) and CPU torch 2.15.0
  were installed on this Linux cloud host outside the git work tree
  and loaded the already-installed official `demucs-htdemucs@1.0.0`
  pack. The on-disk sha256 still matches the Increment 4.48 pin.
  `whisper-base@1.0.0` was kept.
- The official checkpoint's `model.segment` is 7.8 s, matching the
  s8r Transformer segment cap. Product policy used 6 s / 25% overlap
  and `shifts=0`. Current torch defaults `weights_only=True`; the
  runner loads the official package dict with `weights_only=False`
  and reconstructs through official `demucs.states.load_model`.
- Objective V-010 numbers were measured by `run_probe.py` and
  recorded in `v010-report.json`. The 10-clip subjective median was
  not invented.
- Known-mix SI-SDR improvement, NaN/clip absence, and
  reconstruction-with-residual relative RMS met their numeric
  targets on this host. Official remainingAcceptance is still unmet
  because the subjective clause was not measured. V-010 is not
  marked passed.
- The original audio was not overwritten. Four-stem residual energy
  was reported and not claimed zero. No paid cloud job was opened.
  Weight files were not git-added. `LICENSE.core` was not touched.
  `user_version` stayed 9.
