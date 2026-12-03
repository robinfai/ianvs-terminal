"""Catch action-manifest contexts that workflow-step actionlint wrappers permit."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[2]


class CompositeContextTests(unittest.TestCase):
    def test_action_manifests_do_not_reference_workflow_only_contexts(self):
        for action in (ROOT / '.github/actions').glob('*/action.yml'):
            with self.subTest(action=action.parent.name):
                text = action.read_text()
                self.assertNotRegex(text, r'\b(?:matrix|strategy|needs|vars|secrets)\.')
                name = text.splitlines()[0]
                self.assertNotIn('${{', name)

    def test_cache_override_is_explicitly_forwarded_by_each_pilot_caller(self):
        for name in ('verify.yml', 'nightly-verify.yml', 'native-cache-acceptance.yml'):
            text = (ROOT / '.github/workflows' / name).read_text()
            self.assertIn('IANVS_NATIVE_HOOK_CACHE: ${{ vars.IANVS_NATIVE_HOOK_CACHE }}', text)


if __name__ == '__main__':
    unittest.main()
