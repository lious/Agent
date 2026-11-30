# Increment 4.54 reviews

- Official URL, sourceRevision, file list, sizes, and sha256 digests
  were confirmed from the official FunAudioLLM/CosyVoice2-0.5B Hugging
  Face tree / LFS pointers at
  `eec1ae6c79877dbd9379285cf8789c9e0879293d` (current main on
  2026-11-30, Asia/Shanghai), from content hashes of official non-LFS
  files, and from HEAD `Content-Length` of official resolve URLs.
  Hugging Face Xet CDN ETags are xet hashes, not the payload sha256.
  Production verify uses each official LFS / content sha256, plus the
  catalog digest derived only from those official file digests. After
  install, every on-disk file sha256 and size was independently
  re-measured and matched the pin. Catalog sha256
  `d82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5`
  and total size `4856505002` also matched.
- Apache-2.0 project license evidence for FunAudioLLM/CosyVoice is
  recorded with terms sha256 from main
  `074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc` (identical at the
  add-code commit `076829ab84f6a863e9e5986632b8b7c94a64819c`). No
  commercial grant is claimed.
- `ModelPackInstaller.downloadAndInstallSnapshot` succeeded with
  `licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
  `grantRef` null, and `verifyKind=upstreamDigest`. Mid-file HTTP
  Range stalls were resumed from staging; no file was re-isolated
  after a digest mismatch.
- `whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`,
  `realesrgan-x4plus@1.0.0`, and `kokoro-82m@1.0.0` were not
  uninstalled. Weight files were not committed. CosyVoice-ttsfrd was
  not included. CosyVoice3 and OpenVoiceV2 were not installed.
- No CosyVoice inference runtime was opened. No human intelligibility
  or similarity median, and no official Chinese gold, was taken or
  invented. TTS is not claimed as singing. V-015 is not marked
  passed. I-050 is not marked complete.
