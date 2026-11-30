# Increment 4.52 reviews

- Official URL, filename, and size were confirmed from the official
  hexgrad/Kokoro-82M Hugging Face LFS pointer for `kokoro-v1_0.pth`
  (`oid sha256` and `size 327212226`), from a HEAD of the official
  resolve URL on 2026-11-30 (Asia/Shanghai) (`X-Linked-Size:
  327212226`, `X-Linked-ETag:
  "496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4"`,
  final `Content-Length: 327212226`), and from the official model
  card SHA-256 for v1.0. Production verify uses the full sha256,
  independently re-measured after install.
- Apache-2.0 project license evidence for hexgrad/kokoro is recorded
  with terms sha256 from main
  `dfb907a02bba8152ca444717ca5d78747ccb4bec` (identical at the
  initial commit). The code repo has no git tags. No commercial
  grant is claimed.
- `ModelPackInstaller.downloadAndInstall` succeeded with
  `licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
  `grantRef` null, and `verifyKind=upstreamDigest`.
- `whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`, and
  `realesrgan-x4plus@1.0.0` were not uninstalled. Weight files were
  not committed. The sherpa-onnx `kokoro-multi-lang-v1_0` tarball
  and espeak-ng-data were not copied.
- No Kokoro inference runtime or G2P frontend was opened. No CER,
  human intelligibility median, or NaN/clip measurements were taken
  or invented. TTS is not claimed as singing. V-014 is not marked
  passed. I-049 is not marked complete.
