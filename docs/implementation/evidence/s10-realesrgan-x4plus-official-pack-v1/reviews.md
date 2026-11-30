# Increment 4.50 reviews

- Official URL, filename, and size were confirmed from the official
  xinntao/Real-ESRGAN v0.1.0 GitHub release asset
  `RealESRGAN_x4plus.pth`, from a HEAD of the official release URL
  (`Content-Length: 67040989`), and from the GitHub releases API
  (`size: 67040989`). The official v0.3.0 README still names this
  same URL. Production verify uses the full sha256, independently
  re-measured after install.
- BSD-3-Clause project license evidence for xinntao/Real-ESRGAN is
  recorded with terms sha256 from the v0.3.0 LICENSE (identical at
  master; LICENSE is absent at the v0.1.0 tag). No commercial grant
  is claimed.
- `ModelPackInstaller.downloadAndInstall` succeeded with
  `licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
  `grantRef` null, and `verifyKind=upstreamDigest`.
- `whisper-base@1.0.0` and `demucs-htdemucs@1.0.0` were not
  uninstalled. Weight files were not committed. `*.pth` was added to
  `.gitignore`.
- No RealESRGAN / ncnn inference runtime was opened. No tile-seam,
  still-patch inter-frame RMS, or watermark/text measurements were
  taken or invented. Magnification is not claimed as new real detail.
  V-013 is not marked passed.
