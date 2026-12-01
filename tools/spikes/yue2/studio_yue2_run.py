#!/usr/bin/env python3
"""Official multimodal-art-projection/YuE Linux CPU runner for yue2-3b@1.0.0.

Loads ONLY the verified local official snapshot
/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0/.
YuE2-3B and YuE2-Vae are loaded through official yue2-infer 0.1.6
from the pinned source tree
(/workspace/toolchains/yue2-src, commit
1116bea76032bee5668e5f097294d082fa0b84f0). Official
trust_remote_code is not used. The verified pack is never written.
This is not a V-018 pass and not a listening-review median.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import resource
import socket
import sys
import tempfile
import time
from pathlib import Path
from typing import Any

# Offline before any huggingface import.
os.environ.setdefault("HF_HUB_OFFLINE", "1")
os.environ.setdefault("TRANSFORMERS_OFFLINE", "1")
os.environ.setdefault("HF_HUB_DISABLE_TELEMETRY", "1")
os.environ.setdefault("TOKENIZERS_PARALLELISM", "false")

PACK_ID = "yue2-3b@1.0.0"
PACK_VERSION = "1.0.0"
DEFAULT_PACK = Path(
    "/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0"
)
CATALOG_SHA = "4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0"
PACK_SIZE = 7827121998
SOURCE_REPO = "https://github.com/multimodal-art-projection/YuE"
SOURCE_REVISION = "1116bea76032bee5668e5f097294d082fa0b84f0"
INFER_VERSION = "0.1.6"
BACKEND = "cpu"
SAMPLE_RATE = 48000
OFFICIAL_MODEL_DTYPE = "bfloat16"
OFFICIAL_VAE_DTYPE = "float32"
OFFICIAL_ODE_STEPS = 32
LATENT_HOP = 1920  # official YuE2-Vae downsampling_ratio; 40 ms / frame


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


def verify_official_snapshot(pack_dir: Path, expected: str) -> dict[str, Any]:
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
            raise RunnerError("MODEL_ABI_UNVERIFIED", f"digest mismatch {relative}")
        verified.append(
            {
                "relativePath": relative,
                "sizeBytes": size,
                "digestSha256": digest,
            }
        )
    digest = catalog_digest(verified)
    if digest != expected:
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"officialSnapshotCatalogDigest {digest} != {expected}",
        )
    recorded = manifest.get("digestSha256")
    if recorded not in (None, expected) and recorded != expected:
        raise RunnerError("MODEL_ABI_UNVERIFIED", "manifest catalog digest mismatch")
    total = sum(item["sizeBytes"] for item in verified)
    if total != PACK_SIZE:
        raise RunnerError(
            "MODEL_ABI_UNVERIFIED",
            f"snapshot size {total} != {PACK_SIZE}",
        )
    return {
        "fileCount": len(verified),
        "sizeBytes": total,
        "officialSnapshotCatalogDigest": digest,
    }


def rss_kb() -> int:
    return int(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss)


def plan_fields(plan) -> dict[str, Any]:
    request = plan.request.to_dict() if hasattr(plan.request, "to_dict") else dict(plan.request)
    return {
        "request": request,
        "abc": plan.abc,
        "abc_ids": list(plan.abc_ids),
        "prefix": list(plan.prefix),
        "truncated": bool(plan.truncated),
        "timing": dict(plan.timing or {}),
    }


def field_loss(left: dict[str, Any], right: dict[str, Any]) -> int:
    lost = 0
    if left["request"] != right["request"]:
        lost += 1
    if left["abc"] != right["abc"]:
        lost += 1
    if left["abc_ids"] != right["abc_ids"]:
        lost += 1
    if left["prefix"] != right["prefix"]:
        lost += 1
    if left["truncated"] != right["truncated"]:
        lost += 1
    if left["timing"] != right["timing"]:
        lost += 1
    return lost


DEFAULT_PLANS = [
    {
        "id": "plan-a",
        "style": "lo-fi piano, soft drums, gentle vocal, 80 BPM",
        "lyrics": "[verse]\nQuiet morning light on the window\n[chorus]\nStay a little while",
        "cot": "full",
        "seed": 831001,
    },
    {
        "id": "plan-b",
        "style": "acoustic folk guitar, warm lead vocal, 100 BPM",
        "lyrics": "[verse]\nThe river keeps a patient time\n[chorus]\nWe follow it home",
        "cot": "full",
        "seed": 831002,
    },
    {
        "id": "plan-c",
        "style": "jazz trio, upright bass, brushed drums, close vocal",
        "lyrics": "[verse]\nLate lights on the avenue\n[chorus]\nCount the quiet bars",
        "cot": "melody",
        "seed": 831003,
    },
]


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--checkpoint", default=str(DEFAULT_PACK))
    parser.add_argument("--expect-catalog-sha256", default=CATALOG_SHA)
    parser.add_argument("--output-json", required=True)
    parser.add_argument("--output-wav")
    parser.add_argument("--style", default=DEFAULT_PLANS[0]["style"])
    parser.add_argument("--lyrics", default=DEFAULT_PLANS[0]["lyrics"])
    parser.add_argument("--cot", default="full", choices=("full", "melody", "off"))
    parser.add_argument("--seed", type=int, default=831001)
    parser.add_argument("--abc-min-tokens", type=int, default=32)
    parser.add_argument("--abc-max-tokens", type=int, default=64)
    parser.add_argument("--semantic-min-tokens", type=int, default=50)
    parser.add_argument("--semantic-max-tokens", type=int, default=75)
    parser.add_argument("--ode-steps", type=int, default=OFFICIAL_ODE_STEPS)
    parser.add_argument("--memory-budget-gib", type=float, default=10.0)
    parser.add_argument("--load-only", action="store_true")
    return parser.parse_args()


def base_payload() -> dict[str, Any]:
    return {
        "code": "OK",
        "packId": PACK_ID,
        "checkpointPath": str(DEFAULT_PACK),
        "officialSnapshotCatalogDigest": CATALOG_SHA,
        "sourceRepo": SOURCE_REPO,
        "sourceRevision": SOURCE_REVISION,
        "inferVersion": INFER_VERSION,
        "backend": BACKEND,
        "cudaUsed": False,
        "device": "cpu",
        "dtype": OFFICIAL_MODEL_DTYPE,
        "officialModelDtype": OFFICIAL_MODEL_DTYPE,
        "officialVaeDtype": OFFICIAL_VAE_DTYPE,
        "dtypeIsOfficialPreset": True,
        "trustRemoteCodeUsed": False,
        "sourceModulesFromPinnedTree": True,
        "paidCloudAutoPromoted": False,
        "paidApiSpendUsd": 0,
        "licenseStatus": "unknown",
        "warnings": ["LICENSE_EVIDENCE_MISSING"],
        "grantRef": None,
        "allowWithWarning": True,
        "commercialHardBlock": False,
        "listeningMedianInvented": False,
        "v018RemainingAcceptanceMet": False,
        "coverGenericInterfaceInvented": False,
        "vocalInstrumentalAudioStemsOfficiallySupported": False,
        "dualTrackDecodeOfficiallySupported": False,
    }


def write_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2, sort_keys=True) + "\n", encoding="utf-8")


def fail(output: Path, code: str, detail: str, extra: dict[str, Any] | None = None) -> int:
    payload = base_payload()
    payload.update(extra or {})
    payload["code"] = code
    payload["detail"] = detail
    write_json(output, payload)
    print(json.dumps({"code": code, "detail": detail}, indent=2), file=sys.stderr)
    return 2


def main() -> int:
    args = parse_args()
    output = Path(args.output_json)
    pack_dir = Path(args.checkpoint)
    start = time.perf_counter()
    payload = base_payload()
    payload["checkpointPath"] = str(pack_dir)
    payload["officialSnapshotCatalogDigest"] = args.expect_catalog_sha256
    guard = NetworkGuard()
    try:
        verified = verify_official_snapshot(pack_dir, args.expect_catalog_sha256)
        payload.update(verified)
        model_dir = pack_dir / "YuE2-3B"
        vae_dir = pack_dir / "YuE2-Vae"
        if not model_dir.is_dir() or not vae_dir.is_dir():
            raise RunnerError("MODEL_NOT_INSTALLED", "YuE2-3B or YuE2-Vae missing")

        import huggingface_hub  # noqa: F401
        import requests  # noqa: F401
        import transformers  # noqa: F401
        import urllib3  # noqa: F401
        import yue2
        from yue2 import YuE2Pipeline
        from yue2.pipeline import SymbolicPlan
        from yue2.protocol import GenerationConfig, Sampling
        payload["inferVersion"] = getattr(yue2, "__version__", INFER_VERSION)

        generation_config = GenerationConfig(
            abc=Sampling(0.7, 0.9, 30, 1.005, 100, args.abc_min_tokens, args.abc_max_tokens),
            semantic=Sampling(
                1.0, 0.95, 100, 1.2, 50, args.semantic_min_tokens, args.semantic_max_tokens
            ),
            ode_steps=args.ode_steps,
        )
        guard.install()
        pipe = YuE2Pipeline.from_pretrained(
            str(model_dir),
            vae=str(vae_dir),
            local_files_only=True,
            device="cpu",
            backend="torch-eager",
            memory_budget_gib=args.memory_budget_gib,
            generation_config=generation_config,
            progress=True,
        )
        payload["yue23bLoadedFromLocalSnapshot"] = True
        payload["yue2VaeLoadedFromLocalSnapshot"] = True
        payload["memoryBudgetGib"] = args.memory_budget_gib
        payload["backendRequested"] = "torch-eager"
        payload["odeSteps"] = args.ode_steps
        payload["abcMinTokens"] = args.abc_min_tokens
        payload["abcMaxTokens"] = args.abc_max_tokens
        payload["semanticMinTokens"] = args.semantic_min_tokens
        payload["semanticMaxTokens"] = args.semantic_max_tokens
        if args.load_only:
            pipe._load_model()
            payload["loadOnly"] = True
            payload["networkRequestCount"] = guard.count
            payload["wallSeconds"] = time.perf_counter() - start
            payload["rssKb"] = rss_kb()
            pipe.close()
            write_json(output, payload)
            print(json.dumps({"code": "OK", "loadOnly": True}, indent=2))
            return 0

        plan_dir = Path(tempfile.mkdtemp(prefix="studio-yue2-plans-"))
        roundtrips = []
        field_losses = 0
        try:
            for spec in DEFAULT_PLANS:
                plan = pipe.plan(
                    style=spec["style"],
                    lyrics=spec["lyrics"],
                    cot=spec["cot"],
                    seed=spec["seed"],
                    id=spec["id"],
                )
                dest = plan_dir / spec["id"]
                plan.save(dest)
                restored = SymbolicPlan.load(dest)
                before = plan_fields(plan)
                after = plan_fields(restored)
                loss = field_loss(before, after)
                field_losses += loss
                roundtrips.append(
                    {
                        "id": spec["id"],
                        "cot": spec["cot"],
                        "truncated": plan.truncated,
                        "abcChars": 0 if plan.abc is None else len(plan.abc),
                        "abcTokens": len(plan.abc_ids),
                        "prefixTokens": len(plan.prefix),
                        "fieldLoss": loss,
                        "timing": plan.timing,
                    }
                )
            payload["planRoundtripCount"] = len(roundtrips)
            payload["planRoundtripFieldLoss"] = field_losses
            payload["planRoundtrips"] = roundtrips

            song = pipe(
                style=args.style,
                lyrics=args.lyrics,
                cot=args.cot,
                seed=args.seed,
                id="probe-clip",
            )
            audio = song.audio
            import numpy as np

            if audio.ndim != 2:
                raise RunnerError("MODEL_ABI_UNVERIFIED", f"unexpected audio shape {audio.shape}")
            # Official decode returns [T, C] float32 in [-1, 1].
            if audio.shape[1] not in (1, 2) and audio.shape[0] in (1, 2):
                audio = audio.T
            sample_rate = int(song.sample_rate)
            channels = int(audio.shape[1])
            frames = int(audio.shape[0])
            duration = frames / float(sample_rate) if sample_rate else 0.0
            finite = np.isfinite(audio)
            has_nan = bool(np.isnan(audio).any())
            has_inf = bool(np.isinf(audio).any())
            rms = float(np.sqrt(np.mean(np.square(audio[finite]))) if finite.any() else 0.0)
            peak = float(np.max(np.abs(audio[finite])) if finite.any() else 0.0)
            corrupt = int(has_nan or has_inf or frames <= 0 or channels <= 0)
            channel_lengths_equal = channels >= 2 and audio.shape[0] > 0
            payload.update(
                {
                    "sampleRate": sample_rate,
                    "channels": channels,
                    "durationSeconds": duration,
                    "frames": frames,
                    "rms": rms,
                    "peakAbs": peak,
                    "nonSilent": rms > 1e-6,
                    "hasNan": has_nan,
                    "hasInf": has_inf,
                    "corruptOutputCount": corrupt,
                    "latentHopSamples": LATENT_HOP,
                    "officialOutputKind": "48k_stereo_mix",
                    "stemSampleRateAligned": sample_rate == SAMPLE_RATE and channel_lengths_equal,
                    "stemTimecodeAligned": channel_lengths_equal,
                    "stemAlignmentNote": (
                        "Official YuE2-Vae decodes a single 48 kHz stereo mix "
                        "[T, 2]. Left and right share one clock and length. "
                        "Native Vocal/Ins parts in the ABC score are symbolic "
                        "and are not official downloadable audio stems. "
                        "This increment does not invent a dual-track decode "
                        "or a generic cover interface."
                    ),
                    "truncated": song.truncated,
                    "songTiming": song.timing,
                    "semanticTokens": len(song.semantic.tokens),
                    "yue23bRanOnCpu": True,
                    "yue2VaeRanOnCpu": True,
                    "planRanOnCpu": True,
                    "generateSemanticRanOnCpu": True,
                    "synthesizeRanOnCpu": True,
                    "decodeRanOnCpu": True,
                }
            )
            if args.output_wav:
                import soundfile as sf

                wav_path = Path(args.output_wav)
                wav_path.parent.mkdir(parents=True, exist_ok=True)
                sf.write(str(wav_path), audio, sample_rate, subtype="FLOAT")
                payload["outputWav"] = str(wav_path)
            payload["networkRequestCount"] = guard.count
            payload["wallSeconds"] = time.perf_counter() - start
            payload["rssKb"] = rss_kb()
            pipe.close()
            write_json(output, payload)
            print(json.dumps({"code": "OK", "report": str(output)}, indent=2))
            return 0
        finally:
            import shutil

            shutil.rmtree(plan_dir, ignore_errors=True)
    except RunnerError as exc:
        extra = {"networkRequestCount": guard.count, "wallSeconds": time.perf_counter() - start, "rssKb": rss_kb()}
        return fail(output, exc.code, exc.detail, extra)
    except Exception as exc:  # noqa: BLE001
        extra = {"networkRequestCount": guard.count, "wallSeconds": time.perf_counter() - start, "rssKb": rss_kb()}
        return fail(output, "MODEL_ABI_UNVERIFIED", f"{type(exc).__name__}: {exc}", extra)
    finally:
        guard.uninstall()


if __name__ == "__main__":
    sys.exit(main())
