#!/usr/bin/env python3
"""Local open-source caption translator (Increment 9.02).

Uses Argos Translate with an official en->zh OpenNMT / CTranslate2 package
cached outside the git repository (default: /workspace/models/translate).
`performsModelInference` is true only when that neural model actually ran.

Weights, venv, and caches must never be committed. This script does not invent
a translation if the runtime, language pair, or model package is missing.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
import time
from pathlib import Path
from typing import Any


DEFAULT_MODEL_DIR = "/workspace/models/translate"
DEFAULT_VENV_PYTHON = "/workspace/venv-translate/bin/python"
DEFAULT_ENGINE = "argostranslate"
SCHEMA_VERSION = "studio.localCaptionTranslate.v1"

LANG_ALIASES = {
    "eng": "en",
    "english": "en",
    "chi": "zh",
    "zho": "zh",
    "chinese": "zh",
    "cn": "zh",
}

_LANG_RE = re.compile(r"^[A-Za-z]{2,8}(-[A-Za-z0-9]{1,8})*$")


def _err(code: str, message: str, **extra: Any) -> int:
    payload: dict[str, Any] = {
        "ok": False,
        "performsModelInference": False,
        "engine": extra.pop("engine", DEFAULT_ENGINE),
        "modelId": extra.pop("modelId", ""),
        "sourceLang": extra.pop("sourceLang", ""),
        "targetLang": extra.pop("targetLang", ""),
        "elapsedMs": extra.pop("elapsedMs", 0),
        "segments": extra.pop("segments", []),
        "errorCode": code,
        "message": message,
        "schemaVersion": SCHEMA_VERSION,
    }
    payload.update(extra)
    print(json.dumps(payload, ensure_ascii=False, separators=(",", ":")))
    return 1


def _normalize_lang(value: str) -> str:
    raw = (value or "").strip()
    if not raw:
        return ""
    lowered = raw.replace("_", "-").lower()
    if lowered in LANG_ALIASES:
        return LANG_ALIASES[lowered]
    primary = lowered.split("-", 1)[0]
    if primary in LANG_ALIASES:
        return LANG_ALIASES[primary]
    if primary in {"en", "zh"}:
        return primary
    return primary or lowered


def _configure_env(model_dir: Path) -> None:
    model_dir.mkdir(parents=True, exist_ok=True)
    packages = model_dir / "argos-packages"
    packages.mkdir(parents=True, exist_ok=True)
    xdg_data = model_dir / "xdg-data"
    xdg_cache = model_dir / "xdg-cache"
    xdg_data.mkdir(parents=True, exist_ok=True)
    xdg_cache.mkdir(parents=True, exist_ok=True)
    (model_dir / "hf").mkdir(parents=True, exist_ok=True)
    (model_dir / "torch").mkdir(parents=True, exist_ok=True)
    (model_dir / "stanza").mkdir(parents=True, exist_ok=True)
    (model_dir / "downloads").mkdir(parents=True, exist_ok=True)
    os.environ["ARGOS_PACKAGES_DIR"] = str(packages)
    os.environ["ARGOS_DEVICE_TYPE"] = os.environ.get("ARGOS_DEVICE_TYPE", "cpu")
    os.environ["ARGOS_CHUNK_TYPE"] = os.environ.get("ARGOS_CHUNK_TYPE", "MINISBD")
    os.environ["XDG_DATA_HOME"] = str(xdg_data)
    os.environ["XDG_CACHE_HOME"] = str(xdg_cache)
    os.environ["HF_HOME"] = str(model_dir / "hf")
    os.environ["TORCH_HOME"] = str(model_dir / "torch")
    os.environ["STANZA_RESOURCES_DIR"] = str(model_dir / "stanza")


def _as_int(value: Any, default: int = 0) -> int:
    if value is None:
        return default
    if isinstance(value, bool):
        raise ValueError("boolean is not an integer")
    if isinstance(value, int):
        return value
    if isinstance(value, float):
        return int(round(value))
    if isinstance(value, str) and value.strip():
        return int(value.strip())
    raise ValueError(f"expected an integer, got {value!r}")


def _as_bool(value: Any, default: bool = False) -> bool:
    if value is None:
        return default
    if isinstance(value, bool):
        return value
    if isinstance(value, str):
        lowered = value.strip().lower()
        if lowered in {"true", "1"}:
            return True
        if lowered in {"false", "0"}:
            return False
    raise ValueError(f"expected a boolean, got {value!r}")


def _as_string_list(value: Any) -> list[str]:
    if value is None:
        return []
    if isinstance(value, str):
        return [value] if value else []
    if isinstance(value, list):
        return [str(item) for item in value if item is not None and str(item) != ""]
    raise ValueError(f"expected a string list, got {value!r}")


def _segment_from_obj(raw: Any, index: int) -> dict[str, Any]:
    if not isinstance(raw, dict):
        raise ValueError(f"segment {index} is not an object")
    ident = raw.get("id")
    if ident is None or str(ident).strip() == "":
        ident = f"seg-{index + 1}"
    source = raw.get("sourceText")
    if source is None:
        source = raw.get("text", raw.get("primaryText", ""))
    translated = raw.get("translatedText")
    if translated is None:
        translated = raw.get("secondaryText", "")
    start_ms = _as_int(raw.get("startMs"), 0)
    end_ms = _as_int(raw.get("endMs"), start_ms)
    if start_ms < 0 or end_ms < start_ms:
        raise ValueError(f"segment {ident} has invalid startMs/endMs")
    segment: dict[str, Any] = {
        "id": str(ident),
        "startMs": start_ms,
        "endMs": end_ms,
        "sourceText": str(source or ""),
        "translatedText": str(translated or ""),
        "manuallyEdited": _as_bool(raw.get("manuallyEdited")),
        "protected": _as_bool(raw.get("protected")),
        "editedByUser": _as_bool(raw.get("editedByUser")),
        "handEdited": _as_bool(raw.get("handEdited")),
        "locked": _as_bool(raw.get("locked")),
        "manualFields": _as_string_list(raw.get("manualFields")),
    }
    if "words" in raw:
        segment["words"] = raw["words"]
    return segment


def _load_input(path: Path) -> tuple[list[dict[str, Any]], str, str, str]:
    payload = json.loads(path.read_text(encoding="utf-8"))
    source_lang = ""
    target_lang = ""
    model_id = ""
    raw_segments: Any
    if isinstance(payload, list):
        raw_segments = payload
    elif isinstance(payload, dict):
        source_lang = str(payload.get("sourceLang") or payload.get("source-lang") or "")
        target_lang = str(payload.get("targetLang") or payload.get("target-lang") or "")
        model_id = str(payload.get("modelId") or "")
        raw_segments = (
            payload.get("segments")
            or payload.get("captions")
            or payload.get("cues")
            or []
        )
    else:
        raise ValueError("input JSON must be an object or a list of segments")
    if not isinstance(raw_segments, list):
        raise ValueError("segments must be a list")
    segments = [_segment_from_obj(item, i) for i, item in enumerate(raw_segments)]
    return segments, source_lang, target_lang, model_id


def _package_model_id(package: Any, from_code: str, to_code: str) -> str:
    version = getattr(package, "package_version", None) or getattr(package, "argos_version", "")
    code = getattr(package, "code", None) or f"translate-{from_code}_{to_code}"
    if version:
        return f"{code}-{version}"
    return str(code)


def _find_local_argosmodel(model_dir: Path, from_code: str, to_code: str) -> Path | None:
    downloads = model_dir / "downloads"
    if not downloads.is_dir():
        return None
    patterns = [
        f"translate-{from_code}_{to_code}*.argosmodel",
        f"translate-{from_code}-{to_code}*.argosmodel",
    ]
    matches: list[Path] = []
    for pattern in patterns:
        matches.extend(sorted(downloads.glob(pattern)))
    return matches[0] if matches else None


def _ensure_package(
    model_dir: Path,
    from_code: str,
    to_code: str,
    download: bool,
) -> tuple[str | None, str | None, str | None]:
    # Returns (model_id, error_code, error_message).
    import argostranslate.package as pkg

    installed = [
        p
        for p in pkg.get_installed_packages()
        if _normalize_lang(getattr(p, "from_code", "")) == from_code
        and _normalize_lang(getattr(p, "to_code", "")) == to_code
    ]
    if installed:
        return _package_model_id(installed[0], from_code, to_code), None, None

    local = _find_local_argosmodel(model_dir, from_code, to_code)
    if local is not None:
        pkg.install_from_path(local)
        installed = [
            p
            for p in pkg.get_installed_packages()
            if _normalize_lang(p.from_code) == from_code
            and _normalize_lang(p.to_code) == to_code
        ]
        if installed:
            return _package_model_id(installed[0], from_code, to_code), None, None

    if not download:
        return (
            None,
            "CAPTION_TRANSLATE_MODEL_MISSING",
            f"No installed Argos package for {from_code}->{to_code} under {model_dir}. "
            "Place a .argosmodel in downloads/ or pass --download-model.",
        )

    try:
        pkg.update_package_index()
        available = pkg.get_available_packages()
        match = next(
            (
                p
                for p in available
                if _normalize_lang(p.from_code) == from_code
                and _normalize_lang(p.to_code) == to_code
            ),
            None,
        )
    except Exception as exc:  # noqa: BLE001
        return (
            None,
            "CAPTION_TRANSLATE_MODEL_MISSING",
            f"Failed to query the Argos package index: {exc}",
        )
    if match is None:
        return (
            None,
            "CAPTION_TRANSLATE_UNSUPPORTED_LANGUAGE_PAIR",
            f"The official Argos index has no package for {from_code}->{to_code}.",
        )
    try:
        downloaded = Path(match.download())
        version = getattr(match, "package_version", "pkg")
        stable = model_dir / "downloads" / f"translate-{from_code}_{to_code}-{version}.argosmodel"
        try:
            if downloaded.resolve() != stable.resolve():
                stable.write_bytes(downloaded.read_bytes())
        except OSError:
            pass
        pkg.install_from_path(downloaded)
    except Exception as exc:  # noqa: BLE001
        return (
            None,
            "CAPTION_TRANSLATE_MODEL_MISSING",
            f"Failed to download or install the Argos package for {from_code}->{to_code}: {exc}",
        )
    installed = [
        p
        for p in pkg.get_installed_packages()
        if _normalize_lang(p.from_code) == from_code
        and _normalize_lang(p.to_code) == to_code
    ]
    if not installed:
        return (
            None,
            "CAPTION_TRANSLATE_MODEL_MISSING",
            f"Argos package for {from_code}->{to_code} installed but not visible.",
        )
    return _package_model_id(installed[0], from_code, to_code), None, None


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Local Argos Translate caption translator (offline, no paid API)"
    )
    parser.add_argument("--input", required=True, help="Input caption JSON path")
    parser.add_argument("--output", default="", help="Optional output JSON path")
    parser.add_argument("-s", "--source-lang", default="", help="Source language code, e.g. en")
    parser.add_argument("-t", "--target-lang", default="", help="Target language code, e.g. zh")
    parser.add_argument(
        "--model-dir",
        default=os.environ.get("STUDIO_TRANSLATE_MODEL_DIR", DEFAULT_MODEL_DIR),
    )
    parser.add_argument(
        "--model-id",
        default="",
        help="Optional model id override recorded in the report",
    )
    parser.add_argument(
        "--download-model",
        action="store_true",
        help="Allow downloading a missing official package",
    )
    parser.add_argument("--engine", default=DEFAULT_ENGINE)
    args = parser.parse_args(argv)

    if args.engine and args.engine != DEFAULT_ENGINE:
        return _err(
            "CAPTION_TRANSLATE_RUNTIME_UNAVAILABLE",
            f"Unsupported engine {args.engine!r}; this runner implements {DEFAULT_ENGINE}",
            engine=args.engine,
        )

    input_path = Path(args.input)
    if not input_path.is_file():
        return _err(
            "CAPTION_TRANSLATE_INVALID_REQUEST",
            f"input not found: {input_path}",
        )

    try:
        segments, file_source, file_target, file_model = _load_input(input_path)
    except Exception as exc:  # noqa: BLE001
        return _err(
            "CAPTION_TRANSLATE_INVALID_REQUEST",
            f"failed to read input JSON: {exc}",
        )

    source_lang = args.source_lang or file_source
    target_lang = args.target_lang or file_target
    if not source_lang or not target_lang:
        return _err(
            "CAPTION_TRANSLATE_INVALID_REQUEST",
            "sourceLang and targetLang are required (flags or input JSON)",
            sourceLang=source_lang,
            targetLang=target_lang,
        )
    if not _LANG_RE.match(source_lang) or not _LANG_RE.match(target_lang):
        return _err(
            "CAPTION_TRANSLATE_INVALID_REQUEST",
            f"invalid language codes: {source_lang!r} -> {target_lang!r}",
            sourceLang=source_lang,
            targetLang=target_lang,
        )

    from_code = _normalize_lang(source_lang)
    to_code = _normalize_lang(target_lang)
    model_dir = Path(args.model_dir)
    _configure_env(model_dir)

    try:
        import argostranslate.package  # noqa: F401
        import argostranslate.translate
    except Exception as exc:  # noqa: BLE001
        return _err(
            "CAPTION_TRANSLATE_RUNTIME_UNAVAILABLE",
            f"argostranslate import failed: {exc}",
            sourceLang=source_lang,
            targetLang=target_lang,
            engine=DEFAULT_ENGINE,
            hint="Install into /workspace/venv-translate (not inside the git repo)",
        )

    model_id, err_code, err_msg = _ensure_package(
        model_dir, from_code, to_code, args.download_model
    )
    if err_code:
        return _err(
            err_code,
            err_msg or "model unavailable",
            sourceLang=source_lang,
            targetLang=target_lang,
            engine=DEFAULT_ENGINE,
        )

    translation = argostranslate.translate.get_translation_from_codes(from_code, to_code)
    if translation is None:
        return _err(
            "CAPTION_TRANSLATE_UNSUPPORTED_LANGUAGE_PAIR",
            f"No installed Argos translation for {from_code}->{to_code}",
            sourceLang=source_lang,
            targetLang=target_lang,
            engine=DEFAULT_ENGINE,
            modelId=model_id or "",
        )

    t0 = time.time()
    out_segments: list[dict[str, Any]] = []
    try:
        for segment in segments:
            text = segment["sourceText"]
            if text.strip() == "":
                translated = ""
            else:
                translated = translation.translate(text)
                if translated is None:
                    raise RuntimeError(
                        f"translator returned no text for segment {segment['id']}"
                    )
                translated = str(translated)
            out = dict(segment)
            out["translatedText"] = translated
            out_segments.append(out)
    except Exception as exc:  # noqa: BLE001
        return _err(
            "CAPTION_TRANSLATE_FAILED",
            str(exc),
            sourceLang=source_lang,
            targetLang=target_lang,
            engine=DEFAULT_ENGINE,
            modelId=model_id or "",
        )
    elapsed_ms = int(round((time.time() - t0) * 1000))

    payload = {
        "ok": True,
        "performsModelInference": True,
        "engine": DEFAULT_ENGINE,
        "modelId": args.model_id or file_model or model_id or "",
        "sourceLang": source_lang,
        "targetLang": target_lang,
        "elapsedMs": elapsed_ms,
        "segments": out_segments,
        "errorCode": "",
        "message": "",
        "schemaVersion": SCHEMA_VERSION,
    }
    if not payload["modelId"]:
        return _err(
            "CAPTION_TRANSLATE_FAILED",
            "inference ran but modelId is empty; refusing to claim a nameless model",
            sourceLang=source_lang,
            targetLang=target_lang,
            engine=DEFAULT_ENGINE,
            elapsedMs=elapsed_ms,
        )
    rendered = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    if args.output:
        output_path = Path(args.output)
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_path.write_text(rendered + "\n", encoding="utf-8")
    print(rendered)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
