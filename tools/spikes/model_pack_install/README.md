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

Increment 4.48 also pins and installs `demucs-htdemucs@1.0.0` through
the same shared module (not a Demucs inference runtime and not V-010
qualification):

```text
PATH=/workspace/toolchains/flutter/bin:$PATH   dart run packages/studio_model_install/bin/install_official_pack.dart   --pack demucs-htdemucs@1.0.0   --root /workspace/studio-model-packs
```

Increment 4.50 also pins and installs `realesrgan-x4plus@1.0.0` through
the same shared module (not a RealESRGAN/ncnn inference runtime and not
V-013 qualification):

```text
PATH=/workspace/toolchains/flutter/bin:$PATH \
  dart run packages/studio_model_install/bin/install_official_pack.dart \
  --pack realesrgan-x4plus@1.0.0 \
  --root /workspace/studio-model-packs
```

Increment 4.52 also pins and installs `kokoro-82m@1.0.0` through
the same shared module (not a Kokoro inference runtime, not a
sherpa-onnx / eSpeak pack, and not V-014 qualification):

```text
PATH=/workspace/toolchains/flutter/bin:$PATH \
  dart run packages/studio_model_install/bin/install_official_pack.dart \
  --pack kokoro-82m@1.0.0 \
  --root /workspace/studio-model-packs
```

Increment 4.54 also pins and installs `cosyvoice2-0.5b@1.0.0` (the official
FunAudioLLM/CosyVoice2-0.5B snapshot) through the same shared module
(not a CosyVoice inference runtime, not CosyVoice-ttsfrd, not
CosyVoice3 / OpenVoiceV2, and not V-015 qualification):

```text
PATH=/workspace/toolchains/flutter/bin:$PATH \
  dart run packages/studio_model_install/bin/install_official_pack.dart \
  --pack cosyvoice2-0.5b@1.0.0 \
  --root /workspace/studio-model-packs
```

Increment 4.55 officializes the already-planned s8s Linux CosyVoice2
run path for that already-installed pack. It does not re-download the
snapshot. See `tools/spikes/cosyvoice/` and
`docs/studio/spec/s10-cosyvoice2-0.5b-linux-runtime-v1.md`. This is
not V-015 qualification, not CosyVoice-ttsfrd, and not a new
CosyVoice3 / OpenVoiceV2 pack id.


Increment 4.56 also pins and installs `mobilesam-vit-t@1.0.0` (the official
ChaoningZhang/MobileSAM `weights/mobile_sam.pt` vit_t checkpoint) through
the same shared module (not a MobileSAM inference runtime, not an
ONNX/CoreML conversion, not SAM 2 / BiRefNet / LaMa, and not V-011
qualification):

```text
PATH=/workspace/toolchains/flutter/bin:$PATH \
  dart run packages/studio_model_install/bin/install_official_pack.dart \
  --pack mobilesam-vit-t@1.0.0 \
  --root /workspace/studio-model-packs
```


Increment 4.57 officializes the already-planned s6b / s8o Linux MobileSAM
vit_t run path for that already-installed pack. It does not re-download
the checkpoint. See `tools/spikes/mobilesam/` and
`docs/studio/spec/s10-mobilesam-vit-t-linux-runtime-v1.md`. This is not
V-011 qualification, not an official-ONNX-as-complete-encoder claim, and
not a SAM 2 / BiRefNet / LaMa pin.

