# s10 remaining pack ids and ready gates on official entrypoints v1 (Increment 3.79)

Status: official PLAN plus a DEV/interface implementation slice.
Base `e5fe328f7195472f269913a8039a3282ca4f6a57` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes Studio pack ids for models already named in
s8o / s8s / s10 that Increment 3.77 left unbound, and attaches the
already-official 3.75 ready gate (`MODEL_PACK_NOT_READY`) to the
3.77 feature entrypoints that require a model. Those entrypoints remain
the DEV run-model paths the official sessions already describe. This is
not a real inference runtime, not a production weight download, and not
V-008–V-014 or V-015–V-022 qualification.

## R1 — scope and non-claims

t170u authorizes completing planned leftovers, including officializing
bindings that 3.77 left unbound and attaching ready gates to already-
official entrypoints. This increment does not invent unrelated product
surfaces. It does not download production weights, open real Whisper /
RNNoise / Demucs / RealESRGAN / CosyVoice / Kokoro / llama.cpp /
XCFramework / Qwen runtimes, or mark V-008–V-013, V-014, or V-015–V-018
passed. RNNoise stays built-in and has no pack id. Increments 3.74–3.78
are not requalified. user_version stays 9. I-030, I-037, I-042, and
I-043–I-050 remain partial. Counts stay 0/62/12/13.

A missing model still must not block manual editing (ADR 0237). A
missing or not-ready local model must not be auto-promoted to a paid
cloud job (s8u). Policy and consent checks still precede the install
gate; install precedes ready.

## R2 — remaining official pack ids

Derived only from names already written in official plans, using the
s8o `name@1.0.0` convention (lowercase, hyphenated Studio tokens):

- `deepfilternet3@1.0.0` — s8o “DeepFilterNet3” (advanced denoise)
- `scunet-color-real-psnr@1.0.0` — s8o “SCUNet color_real_psnr”
- `cosyvoice3-0.5b-2512@1.0.0` — s8s “CosyVoice3-0.5B-2512”
- `openvoice-v2@1.0.0` — s8s “OpenVoiceV2”
- `qwen3-1.7b@1.0.0` — s10 “Qwen3-1.7B”

These identities are catalogued on the shared module. This increment
does not attach them as required packs on the existing 3.77 sessions
(I-047 denoise stays RNNoise built-in; I-048 stays RealESRGAN; I-050
stays CosyVoice2; I-030 has no new run-Qwen runtime here). RNNoise
still has no pack id.

## R3 — ready gates on already-official entrypoints

A feature that requires a model to run may run only when every required
pack is installed and in the `ready` pointer state. A miss is
`MODEL_PACK_NOT_READY` and names the pack id. A missing lifecycle is
treated as not ready. Install is checked first, so a missing pack is
still `MODEL_NOT_INSTALLED`, not disguised as not-ready.

The already-official DEV run-model paths, and their required ready packs,
are:

- I-046 `TranscriptionJob.transcribe` window compilation —
  `whisper-base@1.0.0` (`noAudio` / deleted / cancelled and cloud /
  diarization policy stay pack-independent)
- I-047 `AudioRestoreSession.preview` / `downgradeProposal` —
  `demucs-htdemucs@1.0.0` (Denoise State / OLA / preprocess stay
  pack-independent because RNNoise is built-in)
- I-048 `RestoreImageJob.preview` / `deliverDownsampledX2` /
  `resumeAfterOs` — `realesrgan-x4plus@1.0.0`
- I-049 `SpeechJob.renderSentence` / `splice` — `kokoro-82m@1.0.0`
  (text / lock edits stay possible; revoked voice pin is checked first)
- I-050 `CloneJob.execute` — `cosyvoice2-0.5b@1.0.0` after consent
  (installed+ready still meets `CLONE_INFERENCE_UNAVAILABLE`; no real
  CosyVoice runtime)
- I-043 `EraseLayerSession.propose/accept(removeAndFill)` —
  `lama-big@1.0.0` then ABI (alpha-only stays pack-free)

I-044 / I-045 still have no official run-SAM2 or temporal-inpaint
entrypoint in this increment; their catalog ids remain. New DEV
run-model entrypoints for MobileSAM, SAM2, BiRefNet, DeepFilterNet3,
SCUNet, CosyVoice3, OpenVoiceV2, and Qwen are deferred to a later
increment rather than invented as wrapper APIs here.

These paths stay DEV-PURE compilers / protocols with synthetic fixtures.
They do not map real weights into process memory and do not claim
real inference.

## R4 — official suite amendment

This is an explicit official amendment of the Increment 3.77 entrypoint
contracts, not a silent rewrite. Model-dependent official-suite paths
install and ready a synthetic fixture first. A pack that is installed
but not ready asserts `MODEL_PACK_NOT_READY`. Missing-pack cases still
assert `MODEL_NOT_INSTALLED`. ABI cases ready the fixture and then still
assert `MODEL_ABI_UNVERIFIED`.

## R5 — deferred

Real weight download, real inference, production FTS/RAG, I-016–I-019
hardware ports, I-035 / I-055 / I-059 / I-061 product surfaces, and
DEV run-model entrypoints for the newly catalogued packs remain out of
this slice. I-030, I-037, I-042, and I-043–I-050 remain partial.
