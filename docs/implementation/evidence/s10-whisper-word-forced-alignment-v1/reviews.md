# Reviews — Increment 4.47

- The Increment 4.46 ~1.2 s constructed-truth word-timestamp offset was
  diagnosed as a token-timestamp packing error across intra-segment
  silences, not a unit or window-origin bug. Equal-count energy-island
  mapping on the official runner is the runtime fix.
- The official pack sha256 still matches the Increment 4.45 pin. The
  pack was not re-downloaded. Frozen Increment 4.46 evidence was not
  rewritten.
- Objective V-009 numbers were re-measured by `run_probe.py` and
  recorded in `v009-report.json`. The aligned word-timestamp median
  error is 8 ms (16 of 16 gold words). Clean-speech median CER/WER,
  the 20 silence/music auto-accept checks, and a separate noise group
  still meet the official remainingAcceptance clauses.
- Official remainingAcceptance is met. Official Chinese clean-speech
  gold and human alignment of natural speech remain unavailable, so
  V-009 is not marked passed and I-046 stays partial.
- `requestCloudAsr` was not opened. Demucs was not started. Weight
  files were not git-added. `LICENSE.core` was not touched.
  `user_version` stayed 9.
