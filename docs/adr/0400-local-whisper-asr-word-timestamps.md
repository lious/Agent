# ADR 0400 — Local Whisper ASR Word Timestamps (7.01)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 7.01
- Baseline tip: `9b07840449fa842d16a7679b39a222f3b9b3969b`

## Context

Phase 6.02 text-based editing needs real word-level timestamps. Cloud ASR /
commercial speech APIs are out of scope. Creators asked for a **local open-source**
Whisper path that feeds `TextBasedEditEngine` and the default workbench captions
panel, with honest Web degradation.

## Decision

1. **Runtime (outside git)**  
   - Python venv: `/workspace/venv-asr` with `faster-whisper` + `numpy`.  
   - Official lightweight weights: `tiny.en` cached under
     `/workspace/models/whisper/` (never committed).  
   - CLI: `tools/local_asr/transcribe_words.py` — ffmpeg → 16 kHz mono PCM →
     Whisper `word_timestamps=True` → JSON
     `{model, language, durationMs, elapsedMs, words:[{text,startMs,endMs,confidence}]}`.  
   - Missing audio / model / runtime returns structured error codes
     (`ASR_AUDIO_MISSING`, `ASR_MODEL_MISSING`, `ASR_RUNTIME_UNAVAILABLE`, …)
     and **never fabricates** tokens.

2. **Web-safe contracts** (`packages/studio_media_cache/lib/local_asr.dart`)  
   - `LocalAsrTranscriber`, `AsrTranscriptionRequest/Result`, `AsrWordToken`,
     `UnavailableLocalAsrTranscriber`, `toWordLevelCaptionBinding()` → 6.02
     `WordLevelCaptionBinding`. Zero `dart:io`.

3. **Desktop IO** (`lib/src/io/local_whisper_asr_transcriber.dart`, exported only
   from `studio_media_cache_io.dart`)  
   - Spawns the CLI via `/workspace/venv-asr/bin/python`, validates monotonic
     starts, maps CLI errors to `AsrTranscriptionResult.failed`.

4. **Workbench**  
   - 「动态字幕 / 粗剪」gains **「本地 Whisper 识别词级字幕」** + status note.  
   - `apps/studio_demo` injects `LocalWhisperAsrTranscriber`;  
     `apps/studio_web` injects `UnavailableLocalAsrTranscriber`.  
   - Successful results write `asrWords` into professional clip config so
     `caption()` prefers real timestamps for 6.02 delete-words.

## Measured local E2E (Asia/Shanghai)

- Synthetic speech: `espeak-ng -w … "hello world studio video editor"`.  
- Model: **faster-whisper `tiny.en`** (CPU int8), weights under
  `/workspace/models/whisper`.  
- Observed run (test log):  
  - `elapsedMs≈795–992`  
  - `durationMs≈3026`  
  - Example tokens:
    `Hello | world, | still | no | vid | in | our | editor.`  
  - Note: TTS + `tiny.en` may mis-hear phrase content; pipeline still returns
    real timestamps and successfully drives `deleteWords` ripple + hash.  
- PyAV/`av.open(metadata_errors=…)` is broken on this Python 3.13 stack; CLI
  therefore **always** decodes via ffmpeg PCM + numpy (no fabricated path).

## Boundaries (honest)

- Not a cloud ASR SaaS; not commercial Whisper licensing advice.  
- Web has no local inference (honest unavailable note).  
- `tiny.en` is English-biased; Chinese accuracy is not claimed.  
- Weights/venv/test WAVs stay **outside** the git tree.  
- Does not modify `packages/studio_motion_fx` or `tools/local_vision/`
  (parallel Increment 7.02 vision track).

## Verification

| Check | Result |
| --- | --- |
| `dart analyze packages/studio_media_cache` + flutter analyze editor/demo/web | **0 issues** |
| `dart test packages/studio_media_cache` (incl. real Whisper E2E) | **all green** |
| `phase7_local_asr_test.dart` | **2/2** |
| editor 定向 professional+motion+workbench+prefab | **187/187** |
| `apps/studio_demo/test` | **41/41** |
| `apps/studio_web/test` | **16/16** |
| Python guards (11 modules) | **46/46** |
| web debug → `/tmp/studio-web-build-7.01` | exit **0** |
| linux debug (`studio_demo`) | exit **0** |
| Web-safe new shared core `dart:io` | **0** |
| `LICENSE.core` / SQLite v9 / 台账 0/62/12/13 / XD 0/8/1/1 | **unchanged** |
| Models / venv / build / test audio committed | **no** |
