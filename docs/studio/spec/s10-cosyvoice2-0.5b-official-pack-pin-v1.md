# s10 official cosyvoice2-0.5b@1.0.0 pack pin and install v1 (Increment 4.54)

Status: official PLAN plus an implementation slice.
Base `81a8ad49e488b3c003834fa81e2a0a7ced24acd2` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant t189u /
t190u authorizes downloading official model weights, one model and one
feature at a time, and uninstalling an earlier pack if cloud disk is
insufficient. Increment 4.53 officialized the already-planned s8s Linux
Kokoro run path and measured objective V-014 clauses on this host; this
increment does the next already-official pack: `cosyvoice2-0.5b@1.0.0`
for I-050 / V-015. It is not V-015 qualification by itself, not a
license grant, and not a Studio production publisher root.

## P1 — scope and non-claims

This increment officializes the already-named s8o / s8s / s8u / s10 pack
`cosyvoice2-0.5b@1.0.0` as a pinned official upstream snapshot and
installs that one pack under `/workspace/studio-model-packs` (outside
the git work tree) through the shared generic module
`packages/studio_model_install` landed in Increment 4.45. Feature code
must not invent a second downloader. Production verify is the pinned
official upstream file digests, not a forged Studio signature.

It does not invent a different model family, an `rnnoise@1.0.0` pack
id, a new SCUNet Studio pack id, a CosyVoice3 or OpenVoiceV2 Studio
pack id (those ids already exist from Increment 3.80 and are not
installed here), a CosyVoice-ttsfrd Studio pack id, an unofficial or
third-party quantization, a fake TTS or clone engine, or a Studio
production publisher root or signing keys. It does not start SAM,
LaMa, SAM2, Qwen, ACE-Step, Stable Audio, or YuE. It does not continue
Kokoro leftovers, typography, XD v1.8, schema v10, I-004 attach, paid
APIs, a license-inventing hunt, or RealESRGAN / SCUNet / video,
Demucs, or Whisper leftovers. It does not open paid APIs or paid cloud
jobs. A missing local model is not auto-promoted to a paid cloud job
(s8u). Manual editing stays possible when a pack is missing (ADR 0237).
It does not merge to main, does not change `user_version` (stays 9),
does not touch `LICENSE.core`, and does not commit weight files.
Already-installed `whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`,
`realesrgan-x4plus@1.0.0`, and `kokoro-82m@1.0.0` are kept; disk was
sufficient, so no earlier pack was uninstalled.

V-015 official remainingAcceptance stays exactly: 「可懂度/主观相似度中位目标≥3.5/5；未授权/已撤销输入执行=0；撤销后新生成与缓存命中=0；不得日志泄embedding。」
A human intelligibility or similarity median and official Chinese gold
are not invented. Frozen I-050 tests and Increment 4.29
remainingAcceptance strings are not rewritten. I-049 remainingAcceptance
stays historically empty and is not given a new block; I-050
remainingAcceptance stays historically empty and is not given a new
block.
I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 are kept.
I-010, V-009, I-046, V-010, I-047, V-013, I-048, I-049, and V-014
remaining fields are not touched. I-004 attach and typography /
XD v1.8 / schema v10 stay closed. TTS is not claimed as singing.

## P2 — official pinned snapshot

s8o: “CosyVoice2-0.5B代码/官方卡Apache-2.0为零样本克隆桌面主目标”.
s8s: official code and official HF card are Apache-2.0; default
authorized zero-shot clone is the desktop local target;
`sample_rate=24000` comes from the official yaml; the runtime path is
reference `prompt_speech_16k` plus accurate `prompt_text` and target
text → speaker embedding / speech tokens / LLM → flow → HiFT 24k
waveform; tokenizer / embedding / codec / normalizer dependencies must
be recorded in the SBOM and must not be treated as covered by the
top-level license alone. CosyVoice3 is a separate profile and does not
replace the CosyVoice2 ABI.
s8u names the official model card at
https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B.
The official download named by the upstream README is
`huggingface_hub.snapshot_download('FunAudioLLM/CosyVoice2-0.5B')`.
CosyVoice-ttsfrd is a separate optional official resource; wetext is
the official default when it is absent. This pack does not include
ttsfrd and does not invent a ttsfrd Studio pack id.

The official artifact is that official Hugging Face snapshot at
sourceRevision `eec1ae6c79877dbd9379285cf8789c9e0879293d` (current
main on 2026-11-30, Asia/Shanghai), 19 official files, total
`4856505002` bytes:

