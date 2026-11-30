# s8s VoiceProfile / VoiceRights display DEV API v1 (Increment 3.88)

Status: official PLAN plus a DEV/interface implementation slice.
Base bb969ad216b86c2bafb03bc7930d0c3fff3d6789 was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This fills the missing component-interface contract for the already
written VoiceProfile / VoiceRights display constraints, then lands
display-only DEV bindings. Sources: Studio 美术设计功能规划 (voice
domain: 「怎样显示语言、样本净时长、是否允许克隆、撤销与导出不带样本。
不实现 TTS 或克隆管线」), s8e VoiceProfile (描述声线不等于已克隆;
样本是敏感来源; 导出默认不带), s8s (净时长和原时码都留; 声音界面显示
语言/参考净时长; 撤销阻断新任务; TTS不是唱歌), the 3.42 gap audit
(display-only requirements are not a new engine; I-049 / I-050
runtimes stay closed), and the 3.67 inventory.

It is not an I-049 or I-050 runtime, not a Kokoro or CosyVoice
weight download, not a pixel Flutter widget tree, and not a
FoundationApp four-zone rewrite.

## P1 — scope and non-claims

t154u and t170u permit officializing this already-planned leftover
as a Linux/Web interface. They do not authorize downloading
production weights, opening a real inference, HDR/LUT, or glTF
runtime, or claiming real-device, paid-API, or store-release
acceptance.

`VoiceProfileDisplay.present(profile, rights, sampleDurations)`:

- presents already-official VoiceProfile fields: languages,
  description, register/accent/speed intents, `cloningAllowed`,
  `voiceRightsId`, and sample hash *references*
- presents declared sample net duration and original timecode when
  those facts are already supplied as metadata (s8s 「净时长和原时码
  都留」). This increment does not decode audio, run VAD, or invent
  a measured duration
- a missing net duration is marked unknown; claiming a measured
  duration is refused
- displays whether cloning is allowed only when `cloningAllowed` is
  true, a matching VoiceRightsRecord allows `voiceClone`, and the
  record is not revoked or expired. Description of a voice is never
  presented as already cloned
- presents revocation and expiry from the official rights `status`
  (`asserted`, `verified`, `revoked`, `expired`) and does not start
  a new TTS or clone task when revoked
- `exportWithoutSamples` is the default. Including sample bytes
  requires an explicit opt-in and is still refused in this slice
  because I-004 attach and raw sample packaging stay unopened.
  Sample hashes may be listed as references only after opt-in
- refuses to treat TTS as singing (reuse `TTS_IS_NOT_SINGING`)
- does not open I-049 / I-050 runtimes, does not download Kokoro
  or CosyVoice weights, and does not write ProjectDocument.
  `user_version` stays 9
- does not invent a semantic-tree widget API or rewrite
  FoundationApp into finished four-zone chrome
- I-035, I-055, I-059, I-061, FilmCraft mapping, Look/three-view
  preview, and the 3.87 play vocabulary slice are not reopened

## P2 — errors

- `VOICE_NET_DURATION_UNMEASURED` — a caller claims a measured net
  duration, or asks this preview to decode/VAD a sample
- `VOICE_SAMPLE_EXPORT_REQUIRES_OPT_IN` — an export asks to include
  samples without explicit opt-in
- `VOICE_SAMPLE_BYTES_NOT_IN_EXPORT` — raw sample bytes are
  requested; this slice does not package them
- `TTS_IS_NOT_SINGING` — already admitted: TTS is not singing
- `CLONE_INFERENCE_UNAVAILABLE` — already admitted: a clone or TTS
  runtime start is refused here
- `VOICE_PIN_REVOKED` / `CONSENT_REVOKED` — already admitted:
  revoked rights block new tasks
- `DESCRIPTION_IS_NOT_CLONED` — a voice description is presented
  as an already-cloned identity
- `RIGHTS_REQUIRED` — already admitted: cloning is displayed as
  allowed without a matching voiceClone right

## P3 — tests

1. Languages, declared net duration, original timecode, and the
   cloning-allowed flag are presented; a missing duration stays
   unknown and is not invented.
2. `cloningAllowed` without a live `voiceClone` right, or with a
   revoked/expired record, is displayed as not allowed.
3. Description is not presented as already cloned.
4. Default export omits samples; sample-byte packaging is refused
   even after opt-in in this slice; revoked rights refuse a new
   TTS or clone start.
5. TTS-is-not-singing and no I-049 / I-050 runtime start. Frozen
   I-049 / I-050 and I-036 suites are not rewritten.

## P4 — landing

I-036, I-049, and I-050 remain partial. This display slice does
not complete those tasks and does not mark V-014 passed. The I-037
remainingScope sentence 「签名包导入与 FTS 召回仍未打开」 is kept.
Counts stay 0/62/12/13.
