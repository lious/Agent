# Increment 4.48 reviews

- Official URL, filename, and size were confirmed from
  facebookresearch/demucs v4.0.1 `demucs/remote/files.txt` and
  `demucs/remote/htdemucs.yaml`, and from a HEAD of the official
  `dl.fbaipublicfiles.com` object (`Content-Length: 84141911`), then
  re-measured after install. The filename suffix `8726e21a` is the
  official LocalRepo eight-hex sha256 prefix; production verify uses
  the full sha256.
- MIT project license evidence for facebookresearch/demucs is recorded
  with terms sha256; no commercial grant is claimed.
- `ModelPackInstaller.downloadAndInstall` succeeded with
  `licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
  `grantRef` null, and `verifyKind=upstreamDigest`.
- `whisper-base@1.0.0` was not uninstalled. Weight files were not
  committed. `*.th` was added to `.gitignore`.
- No Demucs / htdemucs inference runtime was opened. No SI-SDR, NaN /
  clip, residual RMS, or 10-clip subjective measurements were taken or
  invented. V-010 is not marked passed.
