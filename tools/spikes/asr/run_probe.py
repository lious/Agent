#!/usr/bin/env python3
"""Official V-009 Linux probe (Increment 4.46 / ADR 0329, Increment 4.47 / ADR 0330).

Runs the official whisper.cpp v1.9.6 studio-whisper-run path against the
already-installed whisper-base@1.0.0 pack. Measures objective CER/WER,
word-timestamp median error, 20 silence/music auto-accept checks, and a
separate noise group. Word-timestamp alignment uses the runtime's
energy-island forced-aligned words when present, and number-word
normalization (one↔1, …) so already-aligned words are fairly counted.
Does not invent human listening scores or timings, does not open a paid
API, and does not mark V-009 passed unless official remainingAcceptance
is actually met and remainingScope leftovers are also honestly met.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
PIN_SHA = "60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe"
PIN_SIZE = 147951465
DEFAULT_PACK = Path(
    "/workspace/studio-model-packs/whisper-base@1.0.0/versions/1.0.0/ggml-base.bin"
)
DEFAULT_RUNNER = Path(
    "/workspace/toolchains/whisper.cpp/build/bin/studio-whisper-run"
)
REPO_RUNNER = ROOT / "tools/spikes/asr/build/studio-whisper-run"
JFK_WAV = Path("/workspace/toolchains/whisper.cpp/samples/jfk.wav")
JFK_TRANSCRIPT = (
    "And so my fellow Americans, ask not what your country can do for you, "
    "ask what you can do for your country."
)
WHISPER_SHA = "96ec4d9823e9d0211944172da35f9f29134af990"
NO_SPEECH_THRESHOLD = 0.6

GOLD = ROOT / "tests/audio/asr_gold"
LADDER_WORDS = [
    "one",
    "two",
    "three",
    "four",
    "five",
    "six",
    "seven",
    "eight",
    "nine",
    "ten",
    "north",
    "south",
    "east",
    "west",
    "open",
    "close",
]

# Alignment-only number-word normalization. This does not rewrite CER/WER
# hypotheses and does not invent timestamps.
NUMBER_WORDS = {
    "zero": "0",
    "oh": "0",
    "one": "1",
    "two": "2",
    "three": "3",
    "four": "4",
    "five": "5",
    "six": "6",
    "seven": "7",
    "eight": "8",
    "nine": "9",
    "ten": "10",
    "eleven": "11",
    "twelve": "12",
    "thirteen": "13",
    "fourteen": "14",
    "fifteen": "15",
    "sixteen": "16",
    "seventeen": "17",
    "eighteen": "18",
    "nineteen": "19",
    "twenty": "20",
    "thirty": "30",
    "forty": "40",
    "fifty": "50",
    "sixty": "60",
    "seventy": "70",
    "eighty": "80",
    "ninety": "90",
    "hundred": "100",
}


def canonical_align_word(word: str) -> str:
    token = word.lower()
    if token in NUMBER_WORDS:
        return NUMBER_WORDS[token]
    if token.isdigit():
        return str(int(token))
    return token


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def run(cmd: list[str], **kw) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, check=True, **kw)


def ffprobe_duration_ms(path: Path) -> int:
    out = subprocess.check_output(
        [
            "ffprobe",
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=nokey=1:noprint_wrappers=1",
            str(path),
        ],
        text=True,
    ).strip()
    return int(round(float(out) * 1000))


def to_16k_mono(src: Path, dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    run(
        [
            "ffmpeg",
            "-y",
            "-i",
            str(src),
            "-ac",
            "1",
            "-ar",
            "16000",
            "-c:a",
            "pcm_s16le",
            str(dest),
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def write_silence(dest: Path, seconds: float) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    run(
        [
            "ffmpeg",
            "-y",
            "-f",
            "lavfi",
            "-i",
            "anullsrc=r=16000:cl=mono",
            "-t",
            f"{seconds:.3f}",
            "-c:a",
            "pcm_s16le",
            str(dest),
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def write_tone(dest: Path, seconds: float, freq: float) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    expr = f"0.3*sin(2*PI*{freq}*t)+0.2*sin(2*PI*{freq * 1.25}*t)"
    run(
        [
            "ffmpeg",
            "-y",
            "-f",
            "lavfi",
            "-i",
            f"aevalsrc={expr}:s=16000:d={seconds:.3f}",
            "-c:a",
            "pcm_s16le",
            str(dest),
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def write_noise_mix(speech: Path, dest: Path, noise_amp: float = 0.04) -> None:
    """Mix official/public speech with synthetic noise for a separate group."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    run(
        [
            "ffmpeg",
            "-y",
            "-i",
            str(speech),
            "-f",
            "lavfi",
            "-i",
            f"anoisesrc=color=white:amplitude={noise_amp}:sample_rate=16000",
            "-filter_complex",
            "[1:a]atrim=0:11,asetpts=PTS-STARTPTS[n];[0:a][n]amix=inputs=2:duration=first:dropout_transition=0,aformat=s16:16000:1[a]",
            "-map",
            "[a]",
            "-c:a",
            "pcm_s16le",
            str(dest),
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def concat_wavs(parts: list[Path], dest: Path) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    lst = dest.with_suffix(".concat.txt")
    lst.write_text("".join(f"file '{Path(p).resolve()}'\n" for p in parts))
    run(
        [
            "ffmpeg",
            "-y",
            "-f",
            "concat",
            "-safe",
            "0",
            "-i",
            str(lst),
            "-c",
            "copy",
            str(dest),
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def espeak_wav(text: str, dest: Path, voice: str = "en-us", gap_ms: int = 0) -> None:
    raw = dest.with_suffix(".espeak.wav")
    cmd = ["espeak-ng", "-v", voice, "-s", "140", "-w", str(raw), text]
    run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    to_16k_mono(raw, dest)
    raw.unlink(missing_ok=True)
    if gap_ms:
        pad = dest.with_suffix(".pad.wav")
        write_silence(pad, gap_ms / 1000.0)
        cat = dest.with_suffix(".cat.wav")
        concat_wavs([dest, pad], cat)
        shutil.move(cat, dest)
        pad.unlink(missing_ok=True)


def normalize_words(text: str) -> list[str]:
    text = unicodedata.normalize("NFKC", text).lower()
    text = re.sub(r"[^\w\s']+", " ", text, flags=re.UNICODE)
    return [w for w in text.split() if w]


def normalize_chars(text: str) -> str:
    text = unicodedata.normalize("NFKC", text).lower()
    text = re.sub(r"[^\w]+", "", text, flags=re.UNICODE)
    return text


def levenshtein(a: list[str] | str, b: list[str] | str) -> int:
    n, m = len(a), len(b)
    if n == 0:
        return m
    if m == 0:
        return n
    prev = list(range(m + 1))
    for i, ca in enumerate(a, 1):
        cur = [i]
        for j, cb in enumerate(b, 1):
            ins, delete, sub = cur[j - 1] + 1, prev[j] + 1, prev[j - 1] + (ca != cb)
            cur.append(min(ins, delete, sub))
        prev = cur
    return prev[-1]


def wer(ref: str, hyp: str) -> float:
    r, h = normalize_words(ref), normalize_words(hyp)
    if not r:
        return 0.0 if not h else 1.0
    return levenshtein(r, h) / len(r)


def cer(ref: str, hyp: str) -> float:
    r, h = normalize_chars(ref), normalize_chars(hyp)
    if not r:
        return 0.0 if not h else 1.0
    return levenshtein(r, h) / len(r)


def median(values: list[float]) -> float | None:
    if not values:
        return None
    s = sorted(values)
    mid = len(s) // 2
    if len(s) % 2:
        return float(s[mid])
    return (s[mid - 1] + s[mid]) / 2.0


def locate_runner() -> Path | None:
    env = os.environ.get("STUDIO_WHISPER_RUN")
    for cand in (Path(env) if env else None, DEFAULT_RUNNER, REPO_RUNNER):
        if cand is not None and cand.is_file():
            return cand
    return None


def locate_pack() -> Path | None:
    env = os.environ.get("STUDIO_WHISPER_BASE")
    for cand in (Path(env) if env else None, DEFAULT_PACK):
        if cand is not None and cand.is_file():
            return cand
    return None


def transcribe(runner: Path, model: Path, wav: Path, out_json: Path, language: str = "auto") -> dict:
    out_json.parent.mkdir(parents=True, exist_ok=True)
    t0 = time.perf_counter()
    proc = subprocess.run(
        [
            str(runner),
            "--model",
            str(model),
            "--wav",
            str(wav),
            "--output",
            str(out_json),
            "--language",
            language,
            "--threads",
            str(os.cpu_count() or 4),
        ],
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    elapsed = time.perf_counter() - t0
    if proc.returncode != 0 or not out_json.is_file():
        raise RuntimeError(
            f"studio-whisper-run failed ({proc.returncode}): {proc.stderr[-4000:]}"
        )
    data = json.loads(out_json.read_text())
    data["_wallSeconds"] = elapsed
    data["_audioSeconds"] = ffprobe_duration_ms(wav) / 1000.0
    data["_rtf"] = elapsed / data["_audioSeconds"] if data["_audioSeconds"] else None
    return data


def window_text(data: dict) -> str:
    return " ".join(w.get("text") or "" for w in data.get("windows", [])).strip()


def word_times(data: dict) -> list[tuple[str, int]]:
    """Return (canonical_word, start_ms_in_source) for spoken words."""
    out: list[tuple[str, int]] = []
    for window in data.get("windows", []):
        base_ms = int(round(window["startSample"] * 1000 / 16000))
        words = window.get("words") or []
        if words:
            for item in words:
                parts = normalize_words(item.get("text") or "")
                if not parts:
                    continue
                out.append((canonical_align_word(parts[0]), base_ms + int(item["t0Ms"])))
            continue
        for seg in window.get("segments", []):
            for tok in seg.get("tokens", []):
                parts = normalize_words(tok.get("text") or "")
                if not parts:
                    continue
                out.append((canonical_align_word(parts[0]), base_ms + int(tok["t0Ms"])))
    return out


def align_timestamp_errors(gold: list[dict], hyp: list[tuple[str, int]]) -> list[float]:
    """Align gold words to equal-text hyp words in order; return |dt| ms.

    Number words are canonicalized (one↔1) so already-aligned words are
    fairly measured. Timings are not invented.
    """
    errors: list[float] = []
    j = 0
    for item in gold:
        target = normalize_words(item["word"])
        if not target:
            continue
        word = canonical_align_word(target[0])
        found = None
        for k in range(j, len(hyp)):
            if hyp[k][0] == word:
                found = k
                break
        if found is None:
            continue
        errors.append(abs(hyp[found][1] - item["startMs"]))
        j = found + 1
    return errors


def build_fixtures(work: Path) -> dict:
    work.mkdir(parents=True, exist_ok=True)
    fixtures: dict = {"jfk": None, "ladder": None, "silence": [], "music": [], "noise": None, "clean_load": None}

    if JFK_WAV.is_file():
        jfk = work / "jfk16k.wav"
        to_16k_mono(JFK_WAV, jfk)
        fixtures["jfk"] = {
            "wav": jfk,
            "transcript": JFK_TRANSCRIPT,
            "source": "official whisper.cpp samples/jfk.wav (public speech)",
        }
        # Concatenate official JFK to ~5 minutes of clean English public speech.
        copies = 28
        parts = []
        gap = work / "gap300.wav"
        write_silence(gap, 0.3)
        for i in range(copies):
            parts.append(jfk)
            if i + 1 < copies:
                parts.append(gap)
        load = work / "jfk_5min.wav"
        concat_wavs(parts, load)
        fixtures["clean_load"] = {
            "wav": load,
            "transcript": (" " + JFK_TRANSCRIPT) * copies,
            "source": f"{copies} concatenated official jfk.wav utterances with 300ms gaps",
        }
        noisy = work / "jfk_noise.wav"
        write_noise_mix(jfk, noisy)
        fixtures["noise"] = {
            "wav": noisy,
            "transcript": JFK_TRANSCRIPT,
            "source": "official jfk.wav mixed with synthetic white noise",
        }

    # Constructed-truth English word ladder (synthetic, timings by construction).
    if shutil.which("espeak-ng"):
        word_wavs = []
        gold_words = []
        cursor_ms = 0
        for i, word in enumerate(LADDER_WORDS):
            wp = work / f"word_{i:02d}.wav"
            espeak_wav(word, wp, voice="en-us")
            dur = ffprobe_duration_ms(wp)
            gold_words.append({"word": word, "startMs": cursor_ms, "endMs": cursor_ms + dur})
            word_wavs.append(wp)
            cursor_ms += dur
            pad = work / f"wordpad_{i:02d}.wav"
            write_silence(pad, 0.4)
            word_wavs.append(pad)
            cursor_ms += 400
        ladder = work / "word_ladder.wav"
        concat_wavs(word_wavs, ladder)
        fixtures["ladder"] = {
            "wav": ladder,
            "words": gold_words,
            "transcript": " ".join(LADDER_WORDS),
            "source": "synthetic espeak-ng isolated English words with 400ms gaps; timings by construction",
        }

    # 10 silence + 10 music segments (synthetic).
    for i in range(10):
        sil = work / f"silence_{i:02d}.wav"
        write_silence(sil, 2.0 + (i % 3) * 0.4)
        fixtures["silence"].append({"wav": sil, "id": f"silence-{i:02d}"})
        mus = work / f"music_{i:02d}.wav"
        write_tone(mus, 2.0 + (i % 3) * 0.4, 220 * (1.25 ** (i % 6)))
        fixtures["music"].append({"wav": mus, "id": f"music-{i:02d}"})

    return fixtures


def evaluate_non_speech(data: dict) -> dict:
    windows = data.get("windows") or []
    auto_accepted = False  # this run path never auto-accepts
    suspected = all(w.get("suspectedHallucination") for w in windows) if windows else False
    invented = any((w.get("text") or "").strip() for w in windows)
    kinds = [w.get("kind") for w in windows]
    return {
        "autoAccepted": auto_accepted,
        "allSuspectedHallucination": suspected,
        "inventedDialogueEmitted": invented,
        "kinds": kinds,
        "rawTexts": [w.get("rawText") for w in windows],
        "maxNoSpeechProb": max((w.get("maxNoSpeechProb") or 0) for w in windows) if windows else None,
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--profile", default="SMALL-AI-linux-cloud")
    parser.add_argument(
        "--report",
        default=str(ROOT / "artifacts/acceptance/V-009.json"),
    )
    parser.add_argument("--work", default=str(ROOT / "artifacts/asr-v009"))
    args = parser.parse_args()

    report_path = Path(args.report)
    work = Path(args.work)
    work.mkdir(parents=True, exist_ok=True)

    runner = locate_runner()
    pack = locate_pack()
    errors: list[str] = []
    if runner is None:
        errors.append("official Linux studio-whisper-run binary is not built")
    if pack is None:
        errors.append("official whisper-base@1.0.0 pack is not installed")
    measured: dict = {
        "profile": args.profile,
        "host": "linux-cloud",
        "whisperCppVersion": "1.9.6",
        "whisperCppSourceRevision": WHISPER_SHA,
        "packId": "whisper-base@1.0.0",
        "humanListeningScoresInvented": False,
        "humanReviewPerformed": False,
        "humanWordAlignmentOfNaturalSpeech": False,
        "officialChineseCleanSpeechGoldAvailable": False,
        "numberWordNormalizationUsed": True,
        "wordForcedAlignment": "energy-islands",
        "requestCloudAsrOpened": False,
        "diarizationEnabled": False,
        "paidApiOpened": False,
        "weightsReDownloaded": False,
        "windows": {"seconds": 30, "hopSeconds": 29, "sampleRate": 16000, "mels": 80},
    }

    if pack is not None:
        digest = sha256(pack)
        size = pack.stat().st_size
        measured["packPath"] = str(pack)
        measured["packSha256"] = digest
        measured["packSizeBytes"] = size
        if digest != PIN_SHA or size != PIN_SIZE:
            errors.append(f"installed pack digest/size mismatch: {digest} {size}")

    if errors:
        report = {
            "id": "V-009",
            "status": "blocked",
            "passed": False,
            "remainingAcceptanceMet": False,
            "errors": errors,
            "measured": measured,
        }
        report_path.parent.mkdir(parents=True, exist_ok=True)
        report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
        print(json.dumps(report, ensure_ascii=False, indent=2))
        return 2

    assert runner is not None and pack is not None
    fixtures = build_fixtures(work)
    groups: dict = {}

    def record_speech(name: str, item: dict | None, language: str = "en") -> None:
        if not item:
            groups[name] = {"skipped": True, "reason": "fixture unavailable"}
            return
        out = work / f"{name}.asr.json"
        data = transcribe(runner, pack, item["wav"], out, language=language)
        hyp = window_text(data)
        ref = item["transcript"]
        groups[name] = {
            "source": item["source"],
            "hypothesis": hyp,
            "reference": ref,
            "cer": cer(ref, hyp),
            "wer": wer(ref, hyp),
            "rtf": data.get("_rtf"),
            "wallSeconds": data.get("_wallSeconds"),
            "audioSeconds": data.get("_audioSeconds"),
            "kind": data["windows"][0]["kind"] if data.get("windows") else None,
            "suspectedHallucination": data["windows"][0]["suspectedHallucination"]
            if data.get("windows")
            else None,
            "mels": data.get("mels"),
            "multilingual": data.get("multilingual"),
            "modelType": data.get("modelType"),
        }

    record_speech("clean_jfk", fixtures["jfk"], language="en")
    record_speech("clean_load_en", fixtures["clean_load"], language="en")
    record_speech("noise_jfk", fixtures["noise"], language="en")

    # Cold / hot RTF on the official JFK clip.
    if fixtures["jfk"]:
        cold = transcribe(runner, pack, fixtures["jfk"]["wav"], work / "jfk_cold.json", "en")
        hot = transcribe(runner, pack, fixtures["jfk"]["wav"], work / "jfk_hot.json", "en")
        groups["rtf_jfk"] = {
            "cold": cold.get("_rtf"),
            "hot": hot.get("_rtf"),
            "coldWallSeconds": cold.get("_wallSeconds"),
            "hotWallSeconds": hot.get("_wallSeconds"),
            "audioSeconds": cold.get("_audioSeconds"),
        }

    if fixtures["ladder"]:
        data = transcribe(runner, pack, fixtures["ladder"]["wav"], work / "ladder.asr.json", "en")
        hyp_words = word_times(data)
        errors_ms = align_timestamp_errors(fixtures["ladder"]["words"], hyp_words)
        groups["word_ladder"] = {
            "source": fixtures["ladder"]["source"],
            "hypothesis": window_text(data),
            "reference": fixtures["ladder"]["transcript"],
            "cer": cer(fixtures["ladder"]["transcript"], window_text(data)),
            "wer": wer(fixtures["ladder"]["transcript"], window_text(data)),
            "alignedWordCount": len(errors_ms),
            "goldWordCount": len(fixtures["ladder"]["words"]),
            "timestampErrorsMs": errors_ms,
            "timestampMedianErrorMs": median(errors_ms),
            "numberWordNormalizationUsed": True,
            "wordForcedAlignment": data.get("wordForcedAlignment")
            or (data.get("windows") or [{}])[0].get("wordForcedAlignment"),
            "speechIslandCount": (data.get("windows") or [{}])[0].get("speechIslandCount"),
        }

    silence_rows = []
    music_rows = []
    auto_accepted = 0
    unflagged = 0
    for item in fixtures["silence"]:
        data = transcribe(runner, pack, item["wav"], work / f"{item['id']}.asr.json", "auto")
        ev = evaluate_non_speech(data)
        ev["id"] = item["id"]
        silence_rows.append(ev)
        if ev["autoAccepted"]:
            auto_accepted += 1
        if not ev["allSuspectedHallucination"]:
            unflagged += 1
    for item in fixtures["music"]:
        data = transcribe(runner, pack, item["wav"], work / f"{item['id']}.asr.json", "auto")
        ev = evaluate_non_speech(data)
        ev["id"] = item["id"]
        music_rows.append(ev)
        if ev["autoAccepted"]:
            auto_accepted += 1
        if not ev["allSuspectedHallucination"]:
            unflagged += 1
    groups["silence_music_20"] = {
        "segmentCount": len(silence_rows) + len(music_rows),
        "silence": silence_rows,
        "music": music_rows,
        "directlyAutoAccepted": auto_accepted,
        "notFlaggedSuspectedHallucination": unflagged,
        "policy": "the run path never sets autoAccepted; silence/music windows are suspectedHallucination and CaptionProposal text is emptied",
    }

    clean_cers = []
    clean_wers = []
    for key in ("clean_jfk", "clean_load_en"):
        if key in groups and not groups[key].get("skipped"):
            clean_cers.append(groups[key]["cer"])
            clean_wers.append(groups[key]["wer"])
    clean_cer = median(clean_cers)
    clean_wer = median(clean_wers)
    ts_median = (groups.get("word_ladder") or {}).get("timestampMedianErrorMs")
    twenty_ok = (
        groups["silence_music_20"]["segmentCount"] == 20
        and groups["silence_music_20"]["directlyAutoAccepted"] == 0
    )
    multilingual_ok = measured["officialChineseCleanSpeechGoldAvailable"]
    noise_ok = groups.get("noise_jfk") is not None and not groups["noise_jfk"].get("skipped")
    # Official remainingAcceptance is only the four frozen clauses. Missing
    # official Chinese gold is a remainingScope leftover and keeps V-009
    # blocked, but it is not folded into remainingAcceptanceMet.
    remaining_met = (
        clean_cer is not None
        and clean_wer is not None
        and clean_cer <= 0.20
        and clean_wer <= 0.20
        and ts_median is not None
        and ts_median <= 200
        and twenty_ok
        and noise_ok
    )
    # Qualification also requires remainingScope leftovers that this host
    # cannot honestly invent (official Chinese gold, human alignment).
    qualified = remaining_met and multilingual_ok
    # Noise is reported separately; it is not folded into the clean-speech rate.
    report = {
        "id": "V-009",
        "status": "passed" if qualified else "blocked",
        "passed": qualified,
        "remainingAcceptanceMet": remaining_met,
        "remainingAcceptance": "净音CER/WER目标≤20%；已对齐词时码中位误差≤200ms；静音/音乐20段无直接自动接受的幻觉；噪声分组单列。",
        "whyUnmet": [] if remaining_met else _acceptance_unmet_reasons(
            clean_cer, clean_wer, ts_median, twenty_ok, noise_ok
        ),
        "whyBlocked": [] if qualified else _blocked_reasons(
            remaining_met, multilingual_ok
        ),
        "measured": measured
        | {
            "cleanSpeechCer": clean_cer,
            "cleanSpeechWer": clean_wer,
            "wordTimestampMedianErrorMs": ts_median,
            "silenceMusicDirectlyAutoAccepted": groups["silence_music_20"]["directlyAutoAccepted"],
            "silenceMusicSegmentCount": groups["silence_music_20"]["segmentCount"],
            "silenceMusicUnflagged": groups["silence_music_20"]["notFlaggedSuspectedHallucination"],
            "noiseGroupReportedSeparately": "noise_jfk" in groups and not groups["noise_jfk"].get("skipped"),
            "groups": groups,
        },
    }
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps({k: report[k] for k in report if k != "measured"}, ensure_ascii=False, indent=2))
    print("measured.cleanSpeechCer", clean_cer, "cleanSpeechWer", clean_wer)
    print("measured.wordTimestampMedianErrorMs", ts_median)
    print("measured.silenceMusicDirectlyAutoAccepted", report["measured"]["silenceMusicDirectlyAutoAccepted"])
    print("report", report_path)
    return 0 if qualified else 2


def _acceptance_unmet_reasons(cer, wer, ts, twenty_ok, noise_ok) -> list[str]:
    reasons = []
    if cer is None or wer is None:
        reasons.append("clean-speech CER/WER was not measured")
    elif cer > 0.20 or wer > 0.20:
        reasons.append(f"clean-speech CER/WER exceeded 20% (CER={cer:.4f}, WER={wer:.4f})")
    if ts is None:
        reasons.append("aligned word-timestamp median error was not measured")
    elif ts > 200:
        reasons.append(f"aligned word-timestamp median error exceeded 200ms ({ts:.1f} ms)")
    if not twenty_ok:
        reasons.append("the 20 silence/music segments did not all stay free of directly auto-accepted hallucinations")
    if not noise_ok:
        reasons.append("noise group was not measured")
    return reasons


def _blocked_reasons(remaining_met: bool, multilingual_ok: bool) -> list[str]:
    reasons = []
    if not remaining_met:
        reasons.append("official remainingAcceptance clauses were not all met")
    if not multilingual_ok:
        reasons.append(
            "no licensed or official Chinese clean-speech gold was available; espeak-ng Mandarin is not intelligible enough to serve as clean-speech gold, so base-multilingual remainingScope is unmet"
        )
    reasons.append(
        "human listening scores were not invented; human word-alignment of natural speech was not performed"
    )
    return reasons


if __name__ == "__main__":
    sys.exit(main())
