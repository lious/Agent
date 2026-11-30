# Increment 4.45 reviews

- Official URL, filename, size, and sha256 were confirmed from the
  whisper.cpp download script and the Hugging Face LFS pointer /
  `X-Linked-ETag`, then re-measured after install.
- License evidence for OpenAI Whisper weights and whisper.cpp code is
  recorded as MIT with terms sha256; no commercial grant is claimed.
- `ModelPackInstaller.downloadAndInstall` succeeded with
  `licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
  `grantRef` null, and `verifyKind=upstreamDigest`.
- No whisper.cpp runtime, V-009 probe, or gold fixtures exist in this
  checkout. No CER/WER, word-timestamp, or silence/music measurements
  were taken. V-009 is not marked passed.