- URL: `https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B`
- snapshot directory name: `CosyVoice2-0.5B`
- sourceRevision: FunAudioLLM/CosyVoice2-0.5B
  `eec1ae6c79877dbd9379285cf8789c9e0879293d`
- official file URLs use
  `https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/<relativePath>`
- production verify of each file is the official Hugging Face LFS
  `oid sha256` (or the independently hashed content sha256 of a
  non-LFS file) plus size. Hugging Face Xet CDN ETags are xet hashes,
  not the payload sha256, and are not used as production verify.
- pack-level digest `d82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5`
  is the sha256 of the canonical official catalog (sorted
  `path size sha256` lines). It is derived only from official upstream
  file digests and is not a Studio publisher signature.

The official yaml in this snapshot declares `sample_rate: 24000`.
`CosyVoice-BlankEN` (Qwen2 tokenizer / backbone files published on
this official card) is part of this pack and is not a second Studio
pack id and is not `qwen3-1.7b@1.0.0`. Official yaml is stored and
not evaluated (s8o: the app must not eval arbitrary CosyVoice YAML).

After install through `ModelPackInstaller.downloadAndInstallSnapshot`,
every on-disk official file sha256 must match this pin. This pin is
the official upstream snapshot, not an unofficial quantization, and
not CosyVoice-ttsfrd.

## P3 — production verify and license evidence

Production verify is each pinned official upstream file digest and
size, plus recorded Apache-2.0 project license evidence. It is not a
Studio signature. A DEV `trustedSignatures` map must not be used as a
production publisher root and must not be filled with a forged Studio
signature for this pack.

License evidence is the official FunAudioLLM/CosyVoice Apache-2.0
project license, bound to the official CosyVoice2-0.5B weight source
as s8o / s8s require. The LICENSE text at main
`074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc` is identical to the
commit that added the project code,
`076829ab84f6a863e9e5986632b8b7c94a64819c`:

- Project Apache-2.0: `https://raw.githubusercontent.com/FunAudioLLM/CosyVoice/074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc/LICENSE`
  (sha256 `c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4`)

Commercial-grant evidence is not recorded. Manifest license status stays
`unknown` / missing commercial grant, with `allow_with_warning` per s1c /
s8o (`LICENSE_EVIDENCE_MISSING`). `grantRef` stays null. The pack is not
marked “already licensed/granted”. Internal tokenizer / embedding /
codec / normalizer files are recorded as part of this official card
and are not a license grant (s8s). CosyVoice-ttsfrd is not copied as
if CosyVoice Apache covered it.

Untrusted pickle / YAML `!new` / `trust_remote_code` remain a hard
security gate. The official pack payload kind is `official-snapshot`.
Per-file kinds include `torch-pth`, `onnx`, `safetensors`, and
`opaque`. Install verifies the pinned digests and does not unpickle.
Declaring `payloadKind` `pickle` remains refused.

## P4 — shared module reuse

All install / verify / uninstall paths reuse
`packages/studio_model_install`. This increment adds the official pin
`officialCosyvoice20p5bPin` to `officialStudioPackPins` and installs
through `installOfficialPack` /
`packages/studio_model_install/bin/install_official_pack.dart`. The
shared module is extended only so an already-official multi-file
snapshot can use the same staging / Range / sha256-verify / installed
pipeline with s8u POSIX relative paths. It does not invent a second
filesystem store or HTTP transport.

Disk-insufficient still isolates the pack and keeps any previous
version (`MODEL_PACK_DISK_INSUFFICIENT`). This increment downloaded
only `cosyvoice2-0.5b@1.0.0` and did not uninstall
`whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`,
`realesrgan-x4plus@1.0.0`, or `kokoro-82m@1.0.0`. Missing pack is
`MODEL_NOT_INSTALLED`; missing runtime is `MODEL_ABI_UNVERIFIED`.

## P5 — deferred

A real Linux CosyVoice2 inference runtime, V-015 intelligibility /
similarity-median / consent-revoke / embedding-log measurements,
typography, cross-device v1.7/v1.8, I-013 leftover re-wrapping,
schema v10, I-004 attach, source-interval crop, MP4 burn-in, I-043
SAM/LaMa, I-044 SAM2, CosyVoice3, OpenVoiceV2, and every later model
pack remain out of this slice. This increment does not invent a
run-CosyVoice product surface or a fake TTS or clone engine, does not
open a paid API, does not auto-promote a missing local model to a paid
cloud job, and does not claim TTS is singing. I-050 stays partial.
V-015 stays blocked. Counts stay 0/62/12/13. T-4 and the overall
program stay unfinished.
