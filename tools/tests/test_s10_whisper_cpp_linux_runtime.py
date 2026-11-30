"""4.46 official Linux whisper.cpp runtime / V-009 probe checks ONLY."""
import hashlib
import json
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "docs/implementation/evidence/s10-whisper-cpp-linux-runtime-v1"
LIB = ROOT / "packages/studio_audio_tools"
PIN_SHA = "60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe"
WHISPER_SHA = "96ec4d9823e9d0211944172da35f9f29134af990"
REMAINING = (
    "净音CER/WER目标≤20%；已对齐词时码中位误差≤200ms；"
    "静音/音乐20段无直接自动接受的幻觉；噪声分组单列。"
)
SCOPE = "含base多语/VAD/手改保护负载；不含说话人身份识别。"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


class WhisperCppLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / "contract.json").read_text())
        cls.report = json.loads((EV / "v009-report.json").read_text())
        cls.status = json.loads((ROOT / "docs/implementation/task-status.json").read_text())
        cls.i046 = next(item for item in cls.status["tasks"] if item["id"] == "I-046")
        cls.v009 = next(item for item in cls.status["tasks"] if item["id"] == "V-009")
        cls.plan = (ROOT / "docs/studio/spec/s10-whisper-cpp-linux-runtime-v1.md").read_text()
        cls.adr = (ROOT / "docs/adr/0329-s10-whisper-cpp-linux-runtime.md").read_text()
        cls.runtime = (LIB / "lib/asr/whisper_cpp_runtime.dart").read_text()
        cls.probe = (ROOT / "tools/spikes/asr/run_probe.py").read_text()
        cls.cpp = (ROOT / "tools/spikes/asr/whisper_run.cpp").read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v009(self):
        self.assertEqual(self.contract["increment"], "4.46")
        self.assertEqual(self.contract["base"], "7cfc422856d80c26a6056cd05cf05b96dbbb9c5f")
        self.assertEqual(self.contract["whisperCppVersion"], "1.9.6")
        self.assertEqual(self.contract["whisperCppSourceRevision"], WHISPER_SHA)
        self.assertEqual(self.contract["packDigestSha256"], PIN_SHA)
        self.assertTrue(self.contract["loadsInstalledOfficialPack"])
        self.assertTrue(self.contract["installViaSharedModule"])
        self.assertFalse(self.contract["secondDownloaderInvented"])
        self.assertFalse(self.contract["rnnoisePackIdInvented"])
        self.assertFalse(self.contract["demucsOrOtherPackStarted"])
        self.assertFalse(self.contract["weightsCommittedToGit"])
        self.assertFalse(self.contract["licenseCoreTouched"])
        self.assertEqual(self.contract["userVersion"], 9)
        self.assertFalse(self.contract["requestCloudAsrOpened"])
        self.assertFalse(self.contract["diarizationEnabled"])
        self.assertFalse(self.contract["humanListeningScoresInvented"])
        self.assertTrue(self.contract["whisperCppRuntimeOpened"])
        self.assertEqual(self.contract["v009Passed"], self.contract["v009RemainingAcceptanceMet"])
        self.assertEqual(self.contract["v009RemainingAcceptanceMet"], self.report["remainingAcceptanceMet"])
        self.assertFalse(self.contract["i046MarkedComplete"])
        self.assertTrue(self.contract["i046RemainsPartial"])
        # This increment does not invent Chinese gold or human MOS; V-009 stays blocked.
        self.assertFalse(self.contract["v009RemainingAcceptanceMet"])
        self.assertTrue(self.contract["v009RemainsBlocked"])
        self.assertEqual(self.status["fullTasksCompleted"], 0)
        self.assertEqual(self.status["counts"], {
            "complete": 0, "partial": 62, "planned": 12, "blocked": 13,
        })
        self.assertEqual(self.i046["status"], "partial")
        self.assertFalse(self.i046["fullTaskComplete"])
        self.assertEqual(self.v009["status"], "blocked")
        self.assertFalse(self.v009["fullTaskComplete"])
        self.assertEqual(self.v009["remainingAcceptance"], REMAINING)
        self.assertTrue(self.v009["remainingScope"].startswith(SCOPE))

    def test_runtime_bindings_and_frozen_policy(self):
        self.assertIn(WHISPER_SHA, self.cpp)
        self.assertIn(WHISPER_SHA, self.runtime)
        self.assertIn("no_speech", self.cpp)
        self.assertIn("30 * kSampleRate", self.cpp)
        self.assertIn("29 * kSampleRate", self.cpp)
        self.assertIn("kSampleRate = 16000", self.cpp)
        self.assertIn("tdrz_enable = false", self.cpp)
        self.assertIn("cloudAsrStarted", self.cpp)
        self.assertIn("false", self.cpp)
        self.assertIn("MODEL_ABI_UNVERIFIED", self.runtime)
        self.assertIn("TOOL_NOT_ALLOWED", self.runtime)
        self.assertIn("installOfficialPack", self.runtime)
        self.assertIn("officialWhisperBasePin", self.runtime)
        self.assertTrue((ROOT / "tools/spikes/asr/run_probe.py").is_file())
        self.assertTrue((ROOT / "tools/acceptance/cases/v009.py").is_file())
        self.assertTrue((ROOT / "tests/audio/asr_gold/manifest.json").is_file())
        self.assertIn(PIN_SHA, self.plan)
        self.assertIn(WHISPER_SHA, self.adr)
        self.assertNotIn("rnnoise@1.0.0", self.runtime)
        self.assertIn("officialChineseCleanSpeechGoldAvailable", self.probe)
        self.assertIn("humanListeningScoresInvented", self.probe)
        git_ls = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.bin", "ggml-*.bin", "*.ggml"],
            text=True,
        ).strip()
        self.assertEqual(git_ls, "")
        license_core = ROOT / "packages/studio_assets/third_party/sodium_web/LICENSE.core"
        self.assertTrue(license_core.is_file())
        status = subprocess.check_output(
            ["git", "-C", str(ROOT), "status", "--porcelain", "--",
             "LICENSE.core", "packages/studio_assets/third_party/sodium_web/LICENSE.core"],
            text=True,
        ).strip()
        self.assertEqual(status, "")
        store = (ROOT / "packages/studio_store/lib/studio_store.dart").read_text()
        self.assertIn("_db.userVersion = 9", store)
        self.assertNotIn("_db.userVersion = 10", store)


if __name__ == "__main__":
    unittest.main()
