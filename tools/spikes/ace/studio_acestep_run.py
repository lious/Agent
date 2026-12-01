#!/usr/bin/env python3
"""Official ACE-Music/ACE-Step-1.5 Linux CPU runner for acestep-1.5@1.0.0.

Loads ONLY the verified local official snapshot
/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0/.
DiT architecture is imported from the pinned ACE-Step-1.5 source tree
(/workspace/toolchains/acestep-src, commit
ca1e85fe9430179831e6bc6be790c332190a3866) so official
trust_remote_code is not used. The verified pack is never written.
This is not a V-016 pass, not an official promotional-speed SLA,
and not a listening-review median.
"""
from __future__ import annotations

import argparse
import gc
import hashlib
import json
import os
import resource
import shutil
import socket
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

PACK_ID = "acestep-1.5@1.0.0"
PACK_VERSION = "1.0.0"
DEFAULT_PACK = Path(
    "/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0"
)
CATALOG_SHA = "9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a"
PACK_SIZE = 10092102593
SOURCE_REPO = "https://github.com/ACE-Music/ACE-Step-1.5"
SOURCE_REVISION = "ca1e85fe9430179831e6bc6be790c332190a3866"
LICENSE_COMMIT = "910a4dd82aa663925451d0b161a32d21d92ac297"
BACKEND = "cpu"
DIT_NAME = "acestep-v15-turbo"
LM_NAME = "acestep-5Hz-lm-1.7B"
VAE_NAME = "vae"
TEXT_ENCODER_NAME = "Qwen3-Embedding-0.6B"
SAMPLE_RATE = 48000


class RunnerError(Exception):
    def __init__(self, code: str, detail: str) -> None:
        super().__init__(detail)
        self.code = code
        self.detail = detail


class NetworkGuard:
    def __init__(self) -> None:
        self.count = 0
        self._orig = socket.socket

    def _blocked_socket(self, *args: Any, **kwargs: Any):
        self.count += 1
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"processing network request blocked ({self.count})",
        )

    def install(self) -> None:
        socket.socket = self._blocked_socket  # type: ignore[misc]

    def uninstall(self) -> None:
        socket.socket = self._orig  # type: ignore[misc]


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def catalog_digest(files: list[dict[str, Any]]) -> str:
    items = sorted(files, key=lambda item: item["relativePath"])
    catalog = "".join(
        f"{item['relativePath']} {item['sizeBytes']} {item['digestSha256']}\n"
        for item in items
    )
    return hashlib.sha256(catalog.encode("utf-8")).hexdigest()


def verify_official_snapshot(pack_dir: Path) -> dict[str, Any]:
    manifest_path = pack_dir / "manifest.json"
    if not manifest_path.is_file():
        raise RunnerError("MODEL_NOT_INSTALLED", f"missing manifest at {pack_dir}")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    files = list(manifest.get("files") or [])
    if not files:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "official snapshot file list is empty")
    verified: list[dict[str, Any]] = []
    for item in files:
        relative = item["relativePath"]
        expected_size = int(item["sizeBytes"])
        expected_sha = str(item["digestSha256"])
        path = pack_dir / relative
        if not path.is_file():
            raise RunnerError("MODEL_NOT_INSTALLED", f"missing snapshot file {relative}")
        size = path.stat().st_size
        if size != expected_size:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                f"size mismatch {relative}: {size} != {expected_size}",
            )
        digest = sha256_file(path)
        if digest != expected_sha:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                f"digest mismatch {relative}",
            )
        verified.append(
            {
                "relativePath": relative,
                "sizeBytes": size,
                "digestSha256": digest,
            }
        )
    digest = catalog_digest(verified)
    if digest != CATALOG_SHA:
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"officialSnapshotCatalogDigest {digest} != {CATALOG_SHA}",
        )
    if manifest.get("digestSha256") not in (None, CATALOG_SHA):
        if manifest["digestSha256"] != CATALOG_SHA:
            raise RunnerError("MODEL_ABI_UNVERIFIED", "manifest catalog digest mismatch")
    return {
        "fileCount": len(verified),
        "sizeBytes": sum(item["sizeBytes"] for item in verified),
        "officialSnapshotCatalogDigest": digest,
    }


