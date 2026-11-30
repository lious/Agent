# Reviews — Increment 4.46

- Official whisper.cpp v1.9.6 (`96ec4d9823e9d0211944172da35f9f29134af990`)
  was built on this Linux cloud host and loaded the already-installed
  official `whisper-base@1.0.0` pack. The on-disk sha256 still matches
  the Increment 4.45 pin.
- Objective V-009 numbers were measured by `run_probe.py` and recorded
  in `v009-report.json`. Human listening scores were not invented.
- Clean-speech CER/WER on official JFK and a 5.3-minute JFK load met
  the ≤20% numeric target. The constructed-truth word-timestamp median
  error was 1238 ms and did not meet ≤200 ms. Official Chinese
  clean-speech gold was not available, so remainingScope (base
  multilingual) is unmet. V-009 is not marked passed.
- 20 silence/music segments were not directly auto-accepted. The noise
  group was reported separately.
- `requestCloudAsr` was not opened. Demucs was not started. Weight
  files were not git-added. `LICENSE.core` was not touched.
  `user_version` stayed 9.
