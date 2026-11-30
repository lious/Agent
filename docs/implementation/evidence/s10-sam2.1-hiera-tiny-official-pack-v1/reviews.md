# Increment 4.58 reviews

- Official URL, filename, and size were confirmed from official
  facebookresearch/sam2 `checkpoints/download_ckpts.sh` at official
  main `2b90b9f5ceec907a1c18123530e92e794ad901a4` (SAM 2.1 base URL
  `https://dl.fbaipublicfiles.com/segment_anything_2/092824`, file
  `sam2.1_hiera_tiny.pt`), and from a HEAD of that official public-
  files URL on 2026-11-30 (Asia/Shanghai) (`Content-Length:
  156008466`). The official URL was introduced at
  `aa9b8722d0585b661ded4b3dff1bd103540554ae` (SAM 2.1 Developer Suite)
  and is still present at that main. Production verify uses the full
  sha256, independently re-measured after download and again after
  install through `ModelPackInstaller`
  (`7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69`).
  The official facebook/sam2.1-hiera-tiny card lists the same digest;
  this pin uses the official public-files URL, not a third-party
  re-upload. The earlier SAM 2.0 `sam2_hiera_tiny.pt` (072824) is not
  this pack.
- Apache-2.0 project license evidence for facebookresearch/sam2 is
  recorded with terms sha256 from official main
  `2b90b9f5ceec907a1c18123530e92e794ad901a4` (identical at the SAM 2.1
  commit). Official README states that SAM 2 model checkpoints are
  licensed under Apache 2.0. Demo Inter / Noto fonts under SIL OFL
  are not part of this pack. SAM 3 is not this pack. No commercial
  grant is claimed.
- `ModelPackInstaller.downloadAndInstall` is the install path, with
  `licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
  `grantRef` null, and `verifyKind=upstreamDigest`.
- `whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`,
  `realesrgan-x4plus@1.0.0`, `kokoro-82m@1.0.0`,
  `cosyvoice2-0.5b@1.0.0`, and `mobilesam-vit-t@1.0.0` were not
  uninstalled. Weight files were not committed. BiRefNet and LaMa
  were not pinned in this increment.
- No SAM 2 inference runtime, video tracking, or CoreML/ONNX
  conversion was opened. No visible-annotation-frame IoU median,
  identity-switch measurement, or temporal-inpaint review median was
  taken or invented. V-012 is not marked passed. I-044 is not marked
  complete. `EraseLayerSession.proposeSmartMask` product wiring was
  not opened. Official complete MobileSAM encoder+decoder
  ONNX/CoreML conversion was not started.
- The Increment 4.56 official mobilesam-vit-t Dart suite had
  asserted that `packSam21HieraTiny` was not yet in
  `officialStudioPackPins`. That one 4.56 non-claim line is updated
  so this already-planned official pack can be added; the rest of
  the frozen MobileSAM pin assertions are left unchanged.
