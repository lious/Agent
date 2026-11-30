# Increment 4.56 reviews

- Official URL, filename, and size were confirmed from the official
  ChaoningZhang/MobileSAM repository path `weights/mobile_sam.pt`,
  from a HEAD of the revision-pinned official raw URL on 2026-11-30
  (Asia/Shanghai) (`Content-Length: 40728226`), and from the GitHub
  contents API size at official master
  `f706ad9c4eb7f219c00d9050e46328518ffb65d2`. The file last changed
  at `a509aac54fdd7af59f843135f2f7cee307283c88` and is unchanged at
  that master. Production verify uses the full sha256,
  independently re-measured after install
  (`6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f`).
- Apache-2.0 project license evidence for ChaoningZhang/MobileSAM is
  recorded with terms sha256 from official master
  `f706ad9c4eb7f219c00d9050e46328518ffb65d2` (identical at the
  weight-update commit). The official tree at these revisions does
  not include a separate TinyViT license file. No commercial grant
  is claimed.
- `ModelPackInstaller.downloadAndInstall` succeeded with
  `licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
  `grantRef` null, and `verifyKind=upstreamDigest`.
- `whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`,
  `realesrgan-x4plus@1.0.0`, `kokoro-82m@1.0.0`, and
  `cosyvoice2-0.5b@1.0.0` were not uninstalled. Weight files were
  not committed. MobileSAMv2, EfficientSAM, SAM 2, BiRefNet, and
  LaMa were not pinned in this increment.
- No MobileSAM inference runtime or ONNX/CoreML conversion was
  opened. The official ONNX export script is not treated as already
  exporting the image encoder. README GPU/Mac demo timings were not
  extrapolated to mobile. No IoU median, locked-region pixel-change
  measurement, or fill-review median was taken or invented. V-011
  is not marked passed. I-043 is not marked complete.