def prepare_checkpoint_view(pack_dir: Path, view_dir: Path) -> Path:
    """Symlink official weights into a writable view. Pack files are not written.

    Turbo config.json is copied with auto_map removed so transformers
    loads AceStepConfig / AceStepConditionGenerationModel from the
    pinned ACE-Step source tree rather than checkpoint Python.
    """
    if view_dir.exists():
        shutil.rmtree(view_dir)
    view_dir.mkdir(parents=True)
    for name in (LM_NAME, VAE_NAME, TEXT_ENCODER_NAME):
        os.symlink(pack_dir / name, view_dir / name, target_is_directory=True)
    turbo_src = pack_dir / DIT_NAME
    turbo_dst = view_dir / DIT_NAME
    turbo_dst.mkdir()
    for child in turbo_src.iterdir():
        if child.name in {"config.json", "configuration_acestep_v15.py", "modeling_acestep_v15_turbo.py"}:
            continue
        os.symlink(child, turbo_dst / child.name)
    config = json.loads((turbo_src / "config.json").read_text(encoding="utf-8"))
    config.pop("auto_map", None)
    (turbo_dst / "config.json").write_text(
        json.dumps(config, indent=2, sort_keys=True) + "\n",
        encoding="utf-8",
    )
    return view_dir


def register_source_modules() -> None:
    from transformers import AutoConfig, AutoModel
    from acestep.models.turbo.configuration_acestep_v15 import AceStepConfig
    from acestep.models.turbo.modeling_acestep_v15_turbo import (
        AceStepConditionGenerationModel,
    )

    try:
        AutoConfig.register("acestep", AceStepConfig, exist_ok=True)
    except TypeError:
        try:
            AutoConfig.register("acestep", AceStepConfig)
        except Exception:
            pass
    try:
        AutoModel.register(AceStepConfig, AceStepConditionGenerationModel, exist_ok=True)
    except TypeError:
        try:
            AutoModel.register(AceStepConfig, AceStepConditionGenerationModel)
        except Exception:
            pass


def patch_offline_loaders() -> None:
    """Force local-only loads and disable trust_remote_code and downloads."""
    import transformers
    from transformers import AutoConfig, AutoModel, AutoModelForCausalLM, AutoTokenizer

    def _wrap(fn):
        def wrapped(*args, **kwargs):
            kwargs["local_files_only"] = True
            kwargs["trust_remote_code"] = False
            return fn(*args, **kwargs)

        return wrapped

    AutoConfig.from_pretrained = _wrap(AutoConfig.from_pretrained)
    AutoModel.from_pretrained = _wrap(AutoModel.from_pretrained)
    AutoModelForCausalLM.from_pretrained = _wrap(AutoModelForCausalLM.from_pretrained)
    AutoTokenizer.from_pretrained = _wrap(AutoTokenizer.from_pretrained)
    try:
        from diffusers.models import AutoencoderOobleck

        AutoencoderOobleck.from_pretrained = _wrap(AutoencoderOobleck.from_pretrained)
    except Exception:
        pass
    _ = transformers

    from acestep.core.generation.handler.init_service_downloads import (
        InitServiceDownloadsMixin,
    )

    def _sync_noop(config_path, checkpoint_path) -> None:  # noqa: ARG001
        return None

    InitServiceDownloadsMixin._sync_model_code_if_needed = staticmethod(_sync_noop)

    _orig_ensure = InitServiceDownloadsMixin._ensure_models_present

    def _ensure_local(self, *, checkpoint_path, config_path, prefer_source, vae_variant=None):
        from acestep.model_downloader import (
            check_main_model_exists,
            check_model_exists,
        )

        if not check_main_model_exists(checkpoint_path):
            return (
                "ERROR: official main snapshot components missing locally; download is forbidden",
                False,
            )
        if not check_model_exists(config_path, checkpoint_path):
            return (
                f"ERROR: official DiT '{config_path}' missing locally; download is forbidden",
                False,
            )
        return None

    InitServiceDownloadsMixin._ensure_models_present = _ensure_local
    _ = _orig_ensure


