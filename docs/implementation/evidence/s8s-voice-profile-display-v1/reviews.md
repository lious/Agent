# Increment 3.88 reviews

## Review 1 — plan binding
The Studio 美术设计功能规划 asked how to display language, sample
net duration, whether cloning is allowed, revocation, and export
without samples, without implementing a TTS or clone pipeline.
s8e already says a voice description is not an already-cloned
identity and that export omits samples by default. s8s already
keeps net duration and original timecode, shows language and
reference net duration in the voice UI, blocks new tasks after
revocation, and states that TTS is not singing. The 3.42 audit
recorded these as display-only requirements, not a new engine.
This increment officializes that interface and does not open
I-049 / I-050 runtimes.

## Review 2 — acceptance gates
Languages and declared net duration / original timecode are
presented. A missing duration stays unknown and is not invented
by decoding or VAD. Cloning is displayed as allowed only with a
live voiceClone right; revoked or expired rights display as not
allowed. Description is not presented as already cloned. Default
export omits samples; raw sample bytes stay refused. Revoked
rights refuse a new TTS or clone start without opening a runtime.
TTS is not singing. documentWrites stays 0. user_version stays 9.

## Review 3 — non-claims
I-036, I-049, and I-050 stay partial. Counts stay 0/62/12/13.
No Kokoro or CosyVoice weight download, no pixel widget tree, no
semantic-tree widget API, and no FoundationApp four-zone rewrite.
I-025 and I-038 stay partial. I-035, I-055, I-059, and I-061 stay
planned. V-006, V-014, V-020, and V-026 stay unmet. Increments
3.74–3.87 are not requalified. I-037 remainingAcceptance stays
empty and the FTS remainingScope sentence is unchanged. I-004
attach stays unopened. Play vocabulary and Look/three-view
preview are not reopened.
