# Official model-pack install spike

Installs one official pinned pack through the shared
`packages/studio_model_install` module. This is not a whisper.cpp
inference runtime and not V-009 qualification.

```text
PATH=/workspace/toolchains/flutter/bin:$PATH \
  dart run packages/studio_model_install/bin/install_official_pack.dart \
  --pack whisper-base@1.0.0 \
  --root /workspace/studio-model-packs
```

The pack root must stay outside the git work tree. Weight files must
not be committed.
