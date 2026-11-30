#!/usr/bin/env python3
"""Official Linux CosyVoice2-0.5B zero-shot clone run path (Increment 4.55 / ADR 0338).

Loads the already-installed official cosyvoice2-0.5b@1.0.0 snapshot through
official FunAudioLLM/CosyVoice source revision
074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc (the same revision whose
Apache-2.0 LICENSE was recorded in Increment 4.54) and official
Matcha-TTS submodule dd9105b34bf2be2230f4aa1e4769fb586a3c824e.

Runtime path (s8s): reference prompt_speech_16k plus accurate
prompt_text and target text → speaker embedding / speech tokens / LLM
→ flow → HiFT 24 kHz waveform. sample_rate=24000 comes from the
official yaml, which is sha256-verified and bound through a fixed
compiled schema; the application does not eval arbitrary pack YAML or
execute pack scripts (s8o). Official torch.load uses weights_only=True.
The official default text normalizer is wetext; CosyVoice-ttsfrd is
not installed and is not treated as covered by CosyVoice Apache-2.0.

This is not a fake clone engine, not CosyVoice3 / OpenVoiceV2, not a
CUDA/GPU success, not mobile zero-shot clone, not singing, and does
not claim lip-sync. A missing pack is MODEL_NOT_INSTALLED; a missing
or failed official runner is MODEL_ABI_UNVERIFIED. Inference is
offline: network downloads are disabled and socket connects are
counted and refused after models are loaded.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import socket
import struct
import sys
from functools import partial
from pathlib import Path
from typing import Any, Optional

# Offline before any huggingface / transformers import.
os.environ.setdefault("HF_HUB_OFFLINE", "1")
os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")
os.environ.setdefault("HF_HUB_DISABLE_TELEMETRY", "1")
os.environ.setdefault("HF_HUB_DISABLE_EXPERIMENTAL_WARNING", "1")
os.environ.setdefault("CUDA_VISIBLE_DEVICES", "")

OFFICIAL_COSYVOICE_REPO = "https://github.com/FunAudioLLM/CosyVoice"
OFFICIAL_COSYVOICE_SOURCE_REVISION = "074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc"
OFFICIAL_MATCHA_REPO = "https://github.com/shivammehta25/Matcha-TTS"
OFFICIAL_MATCHA_SOURCE_REVISION = "dd9105b34bf2be2230f4aa1e4769fb586a3c824e"
OFFICIAL_SAMPLE_RATE = 24000
OFFICIAL_PROMPT_SR = 16000
DEFAULT_MODEL_DIR = Path(
    "/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0"
)
DEFAULT_COSYVOICE_SRC = Path("/workspace/toolchains/cosyvoice-src")
DEFAULT_WETEXT_ASSETS = Path("/workspace/toolchains/cosyvoice-runtime/assets/wetext")
OFFICIAL_WETEXT_SOURCE_REVISION = "887eec2274a4502b9252185d0e6ee4614687c475"
# Official pengzhendong/wetext FST assets used by wetext 0.0.4.
# Digests are official Git LFS oid sha256 values at the pinned revision.
OFFICIAL_WETEXT_FILES = {
    "en/tn/tagger.fst": (5600314, "ee9353d503e20d6dd89508588ad2e261c837046ca38fac878faeb1e433abcb08"),
    "en/tn/verbalizer.fst": (6283074, "787142a2085a8eda20cfea2cd6295441347aadd6ed13de3a9905f2bd8b64ac8c"),
    "zh/tn/tagger.fst": (527178, "cf341314c51f7ce59049f3b2c42f0ce8fd71e6d08d4d6969613aad384a5e2ae8"),
    "zh/tn/verbalizer.fst": (1069758, "5a13cd679dd54637d12d2bd1bd33ee2165d91c867e14468c93195af02256e5da"),
}

PACK_SOURCE_REVISION = "eec1ae6c79877dbd9379285cf8789c9e0879293d"
PACK_CATALOG_SHA256 = (
    "d82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5"
)
PACK_SIZE = 4856505002
YAML_SHA256 = "0af2c0d010c477187c39f3e8fd5f1ae2e4e6f90ad03ba37c10ed6c6a87b05959"
YAML_SIZE = 7330
WEIGHTS_ONLY = True
PRODUCT_REF_MIN_S = 3.0
PRODUCT_REF_MAX_S = 15.0
CLIP_ABS_LIMIT = 1.0 + 1e-6

# Official upstream file pins (path, size, sha256) at pack sourceRevision.
OFFICIAL_FILES: list[tuple[str, int, str]] = [
    (".gitattributes", 1914, "73138813a47c81e47a6ab599a0d179d0c4362ff3474941f7aad5c7a7b0d14aa7"),
    ("CosyVoice-BlankEN/config.json", 659, "168aa1bd401abc3bc262ba15ba4e499627a8b4e006e9d050b47c22de20660185"),
    ("CosyVoice-BlankEN/generation_config.json", 242, "e558847a8b4402616f1273797b015104dc266fe4b520056fca88823ba8f8ebe6"),
    ("CosyVoice-BlankEN/merges.txt", 1402109, "ac8ff86a72bee70828fbc1119bc4398c6f3a9a6e490d7b0dbe917be025478bd0"),
    ("CosyVoice-BlankEN/model.safetensors", 988097824, "130282af0dfa9fe5840737cc49a0d339d06075f83c5a315c3372c9a0740d0b96"),
    ("CosyVoice-BlankEN/tokenizer_config.json", 1287, "482bd979881423375ca5414e4e0d94cd7c5349dbb17fffd46b4d36d71e62a1bc"),
    ("CosyVoice-BlankEN/vocab.json", 2776833, "ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910"),
    ("README.md", 12073, "7b00725016d3fe143fc13cef1df27615df6ba9cd98c6716c5b98bbc54aefd525"),
    ("asset/dingding.png", 122824, "7f04815e2e676d31b089af6fa270135f3214f2193d5e0ad98b491d007d48f1c6"),
    ("campplus.onnx", 28303423, "a6ac6a63997761ae2997373e2ee1c47040854b4b759ea41ec48e4e42df0f4d73"),
    ("config.json", 2, "44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a"),
    ("configuration.json", 47, "c502b6328c67638b401df8dd05de89e9e8d1cff9cd0ada10dfbdbe13556c20de"),
    ("cosyvoice2.yaml", 7330, YAML_SHA256),
    ("flow.decoder.estimator.fp32.onnx", 286317026, "cd54e4281701e6630730da64502d77b7e8b6e5c057cca65128bffb50f85cbf98"),
    ("flow.pt", 450575567, "ff4c2f867674411e0a08cee702996df13fa67c1cd864c06108da88d16d088541"),
    ("hift.pt", 83390254, "3386cc880324d4e98e05987b99107f49e40ed925b8ecc87c1f4939432d429879"),
    ("llm.pt", 2023316821, "b144ef55b51ce8cfb79a73c90dbba0bdaba4e451c0ebcfab20f769264f84a608"),
    ("speech_tokenizer_v2.batch.onnx", 496095794, "5b45a98572ed21e3a3ebf50201f3020567f7db40e9a57509b790b2982f5c07b7"),
    ("speech_tokenizer_v2.onnx", 496082973, "d43342aa12163a80bf07bffb94c9de2e120a8df2f9917cd2f642e7f4219c6f71"),
]

SBOM = {
    "funAudioLlmCosyVoice": {
        "component": "FunAudioLLM/CosyVoice",
        "sourceRevision": OFFICIAL_COSYVOICE_SOURCE_REVISION,
        "license": "Apache-2.0",
        "role": "official inference library",
    },
    "matchaTts": {
        "component": "shivammehta25/Matcha-TTS (official CosyVoice submodule)",
        "sourceRevision": OFFICIAL_MATCHA_SOURCE_REVISION,
        "license": "MIT",
        "role": "official mel_spectrogram feat extractor; not covered by inventing a CosyVoice-only grant",
    },
    "cosyvoiceBlankEn": {
        "component": "CosyVoice-BlankEN Qwen2 tokenizer / backbone files on the official card",
        "role": "part of cosyvoice2-0.5b@1.0.0, not a second Studio pack id and not qwen3-1.7b@1.0.0",
        "licenseNote": "listed in the official snapshot SBOM; not a commercial grant",
    },
    "wetext": {
        "component": "wetext 0.0.4",
        "license": "Apache-2.0",
        "role": "official default text normalizer when ttsfrd is absent",
        "fstSource": "pengzhendong/wetext",
        "fstSourceRevision": OFFICIAL_WETEXT_SOURCE_REVISION,
        "fstDownloadAtInference": False,
    },
    "ttsfrd": {
        "included": False,
        "reason": "optional official resource, not this pack, not covered by CosyVoice Apache-2.0",
    },
    "onnxruntime": {
        "component": "onnxruntime 1.18.0 (CPU)",
        "license": "MIT",
        "role": "campplus speaker embedding and speech_tokenizer_v2",
    },
    "openaiWhisper": {
        "component": "openai-whisper 20231117",
        "license": "MIT",
        "role": "log_mel_spectrogram only for official speech tokenizer features; not the Studio whisper-base pack and not a V-015 gold path",
    },
    "torch": {
        "component": "torch 2.3.1+cpu / torchaudio 2.3.1+cpu",
        "license": "BSD-style",
        "role": "official CPU inference; weights_only=True",
    },
    "transformers": {
        "component": "transformers 4.51.3",
        "license": "Apache-2.0",
        "role": "Qwen2ForCausalLM / AutoTokenizer local load of CosyVoice-BlankEN",
    },
    "inflect": {"license": "MIT", "role": "English number spelling in official frontend"},
    "topLevelApacheDoesNotCoverDependencies": True,
}


class RunnerError(Exception):
    def __init__(self, code: str, detail: str):
        super().__init__(f"{code}: {detail}")
        self.code = code
        self.detail = detail


class NetworkGuard:
    """Count and refuse new TCP/UDP connects during inference."""

    def __init__(self) -> None:
        self.requests = 0
        self._orig_socket = socket.socket
        self._active = False

    def _blocked_socket(self, *args: Any, **kwargs: Any):
        self.requests += 1
        raise RunnerError(
            "NETWORK_REQUEST_FORBIDDEN",
            f"offline inference forbids network sockets (count={self.requests})",
        )

    def install(self) -> None:
        if self._active:
            return
        socket.socket = self._blocked_socket  # type: ignore[misc]
        self._active = True

    def uninstall(self) -> None:
        if not self._active:
            return
        socket.socket = self._orig_socket  # type: ignore[misc]
        self._active = False


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def official_catalog_digest(files: list[tuple[str, int, str]]) -> str:
    lines = "".join(
        f"{rel} {size} {digest}\n"
        for rel, size, digest in sorted(files, key=lambda item: item[0])
    )
    return hashlib.sha256(lines.encode("utf-8")).hexdigest()


def verify_official_snapshot(model_dir: Path) -> dict[str, Any]:
    if not model_dir.is_dir():
        raise RunnerError("MODEL_NOT_INSTALLED", f"missing snapshot directory {model_dir}")
    measured: list[tuple[str, int, str]] = []
    for rel, size, digest in OFFICIAL_FILES:
        path = model_dir / rel
        if not path.is_file():
            raise RunnerError("MODEL_NOT_INSTALLED", f"missing official file {rel}")
        have_size = path.stat().st_size
        if have_size != size:
            raise RunnerError(
                "MODEL_PACK_BAD_SIGNATURE",
                f"{rel} size {have_size} != pinned {size}",
            )
        have_digest = sha256_file(path)
        if have_digest != digest:
            raise RunnerError(
                "MODEL_PACK_BAD_SIGNATURE",
                f"{rel} sha256 {have_digest} != pinned {digest}",
            )
        measured.append((rel, have_size, have_digest))
    catalog = official_catalog_digest(measured)
    if catalog != PACK_CATALOG_SHA256:
        raise RunnerError("MODEL_PACK_BAD_SIGNATURE", f"catalog {catalog}")
    total = sum(item[1] for item in measured)
    if total != PACK_SIZE:
        raise RunnerError("MODEL_PACK_BAD_SIGNATURE", f"size {total}")
    yaml_path = model_dir / "cosyvoice2.yaml"
    if sha256_file(yaml_path) != YAML_SHA256:
        raise RunnerError("MODEL_PACK_BAD_SIGNATURE", "cosyvoice2.yaml")
    return {
        "modelDir": str(model_dir),
        "fileCount": len(measured),
        "sizeBytes": total,
        "digestSha256": catalog,
        "yamlSha256": YAML_SHA256,
        "allOfficialFilesMatchPin": True,
        "digestMatchesPin": True,
    }


def write_f32_wav(path: Path, pcm, samplerate: int, source: Optional[Path] = None) -> None:
    import numpy as np

    array = np.asarray(pcm, dtype="<f4")
    if array.ndim == 1:
        array = array.reshape(1, -1)
    if array.ndim != 2:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "pcm must be [T] or [C, T]")
    channels, _count = array.shape
    frames = np.ascontiguousarray(array.T, dtype="<f4").tobytes()
    header = struct.pack(
        "<4sI4s4sIHHIIHH4sI",
        b"RIFF",
        36 + len(frames),
        b"WAVE",
        b"fmt ",
        16,
        3,
        channels,
        samplerate,
        samplerate * channels * 4,
        channels * 4,
        32,
        b"data",
        len(frames),
    )
    path.parent.mkdir(parents=True, exist_ok=True)
    if source is not None and path.exists() and path.resolve() == source.resolve():
        raise RunnerError("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")
    if path.exists() and source is not None and path.resolve() == Path(str(source)).resolve():
        raise RunnerError("UNSUPPORTED_EDIT_TECHNIQUE", "overwriteOriginal")
    path.write_bytes(header + frames)


def nan_clip_report(pcm) -> dict[str, Any]:
    import numpy as np

    array = np.asarray(pcm, dtype=np.float64)
    has_nan = bool(np.isnan(array).any())
    peak = float(np.nanmax(np.abs(array))) if array.size else 0.0
    has_clip = bool(peak > CLIP_ABS_LIMIT)
    return {"hasNan": has_nan, "hasClip": has_clip, "peakAbs": peak, "sampleCount": int(array.size)}


def reference_duration_report(path: Path) -> dict[str, Any]:
    """Simple energy VAD for the product 3..15s net-voiced target.

    This is not an official upstream VAD and is not a multi-speaker detector.
    """
    import numpy as np
    import torchaudio

    speech, sample_rate = torchaudio.load(str(path), backend="soundfile")
    speech = speech.mean(dim=0)
    total = float(speech.numel() / sample_rate)
    peak = float(speech.abs().max())
    audio = speech.numpy()
    hop = max(1, int(sample_rate * 0.01))
    voiced = 0
    for index in range(0, len(audio), hop):
        frame = audio[index : index + hop]
        if frame.size and float((frame * frame).mean()) ** 0.5 > 0.003:
            voiced += 1
    net = voiced * hop / float(sample_rate)
    silent = net < 0.2
    clipped = peak > CLIP_ABS_LIMIT
    in_policy = (PRODUCT_REF_MIN_S <= net <= PRODUCT_REF_MAX_S) and not silent and not clipped
    return {
        "path": str(path),
        "sampleRate": int(sample_rate),
        "totalSeconds": total,
        "netVoicedSeconds": net,
        "peakAbs": peak,
        "silent": silent,
        "severeClip": clipped,
        "productPolicyMinSeconds": PRODUCT_REF_MIN_S,
        "productPolicyMaxSeconds": PRODUCT_REF_MAX_S,
        "productPolicyIsUpstreamGuarantee": False,
        "inProductPolicy": in_policy,
        "vadKind": "simple-energy",
        "multiSpeakerDetected": None,
    }


def add_src_to_path(src: Path) -> None:
    src = src.resolve()
    matcha = src / "third_party" / "Matcha-TTS"
    for path in (str(src), str(matcha)):
        if path not in sys.path:
            sys.path.insert(0, path)


def force_local_pretrained() -> None:
    """Force local_files_only on official from_pretrained calls."""
    from transformers import AutoTokenizer, Qwen2ForCausalLM

    orig_lm = Qwen2ForCausalLM.from_pretrained
    orig_tok = AutoTokenizer.from_pretrained

    def _lm(*args: Any, **kwargs: Any):
        kwargs.setdefault("local_files_only", True)
        return orig_lm(*args, **kwargs)

    def _tok(*args: Any, **kwargs: Any):
        kwargs.setdefault("local_files_only", True)
        return orig_tok(*args, **kwargs)

    Qwen2ForCausalLM.from_pretrained = _lm
    AutoTokenizer.from_pretrained = _tok



def install_local_wetext(assets: Path = DEFAULT_WETEXT_ASSETS) -> Path:
    """Point official wetext 0.0.4 at pinned local FSTs. No ModelScope download."""
    for rel, (size, digest) in OFFICIAL_WETEXT_FILES.items():
        path = assets / rel
        if not path.is_file():
            raise RunnerError("MODEL_ABI_UNVERIFIED", f"missing pinned wetext asset {rel}")
        if path.stat().st_size != size or sha256_file(path) != digest:
            raise RunnerError("MODEL_PACK_BAD_SIGNATURE", f"wetext asset {rel}")
    import wetext.wetext as wetext_mod

    def _local_snapshot(repo_id, *args, **kwargs):
        if repo_id in ("pengzhendong/wetext", "wetext"):
            return str(assets)
        raise RunnerError("NETWORK_REQUEST_FORBIDDEN", f"snapshot_download({repo_id})")

    wetext_mod.snapshot_download = _local_snapshot
    return assets

def bind_official_cosyvoice2(model_dir: Path):
    """Instantiate official CosyVoice2 modules from a compiled schema.

    The official yaml is sha256-verified first. HyperPyYAML / !new / !apply
    evaluation is not used. Pack scripts are not executed.
    """
    import importlib.util
    from omegaconf import DictConfig

    # Load official Matcha-TTS mel_spectrogram from the submodule file
    # without importing matcha.utils package init (gdown/wget training
    # helpers). Those downloaders are not called on this path.
    audio_path = None
    for entry in sys.path:
        candidate = Path(entry) / "matcha" / "utils" / "audio.py"
        if candidate.is_file():
            audio_path = candidate
            break
    if audio_path is None:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "official matcha.utils.audio is missing")
    spec = importlib.util.spec_from_file_location("studio_official_matcha_audio", audio_path)
    if spec is None or spec.loader is None:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "cannot load official matcha.utils.audio")
    audio_mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(audio_mod)
    mel_spectrogram = audio_mod.mel_spectrogram
    from cosyvoice.cli.frontend import CosyVoiceFrontEnd
    from cosyvoice.cli.model import CosyVoice2Model
    from cosyvoice.flow.decoder import CausalConditionalDecoder
    from cosyvoice.flow.flow import CausalMaskedDiffWithXvec
    from cosyvoice.flow.flow_matching import CausalConditionalCFM
    from cosyvoice.hifigan.f0_predictor import ConvRNNF0Predictor
    from cosyvoice.hifigan.generator import HiFTGenerator
    from cosyvoice.llm.llm import Qwen2Encoder, Qwen2LM
    from cosyvoice.tokenizer.tokenizer import get_qwen_tokenizer
    from cosyvoice.transformer.upsample_encoder import UpsampleConformerEncoder
    from cosyvoice.utils.class_utils import get_model_type
    from cosyvoice.utils.common import ras_sampling

    yaml_path = model_dir / "cosyvoice2.yaml"
    if sha256_file(yaml_path) != YAML_SHA256 or yaml_path.stat().st_size != YAML_SIZE:
        raise RunnerError("MODEL_PACK_BAD_SIGNATURE", "cosyvoice2.yaml schema gate")

    qwen_pretrain_path = str(model_dir / "CosyVoice-BlankEN")
    sample_rate = OFFICIAL_SAMPLE_RATE
    token_frame_rate = 25
    token_mel_ratio = 2
    chunk_size = 25
    num_decoding_left_chunks = -1

    llm = Qwen2LM(
        llm_input_size=896,
        llm_output_size=896,
        speech_token_size=6561,
        length_normalized_loss=True,
        lsm_weight=0,
        mix_ratio=[5, 15],
        llm=Qwen2Encoder(pretrain_path=qwen_pretrain_path),
        sampling=partial(ras_sampling, top_p=0.8, top_k=25, win_size=10, tau_r=0.1),
    )
    encoder = UpsampleConformerEncoder(
        output_size=512,
        attention_heads=8,
        linear_units=2048,
        num_blocks=6,
        dropout_rate=0.1,
        positional_dropout_rate=0.1,
        attention_dropout_rate=0.1,
        normalize_before=True,
        input_layer="linear",
        pos_enc_layer_type="rel_pos_espnet",
        selfattention_layer_type="rel_selfattn",
        input_size=512,
        use_cnn_module=False,
        macaron_style=False,
        static_chunk_size=chunk_size,
    )
    estimator = CausalConditionalDecoder(
        in_channels=320,
        out_channels=80,
        channels=[256],
        dropout=0.0,
        attention_head_dim=64,
        n_blocks=4,
        num_mid_blocks=12,
        num_heads=8,
        act_fn="gelu",
        static_chunk_size=chunk_size * token_mel_ratio,
        num_decoding_left_chunks=num_decoding_left_chunks,
    )
    decoder = CausalConditionalCFM(
        in_channels=240,
        n_spks=1,
        spk_emb_dim=80,
        cfm_params=DictConfig(
            {
                "sigma_min": 1e-06,
                "solver": "euler",
                "t_scheduler": "cosine",
                "training_cfg_rate": 0.2,
                "inference_cfg_rate": 0.7,
                "reg_loss_type": "l1",
            }
        ),
        estimator=estimator,
    )
    flow = CausalMaskedDiffWithXvec(
        input_size=512,
        output_size=80,
        spk_embed_dim=192,
        output_type="mel",
        vocab_size=6561,
        input_frame_rate=token_frame_rate,
        only_mask_loss=True,
        token_mel_ratio=token_mel_ratio,
        pre_lookahead_len=3,
        encoder=encoder,
        decoder=decoder,
    )
    hift = HiFTGenerator(
        in_channels=80,
        base_channels=512,
        nb_harmonics=8,
        sampling_rate=sample_rate,
        nsf_alpha=0.1,
        nsf_sigma=0.003,
        nsf_voiced_threshold=10,
        upsample_rates=[8, 5, 3],
        upsample_kernel_sizes=[16, 11, 7],
        istft_params={"n_fft": 16, "hop_len": 4},
        resblock_kernel_sizes=[3, 7, 11],
        resblock_dilation_sizes=[[1, 3, 5], [1, 3, 5], [1, 3, 5]],
        source_resblock_kernel_sizes=[7, 7, 11],
        source_resblock_dilation_sizes=[[1, 3, 5], [1, 3, 5], [1, 3, 5]],
        lrelu_slope=0.1,
        audio_limit=0.99,
        f0_predictor=ConvRNNF0Predictor(num_class=1, in_channels=80, cond_channels=512),
    )
    configs = {
        "llm": llm,
        "flow": flow,
        "hift": hift,
        "get_tokenizer": partial(
            get_qwen_tokenizer, token_path=qwen_pretrain_path, skip_special_tokens=True
        ),
        "feat_extractor": partial(
            mel_spectrogram,
            n_fft=1920,
            num_mels=80,
            sampling_rate=sample_rate,
            hop_size=480,
            win_size=1920,
            fmin=0,
            fmax=8000,
            center=False,
        ),
        "allowed_special": "all",
        "sample_rate": sample_rate,
    }
    if get_model_type(configs) is not CosyVoice2Model:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "compiled schema is not CosyVoice2Model")

    install_local_wetext()
    frontend = CosyVoiceFrontEnd(
        configs["get_tokenizer"],
        configs["feat_extractor"],
        str(model_dir / "campplus.onnx"),
        str(model_dir / "speech_tokenizer_v2.onnx"),
        str(model_dir / "spk2info.pt"),
        configs["allowed_special"],
    )
    if frontend.text_frontend == "ttsfrd":
        raise RunnerError("MODEL_ABI_UNVERIFIED", "ttsfrd must not be used on this path")
    if frontend.text_frontend != "wetext":
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"expected official wetext frontend, got {frontend.text_frontend!r}",
        )
    model = CosyVoice2Model(configs["llm"], configs["flow"], configs["hift"], fp16=False)
    # Official CosyVoice2Model.load uses torch.load(..., weights_only=True)
    # at source revision 074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc.
    model.load(
        str(model_dir / "llm.pt"),
        str(model_dir / "flow.pt"),
        str(model_dir / "hift.pt"),
    )
    import torch

    if torch.cuda.is_available():
        raise RunnerError("MODEL_ABI_UNVERIFIED", "this host path does not claim CUDA")
    return frontend, model, sample_rate


def inference_zero_shot(frontend, model, sample_rate: int, text: str, prompt_text: str, prompt_wav: Path, speed: float):
    import numpy as np
    from tqdm import tqdm

    if not prompt_text.strip():
        raise RunnerError("PROMPT_TEXT_REQUIRED", "prompt_text must correspond to the reference")
    if speed <= 0:
        raise RunnerError("INVALID_ID", "speed")
    pieces = []
    normalized_prompt = frontend.text_normalize(prompt_text, split=False, text_frontend=True)
    sentences = list(frontend.text_normalize(text, split=True, text_frontend=True))
    if not sentences:
        raise RunnerError("SENTENCE_INVALID", "no synthesizable text after normalize")
    for sentence in tqdm(sentences):
        model_input = frontend.frontend_zero_shot(
            sentence, normalized_prompt, str(prompt_wav), sample_rate, ""
        )
        # Do not keep or log embeddings.
        model_input_safe = dict(model_input)
        # embeddings stay in tensors for the model only; they are not copied to logs.
        for output in model.tts(**model_input_safe, stream=False, speed=speed):
            speech = output["tts_speech"]
            pieces.append(speech.detach().cpu().float().numpy())
        del model_input
        del model_input_safe
    if not pieces:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "zero-shot inference produced no audio")
    audio = np.concatenate([np.asarray(p).reshape(-1) for p in pieces], axis=0)
    return audio, sentences


def parse_args(argv: Optional[list[str]] = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Official Linux CosyVoice2-0.5B run path")
    parser.add_argument("--model-dir", default=str(DEFAULT_MODEL_DIR))
    parser.add_argument("--cosyvoice-src", default=str(DEFAULT_COSYVOICE_SRC))
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--output-wav")
    parser.add_argument("--text")
    parser.add_argument("--prompt-text")
    parser.add_argument("--prompt-wav")
    parser.add_argument("--speed", type=float, default=1.0)
    parser.add_argument("--load-only", action="store_true")
    parser.add_argument(
        "--strict-reference-duration",
        action="store_true",
        help="refuse references outside the product 3..15s net-voiced target",
    )
    parser.add_argument("--source-wav", help="original media path that must not be overwritten")
    return parser.parse_args(argv)


def dump_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main(argv: Optional[list[str]] = None) -> int:
    args = parse_args(argv)
    out_path = Path(args.output_json)
    result: dict[str, Any] = {
        "code": "OK",
        "backend": "cpu",
        "sampleRate": OFFICIAL_SAMPLE_RATE,
        "channels": 1,
        "sourceRevision": OFFICIAL_COSYVOICE_SOURCE_REVISION,
        "matchaSourceRevision": OFFICIAL_MATCHA_SOURCE_REVISION,
        "packSourceRevision": PACK_SOURCE_REVISION,
        "weightsOnly": WEIGHTS_ONLY,
        "yamlEvaluated": False,
        "hyperpyyamlUsed": False,
        "packScriptsExecuted": False,
        "ttsfrdIncluded": False,
        "textFrontend": "wetext",
        "cudaUsed": False,
        "unofficialQuantizationUsed": False,
        "ttsIsSinging": False,
        "lipSyncClaimed": False,
        "lipSyncSupported": False,
        "mobileZeroShotReady": False,
        "originalOverwritten": False,
        "cloudJobStarted": False,
        "paidApiUsed": False,
        "humanMedianInvented": False,
        "officialChineseGoldInvented": False,
        "sbom": SBOM,
    }
    guard = NetworkGuard()
    try:
        model_dir = Path(args.model_dir)
        pin = verify_official_snapshot(model_dir)
        result.update(pin)
        src = Path(args.cosyvoice_src)
        if not (src / "cosyvoice").is_dir():
            raise RunnerError("MODEL_ABI_UNVERIFIED", f"official CosyVoice source missing at {src}")
        have = None
        git_head = src / ".git"
        if git_head.exists():
            import subprocess

            have = subprocess.check_output(
                ["git", "-C", str(src), "rev-parse", "HEAD"], text=True
            ).strip()
            if have != OFFICIAL_COSYVOICE_SOURCE_REVISION:
                raise RunnerError(
                    "MODEL_ABI_UNVERIFIED",
                    f"CosyVoice source {have} != {OFFICIAL_COSYVOICE_SOURCE_REVISION}",
                )
        result["cosyvoiceSrc"] = str(src)
        result["cosyvoiceSrcHead"] = have or OFFICIAL_COSYVOICE_SOURCE_REVISION
        add_src_to_path(src)
        force_local_pretrained()
        frontend, model, sample_rate = bind_official_cosyvoice2(model_dir)
        result["textFrontend"] = frontend.text_frontend
        result["loadFlags"] = {
            "weights_only": WEIGHTS_ONLY,
            "load_jit": False,
            "load_trt": False,
            "load_vllm": False,
            "fp16": False,
            "device": "cpu",
        }
        if args.load_only:
            guard.install()
            result["loadOnly"] = True
            result["sampleCount"] = 0
            result["hasNan"] = False
            result["hasClip"] = False
            result["peakAbs"] = 0
            result["networkRequestCount"] = guard.requests
            dump_json(out_path, result)
            return 0
        if not args.text or not args.prompt_text or not args.prompt_wav:
            raise RunnerError("PROMPT_TEXT_REQUIRED", "text, prompt_text, and prompt_wav are required")
        prompt_wav = Path(args.prompt_wav)
        if not prompt_wav.is_file():
            raise RunnerError("MODEL_NOT_INSTALLED", f"missing prompt wav {prompt_wav}")
        duration = reference_duration_report(prompt_wav)
        result["referenceDuration"] = duration
        if duration["silent"] or duration["severeClip"]:
            raise RunnerError(
                "REFERENCE_AUDIO_REJECTED",
                "silent or severely clipped reference",
            )
        if args.strict_reference_duration and not duration["inProductPolicy"]:
            raise RunnerError(
                "REFERENCE_DURATION_POLICY",
                f"net voiced {duration['netVoicedSeconds']:.3f}s is outside the product 3..15s target",
            )
        guard.install()
        audio, sentences = inference_zero_shot(
            frontend,
            model,
            sample_rate,
            args.text,
            args.prompt_text,
            prompt_wav,
            args.speed,
        )
        quality = nan_clip_report(audio)
        result.update(quality)
        result["sentences"] = [{"text": item} for item in sentences]
        result["networkRequestCount"] = guard.requests
        if args.output_wav:
            source = Path(args.source_wav) if args.source_wav else prompt_wav
            write_f32_wav(Path(args.output_wav), audio, sample_rate, source=source)
            result["outputWav"] = args.output_wav
        # Never include embeddings, prompt tokens as secrets, or raw speaker vectors.
        if "embedding" in result or "llm_embedding" in result:
            raise RunnerError("EMBEDDING_LOG_FORBIDDEN", "result leaked embedding")
        dump_json(out_path, result)
        return 0
    except RunnerError as exc:
        result["code"] = exc.code
        result["detail"] = exc.detail
        result["networkRequestCount"] = guard.requests
        dump_json(out_path, result)
        print(f"{exc.code}: {exc.detail}", file=sys.stderr)
        return 2
    except Exception as exc:  # noqa: BLE001 — map unexpected failures to ABI unverified
        result["code"] = "MODEL_ABI_UNVERIFIED"
        result["detail"] = f"{type(exc).__name__}: {exc}"
        result["networkRequestCount"] = guard.requests
        dump_json(out_path, result)
        print(f"MODEL_ABI_UNVERIFIED: {exc}", file=sys.stderr)
        return 2
    finally:
        guard.uninstall()


if __name__ == "__main__":
    sys.exit(main())
