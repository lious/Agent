"""4.94 prefab library shell wiring checks ONLY."""
import hashlib
import json
import re
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EV = ROOT / "docs/implementation/evidence/s10-prefab-library-shell-wiring-v1"
LICENSE_CORE_SHA = (
    "508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683"
)
BASE = "0dc7b7501089f0e069c8d3ce09ddc71976909cba"
IO_IMPORT = re.compile(r"""import\s+['"]dart:io['"]""")
NEW_LIBS = (
    "packages/studio_editor_ui/lib/prefab_shell_wiring.dart",
    "packages/studio_editor_ui/lib/creation_hub.dart",
    "packages/studio_editor_ui/lib/creation_drafts.dart",
    "packages/studio_editor_ui/lib/workbench_session.dart",
    "packages/studio_editor_ui/lib/desktop_workbench_shell.dart",
    "packages/studio_editor_ui/lib/studio_desktop_shell_app.dart",
    "packages/studio_prefab_assets/lib/prefab_preview.dart",
)


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def task(status, task_id):
    return next(item for item in status["tasks"] if item["id"] == task_id)


class PrefabLibraryShellWiringGuardrailTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = json.loads((EV / "contract.json").read_text())
        cls.status = json.loads(
            (ROOT / "docs/implementation/task-status.json").read_text()
        )
        cls.xd = json.loads(
            (ROOT / "docs/implementation/multidevice-status.json").read_text()
        )
        cls.plan = (
            ROOT / "docs/studio/spec/s10-prefab-library-shell-wiring-v1.md"
        ).read_text()
        cls.adr = (ROOT / "docs/adr/0377-prefab-library-shell-wiring.md").read_text()
        cls.reviews = (EV / "reviews.md").read_text()
        cls.hub = (ROOT / "packages/studio_editor_ui/lib/creation_hub.dart").read_text()
        cls.shell = (
            ROOT / "packages/studio_editor_ui/lib/desktop_workbench_shell.dart"
        ).read_text()
        cls.session = (
            ROOT / "packages/studio_editor_ui/lib/workbench_session.dart"
        ).read_text()
        cls.app = (
            ROOT / "packages/studio_editor_ui/lib/studio_desktop_shell_app.dart"
        ).read_text()
        cls.wiring = (
            ROOT / "packages/studio_editor_ui/lib/prefab_shell_wiring.dart"
        ).read_text()
        cls.editor_pubspec = json.loads(
            (ROOT / "packages/studio_editor_ui/pubspec.yaml").read_text()
        )
        cls.prefab_pubspec = json.loads(
            (ROOT / "packages/studio_prefab_assets/pubspec.yaml").read_text()
        )

    def test_contract_counts_and_unclaimed_gates(self):
        self.assertEqual(self.contract["increment"], "4.94")
        self.assertEqual(self.contract["base"], BASE)
        self.assertEqual(self.contract["adr"], "0377")
        self.assertFalse(self.contract["dartIoImportedByNewLibraries"])
        self.assertFalse(self.contract["i055Claimed"])
        self.assertFalse(self.contract["i061Claimed"])
        self.assertFalse(self.contract["i035Claimed"])
        self.assertTrue(self.contract["prefabAssetsWiredIntoHubAndWorkbench"])
        self.assertEqual(
            self.status["counts"],
            {"complete": 0, "partial": 62, "planned": 12, "blocked": 13},
        )
        self.assertEqual(
            self.xd["counts"],
            {"complete": 0, "partial": 8, "planned": 1, "blocked": 1},
        )
        self.assertEqual(task(self.status, "I-035")["status"], "planned")
        self.assertEqual(task(self.status, "I-055")["status"], "planned")
        self.assertEqual(task(self.status, "I-061")["status"], "planned")
        self.assertEqual(
            task(self.status, "I-025")["remainingAcceptance"],
            "恢复最后durable编辑；导出通过I-024。",
        )
        base_status = json.loads(
            subprocess.check_output(
                ["git", "show", f"{BASE}:docs/implementation/task-status.json"],
                cwd=ROOT,
            )
        )
        for tid in ("I-025", "I-008", "I-055", "I-061", "I-035", "I-045"):
            self.assertEqual(
                task(self.status, tid)["remainingAcceptance"],
                task(base_status, tid)["remainingAcceptance"],
                tid,
            )
        self.assertIn("使用模板创作", self.plan)
        self.assertIn("应用到工程", self.plan)
        self.assertIn("CreationHubTemplateGallery", self.adr)
        self.assertNotIn("dart:io", self.reviews)

    def test_wiring_has_hub_gallery_workbench_drawer_and_undo(self):
        self.assertIn("CreationHubTemplateGallery", self.hub)
        self.assertIn("creation-hub-templates-gallery", self.wiring)
        self.assertIn("WorkbenchPrefabMediaPane", self.shell)
        self.assertIn("workbench-prefab-media-pane", self.wiring)
        self.assertIn("applyPrefab", self.session)
        self.assertIn("removePrefab", self.session)
        self.assertIn("appliedPrefabs", self.session)
        self.assertIn("useTemplate", self.app)
        self.assertIn("bindDraft", self.app)
        self.assertIn("studio_prefab_assets", self.editor_pubspec["dependencies"])
        assets = self.prefab_pubspec["flutter"]["assets"]
        self.assertTrue(any("assets/prefab" in item for item in assets))
        self.assertIn("滤镜", self.wiring)
        self.assertIn("使用模板创作", self.wiring)
        for brand in ("CapCut", "Jianying", "剪映", "capcut"):
            self.assertNotIn(brand, self.wiring)
            self.assertNotIn(brand, self.hub)

    def test_new_libraries_are_web_safe_and_license_core_untouched(self):
        for relative in NEW_LIBS:
            text = (ROOT / relative).read_text()
            self.assertIsNone(IO_IMPORT.search(text), relative)
        self.assertEqual(
            sha256(ROOT / "packages/studio_assets/third_party/sodium_web/LICENSE.core"),
            LICENSE_CORE_SHA,
        )
        names = subprocess.check_output(
            ["git", "diff", "--name-only", f"{BASE}"],
            cwd=ROOT,
            text=True,
        )
        for forbidden in (
            "LICENSE.core",
            "multidevice-status.json",
            "packages/studio_store/",
        ):
            self.assertNotIn(forbidden, names)

    def test_foundation_and_web_constructors_stay_byte_identical(self):
        def slice_for(path, start, end):
            current = (ROOT / path).read_text()
            base = subprocess.check_output(
                ["git", "show", f"{BASE}:{path}"], cwd=ROOT, text=True
            )
            def extract(source):
                a = source.index(start)
                b = source.index(end, a)
                return source[a:b]
            return extract(current), extract(base)

        cur, base = slice_for(
            "packages/studio_editor_ui/lib/studio_editor_ui.dart",
            "class FoundationApp",
            "class _FoundationAppState",
        )
        self.assertEqual(cur, base)
        cur, base = slice_for(
            "apps/studio_web/lib/main.dart",
            "class WebStudioApp",
            "class _WebStudioState",
        )
        self.assertEqual(cur, base)
