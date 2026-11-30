"""4.55 official Linux CosyVoice2-0.5B runtime / V-015 probe checks ONLY."""
import hashlib
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "docs/implementation/evidence/s10-cosyvoice2-0.5b-linux-runtime-v1"
LIB = ROOT / "packages/studio_voice"
CATALOG = "d82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5"
COSYVOICE_SHA = "074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc"
MATCHA_SHA = "dd9105b34bf2be2230f4aa1e4769fb586a3c824e"
WETEXT_SHA = "887eec2274a4502b9252185d0e6ee4614687c475"
YAML_SHA = "0af2c0d010c477187c39f3e8fd5f1ae2e4e6f90ad03ba37c10ed6c6a87b05959"
V015_RA = (
    "可懂度/主观相似度中位目标≥3.5/5；未授权/已撤销输入执行=0；"
    "撤销后新生成与缓存命中=0；不得日志泄embedding。"
)
I033_FUND = "真实资金对账仍未打开"
I033_GRANT = "不代表许可grant"
LICENSE_CORE_SHA = "508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683"
BASE = "0c565bdd6e05ce0dc7e3580ad666f8d17ddc90ef"
UNTOUCHED = (
    "I-010", "V-009", "I-046", "V-010", "I-047", "V-013", "I-048",
    "I-049", "V-014", "I-033", "I-005", "I-012", "I-001", "I-003",
    "I-025", "I-037",
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


class CosyVoice20p5bLinuxRuntimeTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / "contract.json").read_text())
        cls.report = json.loads((EV / "v015-report.json").read_text())
        cls.status = json.loads(
            (ROOT / "docs/implementation/task-status.json").read_text()
        )
        cls.i050 = next(item for item in cls.status["tasks"] if item["id"] == "I-050")
        cls.v015 = next(item for item in cls.status["tasks"] if item["id"] == "V-015")
        cls.i033 = next(item for item in cls.status["tasks"] if item["id"] == "I-033")
        cls.plan = (
            ROOT / "docs/studio/spec/s10-cosyvoice2-0.5b-linux-runtime-v1.md"
        ).read_text()
        cls.adr = (
            ROOT / "docs/adr/0338-s10-cosyvoice2-0.5b-linux-runtime.md"
        ).read_text()
        cls.runtime = (LIB / "lib/cosyvoice_linux_runtime.dart").read_text()
        cls.probe = (ROOT / "tools/spikes/cosyvoice/run_probe.py").read_text()
        cls.runner = (ROOT / "tools/spikes/cosyvoice/studio_cosyvoice_run.py").read_text()

    def test_contract_pins_runtime_and_does_not_falsely_pass_v015(self):
        self.assertEqual(self.contract["increment"], "4.55")
        self.assertEqual(self.contract["base"], BASE)
        self.assertEqual(self.contract["cosyvoiceSourceRevision"], COSYVOICE_SHA)
        self.assertEqual(self.contract["matchaSourceRevision"], MATCHA_SHA)
        self.assertEqual(self.contract["wetextSourceRevision"], WETEXT_SHA)
        self.assertEqual(self.contract["packDigestSha256"], CATALOG)
        self.assertEqual(self.contract["yamlSha256"], YAML_SHA)
        self.assertEqual(self.contract["sampleRate"], 24000)
        self.assertEqual(self.contract["backend"], "cpu")
        self.assertTrue(self.contract["weightsOnly"])
        self.assertTrue(self.contract["loadsInstalledOfficialPack"])
        self.assertTrue(self.contract["installViaSharedModule"])
        self.assertFalse(self.contract["secondDownloaderInvented"])
        self.assertFalse(self.contract["weightsReDownloadedInThisSlice"])
        self.assertFalse(self.contract["yamlEvaluated"])
        self.assertFalse(self.contract["hyperpyyamlUsed"])
        self.assertFalse(self.contract["ttsfrdIncluded"])
        self.assertFalse(self.contract["cudaClaimed"])
        self.assertFalse(self.contract["rnnoisePackIdInvented"])
        self.assertFalse(self.contract["newScunetPackIdInvented"])
        self.assertFalse(self.contract["newCosyvoice3OrOpenvoicePackIdInvented"])
        self.assertFalse(self.contract["unofficialQuantizationUsed"])
        self.assertFalse(self.contract["fakeCloneEngineInvented"])
        self.assertFalse(self.contract["ttsClaimedAsSinging"])
        self.assertFalse(self.contract["lipSyncClaimed"])
        self.assertFalse(self.contract["mobileZeroShotReady"])
        self.assertFalse(self.contract["weightsCommittedToGit"])
        self.assertFalse(self.contract["licenseCoreTouched"])
        self.assertEqual(self.contract["userVersion"], 9)
        self.assertTrue(self.contract["paidCloudAutoPromoteForbidden"])
        self.assertTrue(self.contract["manualEditAllowedWhenModelMissing"])
        self.assertTrue(self.contract["cosyvoiceRuntimeOpened"])
        self.assertFalse(self.contract["v015Passed"])
        self.assertFalse(self.contract["v015RemainingAcceptanceMet"])
        self.assertFalse(self.contract["intelligibilityMedianInvented"])
        self.assertFalse(self.contract["similarityMedianInvented"])
        self.assertFalse(self.contract["chineseGoldInvented"])
        self.assertTrue(self.contract["i050RemainsPartial"])
        self.assertTrue(self.contract["v015RemainsBlocked"])
        self.assertEqual(self.status["fullTasksCompleted"], 0)
        self.assertEqual(self.status["counts"], {
            "complete": 0, "partial": 62, "planned": 12, "blocked": 13,
        })
        self.assertEqual(self.i050["status"], "partial")
        self.assertFalse(self.i050["fullTaskComplete"])
        self.assertEqual(self.i050.get("remainingAcceptance") or "", "")
        self.assertEqual(self.v015["status"], "blocked")
        self.assertFalse(self.v015["fullTaskComplete"])
        self.assertEqual(self.v015["remainingAcceptance"], V015_RA)
        self.assertIn(I033_FUND, json.dumps(self.i033, ensure_ascii=False))
        self.assertIn(I033_GRANT, json.dumps(self.i033, ensure_ascii=False))

    def test_untouched_task_remaining_fields_keep_4_54_text(self):
        import subprocess
        before = json.loads(
            subprocess.check_output(
                ["git", "show", f"{BASE}:docs/implementation/task-status.json"],
                cwd=ROOT,
                text=True,
            )
        )
        before_by = {item["id"]: item for item in before["tasks"]}
        after_by = {item["id"]: item for item in self.status["tasks"]}
        fields = (
            "remainingAcceptance",
            "remainingScope",
            "implementedScope",
            "status",
            "evidence",
            "blockers",
        )
        for task_id in UNTOUCHED:
            for field in fields:
                self.assertEqual(
                    after_by[task_id].get(field),
                    before_by[task_id].get(field),
                    f"{task_id}.{field} changed",
                )

    def test_probe_writes_only_the_report_path(self):
        self.assertIn("--report", self.probe)
        self.assertIn("Does not also write in-tree evidence", self.probe)
        self.assertNotIn(
            'ROOT / "docs/implementation/evidence/s10-cosyvoice2-0.5b-linux-runtime-v1',
            self.probe,
        )
        self.assertNotIn("evidence.write_text", self.probe)

    def test_report_records_objective_clauses_and_does_not_invent_medians(self):
        self.assertEqual(self.report["runnerCode"], "OK")
        self.assertFalse(self.report["hasNan"])
        self.assertFalse(self.report["hasClip"])
        self.assertTrue(self.report["nanClipMet"])
        self.assertEqual(self.report["offlineNetworkRequestCount"], 0)
        self.assertTrue(self.report["offlineNetworkMet"])
        self.assertEqual(self.report["embeddingKeysInRunnerJson"], [])
        self.assertTrue(self.report["embeddingLogMet"])
        self.assertEqual(self.report["unauthorizedExecute"], 0)
        self.assertEqual(self.report["revokedExecute"], 0)
        self.assertEqual(self.report["postRevokeCacheHit"], 0)
        self.assertFalse(self.report["v015RemainingAcceptanceMet"])
        self.assertFalse(self.report["humanMedianInvented"])
        self.assertFalse(self.report["similarityMedianInvented"])
        self.assertFalse(self.report["officialChineseGoldInvented"])
        self.assertEqual(self.report["packCatalogSha256"], CATALOG)
        self.assertEqual(self.report["sourceRevision"], COSYVOICE_SHA)
        self.assertEqual(self.report["textFrontend"], "wetext")
        self.assertEqual(self.report["sampleRate"], 24000)
        self.assertGreater(self.report["sampleCount"], 0)

    def test_runner_binds_fixed_schema_and_official_cpu_flags(self):
        self.assertIn("weights_only=True", self.runner)
        self.assertIn("install_local_wetext", self.runner)
        self.assertIn("bind_official_cosyvoice2", self.runner)
        self.assertIn(COSYVOICE_SHA, self.runtime)
        self.assertIn("MODEL_ABI_UNVERIFIED", self.runtime)
        self.assertIn("MODEL_NOT_INSTALLED", self.plan)
        self.assertIn("ttsfrd", self.adr.lower())
        self.assertIn(YAML_SHA, self.adr)
        self.assertIn("LICENSE.core", self.plan)

    def test_license_core_and_gitignore_and_previous_packs_remain(self):
        self.assertEqual(
            sha256(ROOT / "packages/studio_assets/third_party/sodium_web/LICENSE.core"),
            LICENSE_CORE_SHA,
        )
        ignore = (ROOT / ".gitignore").read_text()
        for pattern in ("*.onnx", "*.pt", "*.pth", "*.safetensors"):
            self.assertIn(pattern, ignore)
        packs = Path("/workspace/studio-model-packs")
        for name in (
            "whisper-base@1.0.0",
            "demucs-htdemucs@1.0.0",
            "realesrgan-x4plus@1.0.0",
            "kokoro-82m@1.0.0",
            "cosyvoice2-0.5b@1.0.0",
        ):
            self.assertTrue((packs / name / "current").is_file(), name)

    def test_pack_catalog_still_matches(self):
        model = Path(
            "/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0"
        )
        self.assertEqual(sha256(model / "cosyvoice2.yaml"), YAML_SHA)
        self.assertEqual(
            json.loads((model / "manifest.json").read_text())["digestSha256"],
            CATALOG,
        )


if __name__ == "__main__":
    unittest.main()
