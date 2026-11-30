# s10 DEV run-model entrypoints for catalogued packs v1 (Increment 3.80)

Status: official PLAN plus a DEV/interface implementation slice.
Base `9f860b35b7b5924d424d4969945ceac6ab6ab326` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements the DEV run-model entrypoints
that [ready gates v1](s10-model-pack-ready-gates-v1.md) R3 deferred for
catalogued packs that still had no run path: MobileSAM, SAM2, BiRefNet,
DeepFilterNet3, SCUNet, CosyVoice3, OpenVoiceV2, and Qwen. It attaches
them to already-official sessions and packages. This is not a real
inference runtime, not a production weight download, and not
V-008–V-014 or V-015–V-022 qualification.

## E1 — scope and non-claims

t170u authorizes completing planned leftovers, including DEV run-model
paths the official plans already describe. This increment does not
invent unrelated product surfaces. It does not download production
weights, open real MobileSAM / SAM2 / BiRefNet / DeepFilterNet /
SCUNet / CosyVoice / OpenVoice / llama.cpp / XCFramework / Qwen
runtimes, or mark V-008–V-013, V-014, or V-015–V-018 passed.
RNNoise stays built-in and has no pack id. The new 3.79 catalog ids
are not forced onto I-047 denoise State, I-048 RealESRGAN preview,
I-050 CosyVoice2 execute, or I-030's existing Fake/fail-closed LLM
ports. Increments 3.74–3.79 are not requalified. user_version stays 9.
I-030, I-037, I-042, and I-043–I-050 remain partial. Counts stay
0/62/12/13.

A missing model must not block manual editing (ADR 0237). A missing
or not-ready local model must not be auto-promoted to a paid cloud
job (s8u). Install is checked before ready.

## E2 — DEV entrypoints and required packs

Synthetic fixtures only. Every entrypoint requires the named pack to
be installed and ready (`MODEL_NOT_INSTALLED` / `MODEL_PACK_NOT_READY`)
and records `realInferenceClaimed = false`.

- I-043 `EraseLayerSession.proposeSmartMask` — `mobilesam-vit-t@1.0.0`
  (s8o/s8p 智能Mask, point/box). Alpha-only / manual brush stays
  available without this pack.
- I-043 `EraseLayerSession.proposeMatting` — `birefnet-general@1.0.0`
  (s8o/s8p 抠图). Foreground-probability proposal only: not background
  fill, not physical alpha. `claimBinaryMaskAsMatting` remains refused.
- I-044 `MaskTrackService.propagateMemory` — `sam2.1-hiera-tiny@1.0.0`
  (s8o/s8q 桌面真memory). Legal only when `trackerKind == memory`.
  `flowAssisted` / `bboxOnly` must not pose as SAM2 memory. Cut
  confirmation still clears memory and stays pack-independent.
- I-047 `AudioRestoreSession.previewDeepFilter` — `deepfilternet3@1.0.0`
  (s8o 进阶增强). Does not replace RNNoise `createState` and is not
  stem separation.
- I-048 `RestoreImageJob.previewScunet` — `scunet-color-real-psnr@1.0.0`
  (s8o 画面AI降噪候选). Does not replace RealESRGAN `preview`.
- I-050 neighbor `CosyVoice3Job.execute` — `cosyvoice3-0.5b-2512@1.0.0`
  (s8s independent profile, does not replace CosyVoice2 ABI).
  Consent is checked first. Inference stays unavailable.
- I-050 neighbor `OpenVoiceConversionJob.convert` — `openvoice-v2@1.0.0`
  (s8s tone-color conversion, not integral TTS). Consent is checked
  first. Inference stays unavailable.
- I-030 `EditAgentSession.proposeEditCommands` — `qwen3-1.7b@1.0.0`
  (s10 EditAgent). Whitelist EditCommand suggestions only. Video
  generation is refused. The session does not open llama.cpp /
  XCFramework; Fake / fail-closed ports remain. Manual editing stays
  possible.

## E3 — deferred

Real weight download, real inference, production FTS/RAG, I-016–I-019
hardware ports, and I-035 / I-055 / I-059 / I-061 product surfaces
remain out of this slice. I-030, I-037, I-042, and I-043–I-050 remain
partial.
