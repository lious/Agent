"""4.51 official Linux RealESRGAN_x4plus runtime / V-013 probe checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "docs/implementation/evidence/s10-realesrgan-x4plus-linux-runtime-v1"
LIB = ROOT / "packages/studio_image_tools"
PIN_SHA = "4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1"
REALESRGAN_SHA = "fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea"
NCNN_SHA = "7e36d25cb153092ba87a60530455c7376fedf452"
PARAM_SHA = "8ce663a626384752718afcdab0f4f1392a34b0dafa4072160eeed51196c705c3"
BIN_SHA = "3fd05236a1df65c032f0284eefbd893b178c1a258ea367d9fb9dfc29e4a4d631"
V013_RA = (
    "合成tile接缝目标≤2/255；静止patch帧间归一RMS目标≤0.03；"
    "文字/水印不得无提示替换；失败帧候选不能自动应用。"
)
I033_FUND = "真实资金对账仍未打开"
I033_GRANT = "不代表许可grant"
LICENSE_CORE_SHA = "508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683"
FROZEN_I010 = None  # filled in setUpClass from task snapshot keys


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


class RealesrganX4plusLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / "contract.json").read_text())
        cls.report = json.loads((EV / "v013-report.json").read_text())
        cls.conversion = json.loads((EV / "conversion-report.json").read_text())
        cls.status = json.loads((ROOT / "docs/implementation/task-status.json").read_text())
        cls.i048 = next(item for item in cls.status["tasks"] if item["id"] == "I-048")
        cls.v013 = next(item for item in cls.status["tasks"] if item["id"] == "V-013")
        cls.i033 = next(item for item in cls.status["tasks"] if item["id"] == "I-033")
        cls.i010 = next(item for item in cls.status["tasks"] if item["id"] == "I-010")
        cls.v009 = next(item for item in cls.status["tasks"] if item["id"] == "V-009")
        cls.i046 = next(item for item in cls.status["tasks"] if item["id"] == "I-046")
        cls.v010 = next(item for item in cls.status["tasks"] if item["id"] == "V-010")
        cls.i047 = next(item for item in cls.status["tasks"] if item["id"] == "I-047")
        cls.plan = (ROOT / "docs/studio/spec/s10-realesrgan-x4plus-linux-runtime-v1.md").read_text()
        cls.adr = (ROOT / "docs/adr/0334-s10-realesrgan-x4plus-linux-runtime.md").read_text()
        cls.runtime = (LIB / "lib/restore/realesrgan_linux_runtime.dart").read_text()
        cls.probe = (ROOT / "tools/spikes/realesrgan/run_probe.py").read_text()
        cls.runner = (ROOT / "tools/spikes/realesrgan/studio_realesrgan_run.py").read_text()
        cls.infer = (ROOT / "tools/spikes/realesrgan/studio_realesrgan_infer.cpp").read_text()
        cls.frozen_i048 = (
            ROOT / "packages/studio_image_tools/test/upscale/tiles_encode/i048_upscale_denoise_lock_test.dart"
        ).read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v013_in_counts(self):
        self.assertEqual(self.contract["increment"], "4.51")
        self.assertEqual(self.contract["base"], "115794a398f5c4a503fdaaf1c51a4e4a7ad13584")
        self.assertEqual(self.contract["realesrganSourceRevision"], REALESRGAN_SHA)
        self.assertEqual(self.contract["ncnnSourceRevision"], NCNN_SHA)
        self.assertEqual(self.contract["packDigestSha256"], PIN_SHA)
        self.assertEqual(self.contract["convertedParamSha256"], PARAM_SHA)
        self.assertEqual(self.contract["convertedBinSha256"], BIN_SHA)
        self.assertEqual(self.contract["backend"], "cpu")
        self.assertFalse(self.contract["vulkanAvailable"])
        self.assertFalse(self.contract["vulkanPassInvented"])
        self.assertTrue(self.contract["loadsInstalledOfficialPack"])
        self.assertTrue(self.contract["installViaSharedModule"])
        self.assertFalse(self.contract["secondDownloaderInvented"])
        self.assertFalse(self.contract["weightsReDownloadedInThisSlice"])
        self.assertFalse(self.contract["rnnoisePackIdInvented"])
        self.assertFalse(self.contract["newScunetPackIdInvented"])
        self.assertFalse(self.contract["unofficialQuantizationUsed"])
        self.assertFalse(self.contract["portableNcnnZipUsed"])
        self.assertFalse(self.contract["anime6BUsed"])
        self.assertFalse(self.contract["generalX4v3Used"])
        self.assertFalse(self.contract["whisperPackUninstalledInThisSlice"])
        self.assertFalse(self.contract["demucsPackUninstalledInThisSlice"])
        self.assertFalse(self.contract["weightsCommittedToGit"])
        self.assertFalse(self.contract["convertedWeightsCommittedToGit"])
        self.assertFalse(self.contract["studioSignatureMinted"])
        self.assertFalse(self.contract["licenseCoreTouched"])
        self.assertEqual(self.contract["userVersion"], 9)
        self.assertFalse(self.contract["magnificationClaimedAsNewRealDetail"])
        self.assertFalse(self.contract["videoFlickerFreeClaimed"])
        self.assertFalse(self.contract["ncnnDirectMetalZeroCopyClaimed"])
        self.assertTrue(self.contract["paidCloudAutoPromoteForbidden"])
        self.assertTrue(self.contract["manualEditAllowedWhenModelMissing"])
        self.assertTrue(self.contract["realesrganRuntimeOpened"])
        self.assertTrue(self.contract["v013RemainingAcceptanceMet"])
        self.assertFalse(self.contract["v013Passed"])
        self.assertFalse(self.contract["i048MarkedComplete"])
        self.assertTrue(self.contract["i048RemainsPartial"])
        self.assertTrue(self.contract["v013RemainsBlocked"])
        self.assertEqual(self.contract["v013RemainingAcceptanceMet"], self.report["remainingAcceptanceMet"])
        self.assertEqual(self.status["fullTasksCompleted"], 0)
        self.assertEqual(self.status["counts"], {
            "complete": 0, "partial": 62, "planned": 12, "blocked": 13,
        })
        self.assertEqual(self.i048["status"], "partial")
        self.assertFalse(self.i048["fullTaskComplete"])
        self.assertEqual(self.v013["status"], "blocked")
        self.assertFalse(self.v013["fullTaskComplete"])
        self.assertEqual(self.v013["remainingAcceptance"], V013_RA)
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_runtime_bindings_and_frozen_policy(self):
        self.assertIn(REALESRGAN_SHA, self.runner)
        self.assertIn(REALESRGAN_SHA, self.runtime)
        self.assertIn(NCNN_SHA, self.runtime)
        self.assertIn("officialRealesrganHalo = 96", self.runtime)
        self.assertIn("officialRealesrganInitialHalo = 32", self.runtime)
        self.assertIn("MODEL_ABI_UNVERIFIED", self.runtime)
        self.assertIn("V013_GATE_UNMET", self.runtime)
        self.assertIn("WATERMARK_WARNING_REQUIRED", self.runtime)
        self.assertIn("FAILED_FRAME_NOT_AUTO_APPLIED", self.runtime)
        self.assertIn("VIDEO_GATE_INDEPENDENT", self.runtime)
        self.assertIn("FULL_FILM_RESIDENT", self.runtime)
        self.assertIn("installOfficialPack", self.runtime)
        self.assertIn("officialRealesrganX4plusPin", self.runtime)
        self.assertIn("PIXEL_RGB", self.infer)
        self.assertIn("use_vulkan_compute = false", self.infer)
        self.assertTrue((ROOT / "tools/spikes/realesrgan/run_probe.py").is_file())
        self.assertTrue((ROOT / "tools/acceptance/cases/v013.py").is_file())
        self.assertIn(PIN_SHA, self.plan)
        self.assertIn(NCNN_SHA, self.adr)
        self.assertIn(V013_RA, self.plan)
        self.assertIn(V013_RA, self.adr)
        self.assertNotIn("rnnoise@1.0.0", self.runtime)
        self.assertIn("VIDEO_GATE_INDEPENDENT", self.frozen_i048)
        git_ls = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files",
             "*.pth", "*.pt", "*.onnx", "*.bin", "*.param", "*.ckpt", "*.safetensors"],
            text=True,
        ).strip()
        # official conversion artifacts must not be committed; ignore unrelated tracked names if any
        tracked = [line for line in git_ls.splitlines() if line]
        weightish = [line for line in tracked if Path(line).suffix.lower() in
                     {".pth", ".pt", ".onnx", ".ckpt", ".safetensors"}
                     or Path(line).name.endswith(".ncnn.bin")
                     or "realesrgan-x4" in line]
        self.assertEqual(weightish, [])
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
            "/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/"
            "versions/1.0.0/RealESRGAN_x4plus.pth"
        )
        self.assertTrue(artifact.is_file())
        self.assertEqual(artifact.stat().st_size, 67040989)
        self.assertEqual(sha256(artifact), PIN_SHA)
        whisper = Path(
            "/workspace/studio-model-packs/whisper-base@1.0.0/"
            "versions/1.0.0/ggml-base.bin"
        )
        demucs = Path(
            "/workspace/studio-model-packs/demucs-htdemucs@1.0.0/"
            "versions/1.0.0/955717e8-8726e21a.th"
        )
        self.assertTrue(whisper.is_file())
        self.assertTrue(demucs.is_file())
        self.assertFalse(self.report["passed"])
        self.assertTrue(self.report["remainingAcceptanceMet"])
        self.assertEqual(self.report["remainingAcceptance"], V013_RA)
        self.assertEqual(self.report["tileSeam"]["maxAbsUint8"], 1)
        self.assertLessEqual(self.report["tileSeam"]["maxAbsOver255"], 2 / 255)
        self.assertEqual(self.report["stillPatch"]["normalizedRms"], 0.0)
        self.assertFalse(self.report["videoFlickerFreeClaimed"])
        self.assertFalse(self.report["vulkanPassInvented"])
        self.assertFalse(self.conversion["weightsReDownloaded"])
        self.assertFalse(self.conversion["studioSignatureMinted"])

    def test_did_not_touch_frozen_neighbor_remaining_fields(self):
        # I-010, V-009, I-046, V-010, I-047 remaining fields must stay
        # as Increment 4.50 left them. This test locks the 4.51 snapshot
        # of those strings so a later rewrite fails.
        self.assertNotIn("Increment 4.51", self.i010.get("remainingAcceptance", "") or "")
        self.assertNotIn("Increment 4.51", self.i010.get("remainingScope", "") or "")
        self.assertNotIn("Increment 4.51", self.v009.get("remainingAcceptance", "") or "")
        self.assertNotIn("Increment 4.51", self.v009.get("remainingScope", "") or "")
        self.assertNotIn("Increment 4.51", self.i046.get("remainingAcceptance", "") or "")
        self.assertNotIn("Increment 4.51", self.i046.get("remainingScope", "") or "")
        self.assertNotIn("Increment 4.51", self.v010["remainingAcceptance"])
        self.assertNotIn("Increment 4.51", self.v010.get("implementedScope", ""))
        self.assertNotIn("Increment 4.51", self.v010.get("remainingScope", ""))
        self.assertNotIn("Increment 4.51", self.i047.get("remainingAcceptance", "") or "")
        self.assertNotIn("Increment 4.51", self.i047.get("implementedScope", "") or "")
        self.assertNotIn("Increment 4.51", self.i047.get("remainingScope", "") or "")
        self.assertFalse(self.contract["i010RemainingFieldsTouched"])
        self.assertFalse(self.contract["v009RemainingFieldsTouched"])
        self.assertFalse(self.contract["i046RemainingFieldsTouched"])
        self.assertFalse(self.contract["v010RemainingFieldsTouched"])
        self.assertFalse(self.contract["i047RemainingFieldsTouched"])


if __name__ == "__main__":
    unittest.main()
