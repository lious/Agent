"""Increment 4.99 / ADR 0382 static safety checks, not runtime acceptance."""
import hashlib
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]

class LivePreviewProTimelineGuard(unittest.TestCase):
    def test_new_runtime_libraries_are_web_safe(self):
        for name in ('pro_timeline_editor.dart', 'default_workbench_live_preview.dart'):
            text = (ROOT / 'packages/studio_editor_ui/lib' / name).read_text()
            self.assertNotIn('dart:io', text)
            self.assertNotIn('Timer.periodic', text)

    def test_default_shell_hosts_components(self):
        text = (ROOT / 'packages/studio_editor_ui/lib/desktop_workbench_shell.dart').read_text()
        for name in ('DefaultWorkbenchLivePreview', 'ProTimelineEditor', 'audioPeaks'):
            self.assertIn(name, text)

    def test_reference_media_labels_are_honest(self):
        text = (ROOT / 'packages/studio_editor_ui/lib/pro_timeline_editor.dart').read_text()
        self.assertIn('非解码帧', text)
        self.assertIn('未生成 PCM 波形', text)
        self.assertIn('fromPcm', text)

    def test_license_is_frozen(self):
        path = ROOT / 'packages/studio_assets/third_party/sodium_web/LICENSE.core'
        self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),
                         '508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683')

    def test_documents_and_focus_tests_exist(self):
        for path in ('docs/adr/0382-live-preview-and-pro-timeline.md',
                     'docs/studio/spec/s1-live-preview-and-pro-timeline-v1.md',
                     'packages/studio_editor_ui/test/workbench/pro_timeline/pro_timeline_test.dart'):
            self.assertTrue((ROOT / path).is_file())

if __name__ == '__main__':
    unittest.main()
