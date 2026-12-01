/// Official Studio pack identities. Already-official s8o ids are
/// restated; newly bound ids are derived only from names already
/// written in s8o / s8r / s8s / s8t. RNNoise has no pack id.
library;

/// s8o 智能Mask
const packMobilesamVitT = 'mobilesam-vit-t@1.0.0';

/// s8o 记忆追踪
const packSam21HieraTiny = 'sam2.1-hiera-tiny@1.0.0';

/// s8o 抠图
const packBirefnetGeneral = 'birefnet-general@1.0.0';

/// s8o 智能图像擦除
const packLamaBig = 'lama-big@1.0.0';

/// s8o 人声分离
const packDemucsHtdemucs = 'demucs-htdemucs@1.0.0';

/// s8o / s8r Whisper base
const packWhisperBase = 'whisper-base@1.0.0';

/// s8o / s8t RealESRGAN_x4plus
const packRealesrganX4plus = 'realesrgan-x4plus@1.0.0';

/// s8s Kokoro-82M v1.0
const packKokoro82m = 'kokoro-82m@1.0.0';

/// s8s CosyVoice2-0.5B
const packCosyvoice20p5b = 'cosyvoice2-0.5b@1.0.0';

/// s8o DeepFilterNet3 (advanced denoise). Not required by I-047 denoise State.
const packDeepfilternet3 = 'deepfilternet3@1.0.0';

/// s8o SCUNet color_real_psnr. Not required by I-048 RealESRGAN preview.
const packScunetColorRealPsnr = 'scunet-color-real-psnr@1.0.0';

/// s8s CosyVoice3-0.5B-2512. Not required by I-050 CosyVoice2 execute.
const packCosyvoice30p5b2512 = 'cosyvoice3-0.5b-2512@1.0.0';

/// s8s OpenVoiceV2. Increment 3.80 binds OpenVoiceConversionJob.convert.
const packOpenvoiceV2 = 'openvoice-v2@1.0.0';

/// s10 Qwen3-1.7B. Increment 3.80 binds EditAgentSession.proposeEditCommands.
const packQwen317b = 'qwen3-1.7b@1.0.0';

/// s8d / s6b / V-016 ACE-Step 1.5 official main snapshot (turbo + LM 1.7B).
const packAcestep15 = 'acestep-1.5@1.0.0';

/// s8d / s6b / V-018 official YuE2 combination (YuE2-3B + YuE2-Vae).
const packYue23b = 'yue2-3b@1.0.0';
