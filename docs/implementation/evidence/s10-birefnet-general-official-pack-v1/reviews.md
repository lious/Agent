# Reviews — s10 birefnet-general@1.0.0 official pack pin (Increment 4.60)

Timezone: Asia/Shanghai (UTC+8).

This increment is pin-and-install only. It does not open a BiRefNet
Linux runtime, does not run official ONNX or CoreML conversion, and
does not invent an IoU median or a fill-review median.

Official upstream is ZhengPeng7/BiRefNet. Official GitHub README
links https://huggingface.co/ZhengPeng7/BiRefNet as the official HF
Model. The official general artifact is `model.safetensors` at
sourceRevision `6a62b7dcfa18a3829087877fb16c8006831e4220` (the
official commit that last changed the file, turning the weights to
FP16), still present and unchanged at official main
`e2bf8e4460fc8fa32bba5ea4d94b3233d367b0e4`. Independent download
and sha256 of that official resolve URL measured
`9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154`
and 444473596 bytes, matching the official X-Linked-ETag / size.
This is not BiRefNet_HR, BiRefNet_lite, BiRefNet-matting, a
third-party GGUF or RMBG-2.0 re-upload, or an unofficial
quantization.

Official MIT LICENSE evidence was recorded from official GitHub
main `847fd9c325820b8b1649306d9f5afe0daf937f39`, termsSha256
`92a7089e0915fc32bc40067560b398f1e6a7a5958abd7d04eda393629a5acefb`.
The official HF card has no LICENSE file. Commercial-grant evidence
stays unknown with `allow_with_warning`. No Studio signature is
forged. The pack is not marked already licensed or granted.

A binary mask is not matting; matting is not background fill. This
pack is the already-planned matting profile, not a LaMa ROI fill
engine and not a MobileSAM intelligent point/box pack.

V-011 official remainingAcceptance stays exactly: 「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」 V-011 stays blocked. I-043 stays
partial. I-043 remainingAcceptance is historically non-empty and is
left unchanged. This increment does not claim I-043 or V-011
passed.

Earlier installed official packs are kept: whisper-base@1.0.0,
demucs-htdemucs@1.0.0, realesrgan-x4plus@1.0.0, kokoro-82m@1.0.0,
cosyvoice2-0.5b@1.0.0, mobilesam-vit-t@1.0.0, and
sam2.1-hiera-tiny@1.0.0.
