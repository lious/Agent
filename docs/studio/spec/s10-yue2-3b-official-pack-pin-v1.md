# s10 — Official YuE2-3B + YuE2-Vae pack pin for V-018 (v1)

Increment 4.68 / ADR 0351 officializes the already-planned official
pack pin-and-install for V-018 after live-checking that official
V-017 `stabilityai/stable-audio-open-small` is gated (HTTP 401,
`GatedRepo`). This is not a V-018 pass. v018RemainingAcceptanceMet is false. This is not a YuE2 runtime.

## V-017 live check (not pinned)

- Official card: `https://huggingface.co/stabilityai/stable-audio-open-small`
- Model page / API: HTTP 200, `gated=auto`
- Anonymous `LICENSE` raw and weight resolve: HTTP 401
- `x-error-code: GatedRepo`
- No unofficial mirror was used.

## Pack identity

- Official pack id: `yue2-3b@1.0.0`
- Official combination: `m-a-p/YuE2-3B` + `m-a-p/YuE2-Vae`
- YuE2-3B revision: `8f24312f187763b9854adeec87e437e2b03bbff1`
- YuE2-Vae revision: `152733a19ad43aa67e367f9b5503ef8075bb5126`
- fileCount: 43
- size: `7827121998` bytes
- Catalog sha256:
  `4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0`
- payloadKind: `official-snapshot`
- Install path:
  `/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0/`
- Official `YuE2-Vae-legacy`, SheetSage2, and MERT2 are not this pack.

## License evidence

- Weight LICENSE: CC BY-NC 4.0 (identical on both official cards)
- termsSha256:
  `060985741d20e70613b4c189c7de106cabd3fb2109fbbfb6d705c9d619417dd0`
- evidenceUrl:
  `https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/LICENSE`
- Code LICENSE on `multimodal-art-projection/YuE`: Apache-2.0
- `MODEL_LICENSE`: 2026-09-16 personal-creator addendum; this does
  not grant commercial App hosting or weight redistribution
- `licenseStatus=unknown`, `grantRef=null`,
  `LICENSE_EVIDENCE_MISSING`, `allow_with_warning`

## Non-claims and hygiene

- Do not commit weight files, `.safetensors`, `.pt`, `.whl`, or
  example `.mp3`.
- `LICENSE.core` stays untouched. `user_version` stays 9.
- V-017 and V-018 remain blocked. Official remainingAcceptance
  strings stay exactly as already recorded.
- No YuE2 Linux runtime and no V-018 probe are opened in this
  increment.