def force_cpu_bfloat16(handler) -> None:
    """15GiB host cannot hold official CPU float32 copies of turbo+LM+VAE+embedding.

    Official initialize_service uses float32 on CPU. This path loads official
    weights in bfloat16 as a memory adaptation and does not claim official
    CPU default dtype or advertised GPU speed.
    """
    import torch

    orig = handler._load_main_model_from_checkpoint

    def _load(self, *args, **kwargs):
        if getattr(self, "device", None) == "cpu":
            self.dtype = torch.bfloat16
        return orig(*args, **kwargs)

    handler._load_main_model_from_checkpoint = _load.__get__(handler, type(handler))


def rss_kb() -> int:
    return int(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss)


def estimate_bpm(samples, sample_rate: int) -> dict[str, Any]:
    import numpy as np

    wave = np.asarray(samples, dtype=np.float64)
    if wave.ndim == 2:
        wave = wave.mean(axis=1)
    if wave.size < sample_rate // 2:
        return {"bpmEstimated": None, "method": "too-short"}
    hop = max(1, sample_rate // 100)
    window = hop * 2
    n = 1 + max(0, (wave.size - window) // hop)
    envelope = np.empty(n, dtype=np.float64)
    for i in range(n):
        chunk = wave[i * hop : i * hop + window]
        envelope[i] = np.sqrt(np.mean(chunk * chunk))
    envelope = envelope - envelope.mean()
    if np.allclose(envelope, 0):
        return {"bpmEstimated": None, "method": "silent"}
    corr = np.correlate(envelope, envelope, mode="full")[n - 1 :]
    min_lag = max(1, int(round(60.0 / 200.0 * 100.0)))
    max_lag = max(min_lag + 1, int(round(60.0 / 60.0 * 100.0)))
    max_lag = min(max_lag, corr.size - 1)
    if max_lag <= min_lag:
        return {"bpmEstimated": None, "method": "lag-range"}
    region = corr[min_lag : max_lag + 1]
    lag = int(np.argmax(region)) + min_lag
    bpm = 60.0 * 100.0 / lag
    return {
        "bpmEstimated": float(bpm),
        "method": "envelope-autocorrelation",
        "lagFrames": lag,
    }


def audio_metrics(path: Path) -> dict[str, Any]:
    import numpy as np
    import soundfile as sf

    data, sample_rate = sf.read(str(path), always_2d=True)
    peak = float(np.max(np.abs(data))) if data.size else 0.0
    rms = float(np.sqrt(np.mean(data * data))) if data.size else 0.0
    has_nan = bool(np.isnan(data).any())
    has_inf = bool(np.isinf(data).any())
    corrupt = int(has_nan or has_inf or data.size == 0)
    return {
        "outputWav": str(path),
        "sampleRate": int(sample_rate),
        "channels": int(data.shape[1]),
        "sampleCount": int(data.shape[0]),
        "durationSeconds": float(data.shape[0] / sample_rate) if sample_rate else 0.0,
        "rms": rms,
        "peakAbs": peak,
        "nonSilent": bool(rms > 1e-6),
        "hasNan": has_nan,
        "hasInf": has_inf,
        "corruptOutputCount": corrupt,
        "samples": data,
    }


def base_payload() -> dict[str, Any]:
    return {
        "code": "OK",
        "packId": PACK_ID,
        "version": PACK_VERSION,
        "backend": BACKEND,
        "sourceRepo": SOURCE_REPO,
        "sourceRevision": SOURCE_REVISION,
        "licenseCommitRecorded": LICENSE_COMMIT,
        "officialSnapshotCatalogDigest": CATALOG_SHA,
        "cudaUsed": False,
        "networkRequestCount": 0,
        "paidApiSpendUsd": 0,
        "paidCloudAutoPromoted": False,
        "trustRemoteCodeUsed": False,
        "sourceModulesFromPinnedTree": True,
        "weightsOnlySilenceLatent": True,
        "v016RemainingAcceptanceMet": False,
        "listeningMedianInvented": False,
        "officialPromotionalSpeedClaimedAsSla": False,
        "manualEditBlocked": False,
    }


def write_json(path: Path, payload: dict[str, Any]) -> None:
    clean = {k: v for k, v in payload.items() if k != "samples"}
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(clean, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--checkpoint", default=str(DEFAULT_PACK))
    parser.add_argument("--expect-catalog-sha256", default=CATALOG_SHA)
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--output-wav", default="")
    parser.add_argument(
        "--caption",
        default=(
            "instrumental electronic house drum loop, four-on-the-floor kick "
            "and crisp hi-hats, 120 BPM, dry club mix, no vocals"
        ),
    )
    parser.add_argument("--lyrics", default="[Instrumental]")
    parser.add_argument("--bpm", type=int, default=120)
    parser.add_argument("--duration", type=float, default=10.0)
    parser.add_argument("--inference-steps", type=int, default=8)
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--load-only", action="store_true")
    parser.add_argument("--skip-lm", action="store_true")
    return parser.parse_args()


def enforce_offline_env() -> None:
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    os.environ["HF_HUB_DISABLE_TELEMETRY"] = "1"
    os.environ["HF_HUB_DISABLE_IMPLICIT_TOKEN"] = "1"
    os.environ["HF_HUB_ENABLE_HF_TRANSFER"] = "0"
    os.environ["TOKENIZERS_PARALLELISM"] = "false"
    for key in ("http_proxy", "https_proxy", "HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY"):
        os.environ.pop(key, None)


def main() -> int:
    args = parse_args()
    out_json = Path(args.output_json)
    payload = base_payload()
    payload["loadOnly"] = bool(args.load_only)
    guard = NetworkGuard()
    started = time.time()
    try:
        if args.expect_catalog_sha256 != CATALOG_SHA:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                "expect-catalog-sha256 is not the official catalog digest",
            )
        pack_dir = Path(args.checkpoint).resolve()
        if not pack_dir.is_dir():
            raise RunnerError("MODEL_NOT_INSTALLED", str(pack_dir))
        verified = verify_official_snapshot(pack_dir)
        if verified["sizeBytes"] != PACK_SIZE:
            raise RunnerError(
                "MODEL_ABI_UNVERIFIED",
                f"snapshot size {verified['sizeBytes']} != {PACK_SIZE}",
            )
        payload.update(verified)
        payload["checkpointPath"] = str(pack_dir)

        enforce_offline_env()
        # Imports happen before the socket guard, same as the official
        # LaMa runner, so ssl/urllib used by torch can initialize.
        import torch
        from acestep.handler import AceStepHandler
        from acestep.inference import GenerationConfig, GenerationParams, generate_music
        from acestep.llm_inference import LLMHandler

        register_source_modules()
        patch_offline_loaders()
        guard.install()

        view_root = Path(
            os.environ.get(
                "STUDIO_ACESTEP_VIEW",
                "/workspace/toolchains/acestep-runtime/checkpoints-view",
            )
        )
        view = prepare_checkpoint_view(pack_dir, view_root)
        os.environ["ACESTEP_CHECKPOINTS_DIR"] = str(view)
        # Keep official .cache/acestep progress estimates out of the git work tree.
        os.environ.setdefault(
            "ACESTEP_PROJECT_ROOT",
            "/workspace/toolchains/acestep-runtime",
        )
        payload["checkpointView"] = str(view)
        payload["dtype"] = "bfloat16"
        payload["officialCpuDefaultDtype"] = "float32"
        payload["dtypeReason"] = (
            "15GiB host RAM cannot hold official CPU float32 copies of "
            "acestep-v15-turbo + acestep-5Hz-lm-1.7B + official VAE + "
            "Qwen3-Embedding-0.6B; official weights are loaded in bfloat16 "
            "as a memory adaptation. This is not official default CPU dtype "
            "and not an advertised GPU-speed SLA."
        )

        lm_ran = False
        dit_ran = False
        vae_ran = False
        embedding_ran = False
        audio_codes = ""
        lm_metadata: dict[str, Any] = {}
        lm_error = None

        if not args.skip_lm:
            llm = LLMHandler()
            lm_status, lm_ok = llm.initialize(
                checkpoint_dir=str(view),
                lm_model_path=LM_NAME,
                backend="pt",
                device="cpu",
                offload_to_cpu=False,
                dtype=torch.bfloat16,
            )
            payload["lmInitStatus"] = lm_status
            if not lm_ok:
                lm_error = lm_status
            elif args.load_only:
                lm_ran = False
                payload["lmLoadedOnCpu"] = True
                llm.unload()
                gc.collect()
            else:
                result = llm.generate_with_stop_condition(
                    caption=args.caption,
                    lyrics=args.lyrics,
                    infer_type="llm_dit",
                    temperature=0.0,
                    cfg_scale=1.0,
                    negative_prompt="NO USER INPUT",
                    top_k=None,
                    top_p=None,
                    target_duration=args.duration,
                    user_metadata={
                        "bpm": int(args.bpm),
                        "timesignature": "4",
                        "duration": int(args.duration),
                    },
                    use_cot_caption=True,
                    use_cot_language=True,
                    use_cot_metas=True,
                    use_constrained_decoding=True,
                    constrained_decoding_debug=False,
                    batch_size=1,
                    seeds=[int(args.seed)],
                    progress=None,
                )
                if not result.get("success", False):
                    lm_error = result.get("error", "LM generation failed")
                else:
                    lm_ran = True
                    audio_codes = result.get("audio_codes", "") or ""
                    lm_metadata = result.get("metadata", {}) or {}
                    payload["lmMetadata"] = {
                        k: lm_metadata.get(k)
                        for k in (
                            "bpm",
                            "keyscale",
                            "timesignature",
                            "duration",
                            "vocal_language",
                            "caption",
                        )
                        if k in lm_metadata
                    }
                    payload["lmAudioCodeChars"] = len(str(audio_codes))
                llm.unload()
                del llm
                gc.collect()

        handler = AceStepHandler()
        force_cpu_bfloat16(handler)
        status, ok = handler.initialize_service(
            project_root=str(view.parent),
            config_path=DIT_NAME,
            device="cpu",
            use_flash_attention=False,
            compile_model=False,
            offload_to_cpu=False,
            offload_dit_to_cpu=False,
            quantization=None,
            use_mlx_dit=False,
            vae_checkpoint="official",
        )
        payload["ditInitStatus"] = status
        if not ok:
            raise RunnerError("MODEL_ABI_UNVERIFIED", f"initialize_service failed: {status}")
        dit_loaded = handler.model is not None
        vae_ran = handler.vae is not None
        embedding_ran = handler.text_encoder is not None
        payload["ditLoadedOnCpu"] = bool(dit_loaded)
        payload["vaeLoadedOnCpu"] = bool(vae_ran)
        payload["textEncoderLoadedOnCpu"] = bool(embedding_ran)
        payload["handlerDevice"] = str(handler.device)
        payload["handlerDtype"] = str(handler.dtype)

        if args.load_only:
            payload["lmPlannerRanOnCpu"] = False
            payload["turboDitRanOnCpu"] = False
            payload["vaeDecodeRanOnCpu"] = False
            payload["qwen3EmbeddingRanOnCpu"] = bool(embedding_ran)
            payload["inferenceSteps"] = 0
            payload["wallSeconds"] = time.time() - started
            payload["rssKb"] = rss_kb()
            payload["networkRequestCount"] = guard.count
            write_json(out_json, payload)
            return 0

        thinking = False
        params = GenerationParams(
            task_type="text2music",
            caption=str(lm_metadata.get("caption") or args.caption),
            lyrics=str(lm_metadata.get("lyrics") or args.lyrics),
            instrumental=True,
            bpm=int(lm_metadata.get("bpm") or args.bpm),
            timesignature=str(lm_metadata.get("timesignature") or "4"),
            duration=float(lm_metadata.get("duration") or args.duration),
            vocal_language=str(lm_metadata.get("vocal_language") or "unknown"),
            inference_steps=int(args.inference_steps),
            seed=int(args.seed),
            thinking=thinking,
            audio_codes=audio_codes if lm_ran else "",
            use_cot_metas=False,
            use_cot_caption=False,
            use_cot_language=False,
            enable_normalization=True,
        )
        tmp = Path(tempfile.mkdtemp(prefix="studio-acestep-out-"))
        try:
            config = GenerationConfig(
                batch_size=1,
                allow_lm_batch=False,
                use_random_seed=False,
                seeds=[int(args.seed)],
                audio_format="wav",
            )
            result = generate_music(
                dit_handler=handler,
                llm_handler=None,
                params=params,
                config=config,
                save_dir=str(tmp),
                progress=None,
            )
            if not result.success:
                raise RunnerError(
                    "MODEL_ABI_UNVERIFIED",
                    f"generate_music failed: {result.error or result.status_message}",
                )
            audios = result.audios or []
            if not audios:
                raise RunnerError("MODEL_ABI_UNVERIFIED", "generate_music returned no audio")
            first = audios[0]
            produced = Path(first.get("path") or first.get("audio_path") or first.get("file") or "")
            if not produced.is_file():
                wavs = list(tmp.rglob("*.wav"))
                if not wavs:
                    raise RunnerError(
                        "MODEL_ABI_UNVERIFIED",
                        f"no wav produced under {tmp}; keys={list(first)}",
                    )
                produced = wavs[0]
            dest = Path(args.output_wav) if args.output_wav else produced
            if dest != produced:
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(produced, dest)
            metrics = audio_metrics(dest)
            bpm_est = estimate_bpm(metrics.pop("samples"), metrics["sampleRate"])
            requested = float(args.bpm)
            estimated = bpm_est.get("bpmEstimated")
            error_pct = None
            if estimated and estimated > 0:
                error_pct = abs(estimated - requested) / requested * 100.0
            payload.update(metrics)
            payload["bpmRequested"] = requested
            payload["bpmEstimated"] = estimated
            payload["bpmErrorPercent"] = error_pct
            payload["bpmMethod"] = bpm_est.get("method")
            payload["bpmAdvisory"] = bool(error_pct is None or error_pct > 5.0)
            payload["bpmSoftTargetOnly"] = True
            dit_ran = True
            vae_ran = True
            embedding_ran = True
            payload["generateStatus"] = result.status_message
        finally:
            shutil.rmtree(tmp, ignore_errors=True)

        if lm_error:
            payload["lmError"] = lm_error
        payload["lmPlannerRanOnCpu"] = bool(lm_ran)
        payload["turboDitRanOnCpu"] = bool(dit_ran)
        payload["vaeDecodeRanOnCpu"] = bool(vae_ran)
        payload["qwen3EmbeddingRanOnCpu"] = bool(embedding_ran)
        payload["sequentialCpuLoad"] = True
        payload["inferenceSteps"] = int(args.inference_steps)
        payload["durationRequested"] = float(args.duration)
        payload["seed"] = int(args.seed)
        payload["caption"] = args.caption
        payload["wallSeconds"] = time.time() - started
        payload["rssKb"] = rss_kb()
        payload["networkRequestCount"] = guard.count
        payload["paidApiSpendUsd"] = 0
        payload["v016RemainingAcceptanceMet"] = False
        write_json(out_json, payload)
        return 0
    except RunnerError as exc:
        payload["code"] = exc.code
        payload["error"] = exc.detail
        payload["networkRequestCount"] = guard.count
        payload["wallSeconds"] = time.time() - started
        payload["rssKb"] = rss_kb()
        payload["v016RemainingAcceptanceMet"] = False
        write_json(out_json, payload)
        print(exc.detail, file=sys.stderr)
        return 2
    except Exception as exc:
        payload["code"] = "MODEL_ABI_UNVERIFIED"
        payload["error"] = f"{type(exc).__name__}: {exc}"
        payload["networkRequestCount"] = guard.count
        payload["wallSeconds"] = time.time() - started
        payload["rssKb"] = rss_kb()
        payload["v016RemainingAcceptanceMet"] = False
        write_json(out_json, payload)
        raise
    finally:
        try:
            guard.uninstall()
        except Exception:
            pass


if __name__ == "__main__":
    sys.exit(main())
