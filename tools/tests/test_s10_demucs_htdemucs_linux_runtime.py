"""4.49 official Linux htdemucs runtime / V-010 probe checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "docs/implementation/evidence/s10-demucs-htdemucs-linux-runtime-v1"
LIB = ROOT / "packages/studio_audio_tools"
PIN_SHA = "8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4"
DEMUCS_SHA = "ef66d254cd6d558e207eeff2c4b8d053db2e77dd"
V010_RA = (
    "已知混音SI-SDR改善目标≥3dB；输出无NaN/clip；"
    "含residual重建相对RMS误差≤1e-5；10段语音主观中位≥3.5/5。"
)
I033_FUND = "真实资金对账仍未打开"
I033_GRANT = "不代表许可grant"
LICENSE_CORE_SHA = "508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


class DemucsHtdemucsLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / "contract.json").read_text())
        cls.report = json.loads((EV / "v010-report.json").read_text())
        cls.status = json.loads((ROOT / "docs/implementation/task-status.json").read_text())
        cls.i047 = next(item for item in cls.status["tasks"] if item["id"] == "I-047")
        cls.v010 = next(item for item in cls.status["tasks"] if item["id"] == "V-010")
        cls.i033 = next(item for item in cls.status["tasks"] if item["id"] == "I-033")
        cls.i010 = next(item for item in cls.status["tasks"] if item["id"] == "I-010")
        cls.v009 = next(item for item in cls.status["tasks"] if item["id"] == "V-009")
        cls.i046 = next(item for item in cls.status["tasks"] if item["id"] == "I-046")
        cls.plan = (ROOT / "docs/studio/spec/s10-demucs-htdemucs-linux-runtime-v1.md").read_text()
        cls.adr = (ROOT / "docs/adr/0332-s10-demucs-htdemucs-linux-runtime.md").read_text()
        cls.runtime = (LIB / "lib/restore/htdemucs_linux_runtime.dart").read_text()
        cls.probe = (ROOT / "tools/spikes/demucs/run_probe.py").read_text()
        cls.runner = (ROOT / "tools/spikes/demucs/studio_demucs_run.py").read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v010(self):
        self.assertEqual(self.contract["increment"], "4.49")
        self.assertEqual(self.contract["base"], "a3eac54acb6ad353a9b868575eb8271b66ce1dac")
        self.assertEqual(self.contract["demucsVersion"], "4.0.1")
        self.assertEqual(self.contract["demucsSourceRevision"], DEMUCS_SHA)
        self.assertEqual(self.contract["packDigestSha256"], PIN_SHA)
        self.assertTrue(self.contract["loadsInstalledOfficialPack"])
        self.assertTrue(self.contract["installViaSharedModule"])
        self.assertFalse(self.contract["secondDownloaderInvented"])
        self.assertFalse(self.contract["rnnoisePackIdInvented"])
        self.assertFalse(self.contract["htdemucsFtBagUsed"])
        self.assertFalse(self.contract["unofficialQuantizationUsed"])
        self.assertFalse(self.contract["whisperPackUninstalledInThisSlice"])
        self.assertFalse(self.contract["weightsCommittedToGit"])
        self.assertFalse(self.contract["licenseCoreTouched"])
        self.assertEqual(self.contract["userVersion"], 9)
        self.assertFalse(self.contract["crossBackendBitExactClaimed"])
        self.assertTrue(self.contract["paidCloudAutoPromoteForbidden"])
        self.assertTrue(self.contract["manualEditAllowedWhenModelMissing"])
        self.assertTrue(self.contract["htdemucsRuntimeOpened"])
        self.assertFalse(self.contract["subjectiveMedianInvented"])
        self.assertFalse(self.contract["v010Passed"])
        self.assertFalse(self.contract["v010RemainingAcceptanceMet"])
        self.assertEqual(self.contract["v010RemainingAcceptanceMet"], self.report["remainingAcceptanceMet"])
        self.assertFalse(self.contract["i047MarkedComplete"])
        self.assertTrue(self.contract["i047RemainsPartial"])
        self.assertTrue(self.contract["v010RemainsBlocked"])
        self.assertEqual(self.status["fullTasksCompleted"], 0)
        self.assertEqual(self.status["counts"], {
            "complete": 0, "partial": 62, "planned": 12, "blocked": 13,
        })
        self.assertEqual(self.i047["status"], "partial")
        self.assertFalse(self.i047["fullTaskComplete"])
        self.assertEqual(self.v010["status"], "blocked")
        self.assertFalse(self.v010["fullTaskComplete"])
        self.assertEqual(self.v010["remainingAcceptance"], V010_RA)
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_runtime_bindings_and_frozen_policy(self):
        self.assertIn(DEMUCS_SHA, self.runner)
        self.assertIn(DEMUCS_SHA, self.runtime)
        self.assertIn("shifts=0", self.runner)
        self.assertIn("OFFICIAL_SEGMENT_CAP_S = 7.8", self.runner)
        self.assertIn("PRODUCT_SEGMENT_S = 6.0", self.runner)
        self.assertIn("PRODUCT_OVERLAP = 0.25", self.runner)
        self.assertIn("ffmpeg", self.runner)
        self.assertIn("apply_model", self.runner)
        self.assertIn("original-minus-vocals", self.runner)
        self.assertIn("OLA_NAN_OUTPUT", self.runner)
        self.assertIn("OLA_CLIP", self.runner)
        self.assertIn("CROSSFADE_SHORTENS", self.runner)
        self.assertIn("DOUBLE_LATENCY_COMPENSATION", self.runner)
        self.assertIn("OLA_ZERO_BOUNDARY_WEIGHT", self.runner)
        self.assertIn("MODEL_ABI_UNVERIFIED", self.runtime)
        self.assertIn("V010_GATE_UNMET", self.runtime)
        self.assertIn("installOfficialPack", self.runtime)
        self.assertIn("officialDemucsHtdemucsPin", self.runtime)
        self.assertTrue((ROOT / "tools/spikes/demucs/run_probe.py").is_file())
        self.assertTrue((ROOT / "tools/acceptance/cases/v010.py").is_file())
        self.assertIn(PIN_SHA, self.plan)
        self.assertIn(DEMUCS_SHA, self.adr)
        self.assertIn(V010_RA, self.plan)
        self.assertIn(V010_RA, self.adr)
        self.assertNotIn("rnnoise@1.0.0", self.runtime)
        self.assertIn("subjectiveMedianInvented", self.probe)
        git_ls = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.th", "*.pt", "*.ckpt", "*.safetensors"],
            text=True,
        ).strip()
        self.assertEqual(git_ls, "")
        license_core = ROOT / "packages/studio_assets/third_party/sodium_web/LICENSE.core"
        self.assertTrue(license_core.is_file())
        self.assertEqual(sha256(license_core), LICENSE_CORE_SHA)
        status = subprocess.check_output(
            ["git", "-C", str(ROOT), "status", "--porcelain", "--",
             "LICENSE.core", "packages/studio_assets/third_party/sodium_web/LICENSE.core"],
            text=True,
        ).strip()
        self.assertEqual(status, "")
        store = (ROOT / "packages/studio_store/lib/studio_store.dart").read_text()
        self.assertIn("_db.userVersion = 9", store)
        self.assertNotIn("_db.userVersion = 10", store)
        artifact = Path(
            "/workspace/studio-model-packs/demucs-htdemucs@1.0.0/"
            "versions/1.0.0/955717e8-8726e21a.th"
        )
        self.assertTrue(artifact.is_file())
        self.assertEqual(artifact.stat().st_size, 84141911)
        self.assertEqual(sha256(artifact), PIN_SHA)
        whisper = Path(
            "/workspace/studio-model-packs/whisper-base@1.0.0/"
            "versions/1.0.0/ggml-base.bin"
        )
        self.assertTrue(whisper.is_file())
        self.assertFalse(self.report["subjectiveMedianInvented"])
        self.assertFalse(self.report["passed"])
        self.assertFalse(self.report["remainingAcceptanceMet"])
        self.assertEqual(self.report["remainingAcceptance"], V010_RA)


if __name__ == "__main__":
    unittest.main()
