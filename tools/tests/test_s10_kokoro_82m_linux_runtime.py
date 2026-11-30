"""4.53 official Linux Kokoro-82M runtime / V-014 probe checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "docs/implementation/evidence/s10-kokoro-82m-linux-runtime-v1"
LIB = ROOT / "packages/studio_voice"
PIN_SHA = "496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4"
KOKORO_SHA = "dfb907a02bba8152ca444717ca5d78747ccb4bec"
MISAKI_SHA = "fba1236595f2d2bf21d414ba6e57d25256afada3"
V014_RA = (
    "净文本回识别CER目标≤10%且人工可懂度中位≥4/5；拼接无NaN/clip；"
    "未知音素明确报错；离线网络请求=0。"
)
I033_FUND = "真实资金对账仍未打开"
I033_GRANT = "不代表许可grant"
LICENSE_CORE_SHA = "508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683"
BASE = "b8f6475512aecef092f715665c7556f2a6f2488d"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


class Kokoro82mLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / "contract.json").read_text())
        cls.report = json.loads((EV / "v014-report.json").read_text())
        cls.status = json.loads(
            (ROOT / "docs/implementation/task-status.json").read_text()
        )
        cls.i049 = next(item for item in cls.status["tasks"] if item["id"] == "I-049")
        cls.v014 = next(item for item in cls.status["tasks"] if item["id"] == "V-014")
        cls.i033 = next(item for item in cls.status["tasks"] if item["id"] == "I-033")
        cls.i010 = next(item for item in cls.status["tasks"] if item["id"] == "I-010")
        cls.v009 = next(item for item in cls.status["tasks"] if item["id"] == "V-009")
        cls.i046 = next(item for item in cls.status["tasks"] if item["id"] == "I-046")
        cls.v010 = next(item for item in cls.status["tasks"] if item["id"] == "V-010")
        cls.i047 = next(item for item in cls.status["tasks"] if item["id"] == "I-047")
        cls.v013 = next(item for item in cls.status["tasks"] if item["id"] == "V-013")
        cls.i048 = next(item for item in cls.status["tasks"] if item["id"] == "I-048")
        cls.i050 = next(item for item in cls.status["tasks"] if item["id"] == "I-050")
        cls.plan = (
            ROOT / "docs/studio/spec/s10-kokoro-82m-linux-runtime-v1.md"
        ).read_text()
        cls.adr = (
            ROOT / "docs/adr/0336-s10-kokoro-82m-linux-runtime.md"
        ).read_text()
        cls.runtime = (LIB / "lib/kokoro_linux_runtime.dart").read_text()
        cls.probe = (ROOT / "tools/spikes/kokoro/run_probe.py").read_text()
        cls.runner = (ROOT / "tools/spikes/kokoro/studio_kokoro_run.py").read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v014(self):
        self.assertEqual(self.contract["increment"], "4.53")
        self.assertEqual(self.contract["base"], BASE)
        self.assertEqual(self.contract["kokoroVersion"], "0.9.4")
        self.assertEqual(self.contract["kokoroSourceRevision"], KOKORO_SHA)
        self.assertEqual(self.contract["misakiVersion"], "0.9.4")
        self.assertEqual(self.contract["misakiSourceRevision"], MISAKI_SHA)
        self.assertEqual(self.contract["packDigestSha256"], PIN_SHA)
        self.assertTrue(self.contract["loadsInstalledOfficialPack"])
        self.assertTrue(self.contract["installViaSharedModule"])
        self.assertFalse(self.contract["secondDownloaderInvented"])
        self.assertFalse(self.contract["weightsReDownloadedInThisSlice"])
        self.assertFalse(self.contract["rnnoisePackIdInvented"])
        self.assertFalse(self.contract["newScunetPackIdInvented"])
        self.assertFalse(self.contract["v019Used"])
        self.assertFalse(self.contract["sherpaMultiLangTarballUsed"])
        self.assertFalse(self.contract["unofficialQuantizationUsed"])
        self.assertFalse(self.contract["espeakNgDataCopiedIntoPack"])
        self.assertFalse(self.contract["espeakRelicensedAsApache"])
        self.assertFalse(self.contract["kokoroApacheCoversEspeak"])
        self.assertFalse(self.contract["fakeTtsEngineInvented"])
        self.assertFalse(self.contract["ttsClaimedAsSinging"])
        self.assertFalse(self.contract["whisperPackUninstalledInThisSlice"])
        self.assertFalse(self.contract["demucsPackUninstalledInThisSlice"])
        self.assertFalse(self.contract["realesrganPackUninstalledInThisSlice"])
        self.assertFalse(self.contract["weightsCommittedToGit"])
        self.assertFalse(self.contract["licenseCoreTouched"])
        self.assertEqual(self.contract["userVersion"], 9)
        self.assertTrue(self.contract["paidCloudAutoPromoteForbidden"])
        self.assertTrue(self.contract["manualEditAllowedWhenModelMissing"])
        self.assertTrue(self.contract["kokoroRuntimeOpened"])
        self.assertTrue(self.contract["plannedProbeBindingsOfficialized"])
        self.assertFalse(self.contract["v014Passed"])
        self.assertFalse(self.contract["v014RemainingAcceptanceMet"])
        self.assertFalse(self.contract["intelligibilityMedianInvented"])
        self.assertFalse(self.contract["chineseGoldInvented"])
        self.assertTrue(self.contract["i049RemainsPartial"])
        self.assertTrue(self.contract["v014RemainsPlanned"])
        self.assertEqual(self.status["fullTasksCompleted"], 0)
        self.assertEqual(self.status["counts"], {
            "complete": 0, "partial": 62, "planned": 12, "blocked": 13,
        })
        self.assertEqual(self.i049["status"], "partial")
        self.assertFalse(self.i049["fullTaskComplete"])
        self.assertEqual(self.v014["status"], "planned")
        self.assertFalse(self.v014["fullTaskComplete"])
        self.assertEqual(self.v014["remainingAcceptance"], V014_RA)
        self.assertEqual(self.i049.get("remainingAcceptance") or "", "")
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))
        self.assertFalse(self.contract["i010RemainingFieldsTouched"])
        self.assertFalse(self.contract["v009RemainingFieldsTouched"])
        self.assertFalse(self.contract["i046RemainingFieldsTouched"])
        self.assertFalse(self.contract["v010RemainingFieldsTouched"])
        self.assertFalse(self.contract["i047RemainingFieldsTouched"])
        self.assertFalse(self.contract["v013RemainingFieldsTouched"])
        self.assertFalse(self.contract["i048RemainingFieldsTouched"])
        self.assertFalse(self.contract["i050RemainingFieldsTouched"])

    def test_untouched_task_remaining_fields_keep_4_52_text(self):
        raw = subprocess.check_output(
            [
                "git",
                "-C",
                str(ROOT),
                "show",
                f"{BASE}:docs/implementation/task-status.json",
            ],
            text=True,
        )
        before = json.loads(raw)
        before_map = {item["id"]: item for item in before["tasks"]}
        for task_id, current in (
            ("I-010", self.i010),
            ("V-009", self.v009),
            ("I-046", self.i046),
            ("V-010", self.v010),
            ("I-047", self.i047),
            ("V-013", self.v013),
            ("I-048", self.i048),
            ("I-050", self.i050),
        ):
            prev = before_map[task_id]
            for field in (
                "remainingAcceptance",
                "remainingScope",
                "implementedScope",
            ):
                self.assertEqual(
                    current[field],
                    prev[field],
                    f"{task_id}.{field} was rewritten",
                )

    def test_probe_records_objective_clauses_and_does_not_invent_human_median(self):
        self.assertEqual(self.report["remainingAcceptance"], V014_RA)
        self.assertFalse(self.report["passed"])
        self.assertFalse(self.report["remainingAcceptanceMet"])
        self.assertFalse(self.report["intelligibilityMedianInvented"])
        self.assertFalse(self.report["intelligibilityMedianMeasured"])
        self.assertFalse(self.report["chineseGoldInvented"])
        self.assertFalse(self.report["chineseCerMeasured"])
        self.assertFalse(self.report["ttsClaimedAsSinging"])
        self.assertEqual(self.report["status"], "planned")
        measured = self.report["measured"]
        self.assertFalse(measured["hasNan"] if "hasNan" in measured else measured["splice"]["hasNan"])
        self.assertFalse(measured["splice"]["hasClip"])
        self.assertTrue(measured["unknownPhoneme"]["met"])
        self.assertEqual(measured["unknownPhoneme"]["code"], "PHONEME_UNSUPPORTED")
        self.assertEqual(measured["offlineNetworkRequestCount"], 0)
        self.assertTrue(measured["offlineNetworkMet"])
        self.assertFalse(measured["weightsReDownloaded"])
        self.assertFalse(measured["espeakNgDataCopiedIntoPack"])
        self.assertFalse(measured["sherpaMultiLangTarballUsed"])
        rec = measured["englishReRecognition"]
        self.assertTrue(rec["measured"])
        self.assertLessEqual(rec["cer"], rec["target"])
        self.assertTrue(rec["met"])
        self.assertIn("whisper-base@1.0.0", rec["goldPath"])
        self.assertTrue(self.report["objectiveClausesMet"])
        self.assertIn("human intelligibility median", " ".join(self.report["whyUnmet"]))
        self.assertIn(V014_RA, self.plan)
        self.assertIn(V014_RA, self.adr)
        self.assertIn("PHONEME_UNSUPPORTED", self.runner)
        self.assertIn("GPL-3", self.runner)
        self.assertIn("modelNotInstalled", self.runtime)
        self.assertIn("MODEL_ABI_UNVERIFIED", self.runtime)
        self.assertNotIn("intelligibilityMedianInvented = true", self.probe.lower())

    def test_installed_pack_and_license_core_untouched(self):
        artifact = Path(
            "/workspace/studio-model-packs/kokoro-82m@1.0.0/"
            "versions/1.0.0/kokoro-v1_0.pth"
        )
        self.assertTrue(artifact.is_file())
        self.assertEqual(artifact.stat().st_size, 327212226)
        self.assertEqual(sha256(artifact), PIN_SHA)
        for path, digest in (
            (
                Path("/workspace/studio-model-packs/whisper-base@1.0.0/versions/1.0.0/ggml-base.bin"),
                "60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe",
            ),
            (
                Path("/workspace/studio-model-packs/demucs-htdemucs@1.0.0/versions/1.0.0/955717e8-8726e21a.th"),
                "8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4",
            ),
            (
                Path("/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/versions/1.0.0/RealESRGAN_x4plus.pth"),
                "4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1",
            ),
        ):
            self.assertTrue(path.is_file())
            self.assertEqual(sha256(path), digest)
        license_core = ROOT / "packages/studio_assets/third_party/sodium_web/LICENSE.core"
        self.assertTrue(license_core.is_file())
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        voices = Path("/workspace/toolchains/kokoro-runtime/assets/voices/af_heart.pt")
        self.assertTrue(voices.is_file())
        self.assertEqual(
            sha256(voices),
            "0ab5709b8ffab19bfd849cd11d98f75b60af7733253ad0d67b12382a102cb4ff",
        )


if __name__ == "__main__":
    unittest.main()
