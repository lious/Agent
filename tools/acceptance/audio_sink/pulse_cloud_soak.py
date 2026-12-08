#!/usr/bin/env python3
"""ADR 0589 bounded cloud Pulse soak — official prepare/poll/dispatch path.

Run under:
  python3 tools/acceptance/audio_sink/run_private.py \\
    python3 tools/acceptance/audio_sink/pulse_cloud_soak.py

Label: covered_cloud_pulse_soak. reviewClaimed=false.
Does NOT claim I-023 official acceptance, 60s A-V ≤20ms, 真机, or human hearing.
"""
from __future__ import annotations

import array
import ctypes
import json
import math
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

LIB = os.environ.get(
    "STUDIO_MEDIA_LIBRARY",
    "/workspace/agent-media-native-peer/libstudio_media.so",
)


def native(lib=LIB):
    l = ctypes.CDLL(lib)
    l.sm_create.argtypes = [ctypes.c_char_p]
    l.sm_create.restype = ctypes.c_uint64
    l.sm_playback.argtypes = [ctypes.c_uint64, ctypes.c_char_p, ctypes.c_char_p]
    l.sm_playback.restype = ctypes.c_void_p
    l.sm_string_free.argtypes = [ctypes.c_void_p]
    l.sm_close.argtypes = [ctypes.c_uint64, ctypes.c_char_p]
    return l


def call(l, h, r, ns=b"test"):
    p = l.sm_playback(h, ns, json.dumps(r).encode())
    try:
        x = json.loads(ctypes.string_at(p))
    finally:
        l.sm_string_free(p)
    if not x["ok"]:
        raise RuntimeError(x["code"])
    return x["value"]


def wait(fn, predicate, timeout=8):
    end = time.monotonic() + timeout
    last = None
    while time.monotonic() < end:
        last = fn()
        if predicate(last):
            return last
        time.sleep(0.02)
    raise AssertionError(last)


def main():
    if os.environ.get("STUDIO_PULSE_TEST") != "1":
        # Re-enter under isolated Pulse/DBus (official harness).
        script = Path(__file__).resolve()
        runner = script.with_name("run_private.py")
        raise SystemExit(
            subprocess.call(
                [sys.executable, str(runner), sys.executable, str(script), *sys.argv[1:]],
                env={
                    **os.environ,
                    "STUDIO_MEDIA_LIBRARY": LIB,
                },
            )
        )

    report = {
        "schema": "studio.phase40.i023CloudPulseSoak.v1",
        "label": "covered_cloud_pulse_soak",
        "reviewClaimed": False,
        "officialI023Passed": False,
        "physicalDAC": False,
        "humanHearingClaim": False,
        "avSync60sClaimed": False,
        "pumpPolicyRequired": "pulse-event-poll-max2000us",
        "timezone": "Asia/Shanghai",
        "harness": "run_private.py",
    }

    with tempfile.TemporaryDirectory(prefix="pulse-cloud-pcm-") as root:
        d = Path(root)
        samples = 48000 * 12
        data = array.array(
            "f",
            (
                math.sin(2 * math.pi * 1000 * i / 48000) * 0.1
                for i in range(samples)
                for _ in range(2)
            ),
        )
        pcm = d / "tone.f32"
        pcm.write_bytes(data.tobytes())

        l = native()
        h = l.sm_create(b"test")
        try:
            # ±1 sample file/size contract
            for bad_count in (samples + 1, samples - 1):
                try:
                    call(
                        l,
                        h,
                        {
                            "op": "open",
                            "path": str(pcm),
                            "sampleCount": bad_count,
                            "sink": "studio_test",
                        },
                    )
                    raise AssertionError(f"off-by sampleCount={bad_count} accepted")
                except RuntimeError as e:
                    assert str(e) == "PLAYBACK_PCM_FILE", e
            report["pulseLengthPlusMinus1Sample"] = "PLAYBACK_PCM_FILE refused"

            call(
                l,
                h,
                {
                    "op": "open",
                    "path": str(pcm),
                    "sampleCount": samples,
                    "sink": "studio_test",
                },
            )
            status = lambda: call(l, h, {"op": "status"})
            first = wait(
                status,
                lambda s: s["state"] == "playing"
                and s.get("clockValid")
                and s["presentedSample"] > 4800,
            )
            assert first["pumpPolicy"] == "pulse-event-poll-max2000us", first
            assert first["eventSourcesDispatched"] > 0, first
            report["pumpPolicy"] = first["pumpPolicy"]
            report["eventSourcesDispatchedAtFirst"] = first[
                "eventSourcesDispatched"
            ]

            soak_deadline = time.monotonic() + 8
            max_ring = 0
            max_dispatch = first["eventSourcesDispatched"]
            last = first
            while time.monotonic() < soak_deadline:
                last = status()
                assert last["state"] in ("playing", "finished"), last
                assert last.get("pumpPolicy") == "pulse-event-poll-max2000us", last
                max_ring = max(max_ring, int(last.get("ringHighWaterFrames") or 0))
                max_dispatch = max(
                    max_dispatch, int(last.get("eventSourcesDispatched") or 0)
                )
                assert max_ring <= 8192, last
                assert int(last.get("serverMaxBytes") or 0) <= 32768, last
                time.sleep(0.05)
            assert last["presentedSample"] > first["presentedSample"] + 48000 * 2, (
                first,
                last,
            )
            report["soakPresentedDelta"] = (
                last["presentedSample"] - first["presentedSample"]
            )
            report["ringHighWaterFramesMax"] = max_ring
            report["eventSourcesDispatchedMax"] = max_dispatch

            call(l, h, {"op": "pause"})
            paused = wait(
                status, lambda s: s["state"] == "paused" and s.get("clockValid")
            )
            time.sleep(0.2)
            frozen = status()
            assert frozen["presentedSample"] == paused["presentedSample"], (
                paused,
                frozen,
            )
            report["pauseFrozenPresented"] = frozen["presentedSample"]

            call(l, h, {"op": "rebind", "sink": "second"})
            rebound = wait(
                status, lambda s: s.get("sink") == "second" and s.get("clockValid")
            )
            assert rebound["epoch"] > paused["epoch"], rebound
            report["rebindSink"] = rebound.get("sink")
            report["rebindEpoch"] = rebound["epoch"]

            call(l, h, {"op": "stop"})
            assert status()["state"] == "stopped"
            assert l.sm_close(h, b"test") == 0
            report["status"] = "passed"
            print(json.dumps(report, ensure_ascii=False))
        except BaseException:
            report["status"] = "failed"
            print(json.dumps(report, ensure_ascii=False), file=sys.stderr)
            raise


if __name__ == "__main__":
    main()
