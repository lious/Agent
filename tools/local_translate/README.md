# Local open-source caption translation

Increment 9.02 runner for Studio bilingual captions. It reads a caption JSON
file, runs a local open-source neural translator, and writes a
`studio.localCaptionTranslate.v1` bilingual JSON report that
`packages/studio_document` can parse.

This package never performs inference inside the Dart library (and the Dart
library never imports `dart:io`). The Python runner is a Linux-side tool.

## Models, licenses, and cache path

Weights are cached **outside the git repository**:

```
/workspace/models/translate/argos-packages/translate-en_zh-1_9/
/workspace/models/translate/downloads/translate-en_zh-1_9.argosmodel
```

| Asset | Source | License | Notes |
| --- | --- | --- | --- |
| `translate-en_zh-1_9` (~70 MB) | Official [Argos Translate](https://www.argosopentech.com/) package `translate-en_zh` 1.9, served from `https://argos-net.com/v1/translate-en_zh-1_9.argosmodel` | See the package `README.md` (OpenNMT / CTranslate2 community model) | `modelId` is `translate-en_zh-1.9` |

The runner points `ARGOS_PACKAGES_DIR`, `XDG_DATA_HOME`, `XDG_CACHE_HOME`,
and `HF_HOME` at `/workspace/models/translate/`. **Never commit
`.argosmodel` / `.bin` / venv files into git.**

`performsModelInference` is `true` only when Argos Translate actually ran
with an installed official package. Missing runtimes, missing packages, or
unsupported language pairs return a structured error, a non-zero exit code,
and no invented translation.

## Setup

```bash
python3 -m venv /workspace/venv-translate
/workspace/venv-translate/bin/pip install -r tools/local_translate/requirements.txt
```

The first model install can be done by passing `--download-model` once. After
that, offline reruns use only `/workspace/models/translate/`.

## Run

```bash
/workspace/venv-translate/bin/python tools/local_translate/translate_captions.py \
  --input /tmp/captions.json \
  --output /tmp/translated.json \
  --source-lang en \
  --target-lang zh \
  --model-dir /workspace/models/translate
```

Input JSON is an object with `sourceLang`, `targetLang`, and `segments`
(each segment has `id`, `startMs`, `endMs`, `sourceText`, and may pass
through `words`, `manuallyEdited`, `manualFields`, and other protection
flags). The output preserves those fields, adds `translatedText`, and
records `ok`, `performsModelInference`, `engine`, `modelId`, `sourceLang`,
`targetLang`, and `elapsedMs` at the top level.

## End-to-end verification

`run_e2e_verify.sh` will:

1. Write a multi-cue English caption fixture under `/tmp`.
2. Run `translate_captions.py` with the cached official `en->zh` package.
3. Require `performsModelInference == true`, a non-empty `modelId`,
   `sourceLang == "en"`, `targetLang == "zh"`, non-empty CJK in every
   translation, and exact `startMs` / `endMs` preservation.

```bash
tools/local_translate/run_e2e_verify.sh
```

Temporary JSON stays under a `mktemp` directory in `/tmp` and is removed
on exit. It is not part of the repository working tree.
