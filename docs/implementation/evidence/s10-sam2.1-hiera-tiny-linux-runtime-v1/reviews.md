# Increment 4.59 reviews

- Official facebookresearch/sam2 source
  `2b90b9f5ceec907a1c18123530e92e794ad901a4` was checked out outside
  the git work tree and is compatible with the Increment 4.58 SAM 2.1
  weight pin (sourceRevision
  `aa9b8722d0585b661ded4b3dff1bd103540554ae`, still present at that
  main). The official pack digest
  `7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69`
  (156008466 bytes) still matched, so the weight was not re-downloaded.
- The delivered run path is official
  `build_sam2_video_predictor(configs/sam2.1/sam2.1_hiera_t.yaml)` +
  `add_new_points_or_box` + `propagate_in_video` on official CPU
  torch 2.5.1+cpu / torchvision 0.20.1+cpu / CPython 3.10.22.
  Official `_load_checkpoint` uses
  `torch.load(..., map_location="cpu", weights_only=True)`.
  `from_pretrained` was not used. SAM 2.0 `sam2_hiera_tiny.pt` and
  SAM 3 were not loaded. Official CUDA kernels were not built
  (`SAM2_BUILD_CUDA=0`); official `fill_holes` post-processing was
  skipped, which official INSTALL.md says is acceptable.
- On a constructed two-shot fixture, a confirmed cut cleared official
  memory (`reset_state`), post-cut object ids were empty, and post-cut
  frames had 0 inherited foreground pixels. Locked-mask pixel change
  was 0 on a constructed lock fixture (2304 locked pixels). Processing
  network requests were 0. Source frames were not overwritten.
- A constructed-fixture IoU of 1.0 on a synthetic red rectangle is a
  technical smoke test only. It is not a visible-annotation-frame IoU
  median and is not official gold. No identity-switch field
  measurement was presented as official V-012 qualification. No
  temporal-inpaint review median was invented. V-012 is not marked
  passed. I-044 is not marked complete.
- `MaskTrackService.propagateMemory` and the frozen I-044 suites were
  not rewritten. `EraseLayerSession.proposeSmartMask` was not opened.
  Official complete MobileSAM encoder+decoder ONNX/CoreML conversion
  was not started. BiRefNet and LaMa were not pinned or run.
- The official probe writes only the `--report` path and does not
  also write in-tree evidence when that path is outside the repo.
  Already-installed earlier official packs were kept. Weight files
  were not committed.
