"""Exercise the release eligibility decision without any publishing operations."""
from pathlib import Path
import sys
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/release'))
import verify_candidate as candidate


class ReleaseCandidateTests(unittest.TestCase):
    def setUp(self):
        self.expected = dict(repo='owner/terminal', sha='a' * 40, ref='main', event='workflow_dispatch')
        repository = {'full_name': self.expected['repo']}
        self.run_data = dict(path=candidate.WORKFLOW, head_sha=self.expected['sha'], head_branch='main',
                             event='workflow_dispatch', status='completed', conclusion='success',
                             repository=repository, head_repository=repository)
        self.jobs = {
            name: dict(name=name, status='completed', conclusion='success',
                       steps=[dict(name=candidate.REQUIRED_STEPS.get(name, 'Verify'), conclusion='success')])
            for name in candidate.REQUIRED
        }

    def verify(self):
        candidate.verify(self.run_data, self.jobs.values(), **self.expected)

    def test_green_candidate(self):
        self.verify()

    def test_wrong_sha(self):
        self.run_data['head_sha'] = 'b' * 40
        with self.assertRaisesRegex(ValueError, 'head_sha'):
            self.verify()

    def test_visual_failure_despite_green_job_and_workflow(self):
        self.jobs[candidate.DESIGN_JOB]['steps'][0]['conclusion'] = 'failure'
        with self.assertRaisesRegex(ValueError, candidate.DESIGN_STEP):
            self.verify()

    def test_example_failure_despite_green_workflow(self):
        for name in [*candidate.EXAMPLE_LINUX, candidate.EXAMPLE_NATIVE]:
            with self.subTest(name=name):
                step = self.jobs[name]['steps'][0]
                step['conclusion'] = 'failure'
                with self.assertRaisesRegex(ValueError, 'verify-example'):
                    self.verify()
                step['conclusion'] = 'success'

    def test_missing_cancelled_and_skipped_matrix_members(self):
        job = self.jobs.pop('ZMODEM OpenSSH round trip (arm64)')
        with self.assertRaisesRegex(ValueError, 'missing job'):
            self.verify()
        self.jobs[job['name']] = job
        for result in ('cancelled', 'skipped'):
            job['conclusion'] = result
            with self.assertRaisesRegex(ValueError, result):
                self.verify()

    def test_tag_requires_successful_metadata_preflight(self):
        self.expected.update(ref='v1.1.100', event='push')
        self.run_data.update(head_branch='v1.1.100', event='push')
        with self.assertRaisesRegex(ValueError, 'Release preflight'):
            self.verify()
        self.jobs['Release preflight'] = dict(name='Release preflight', status='completed',
                                              conclusion='success', steps=[])
        self.verify()

    def test_only_nightly_from_expected_repository_ref_and_event(self):
        for key, value in [('path', '.github/workflows/verify.yml'), ('head_branch', 'topic'),
                           ('event', 'schedule'), ('status', 'queued'),
                           ('head_repository', {'full_name': 'fork/terminal'})]:
            with self.subTest(key=key):
                original = self.run_data[key]
                self.run_data[key] = value
                with self.assertRaises(ValueError):
                    self.verify()
                self.run_data[key] = original

    def test_workflows_wire_strict_steps_to_both_release_channels(self):
        nightly = (ROOT / candidate.WORKFLOW).read_text()
        self.assertIn(f'- name: {candidate.DESIGN_STEP}\n'
                      '      uses: ./.github/actions/verify-flutter-checks\n'
                      "      with:\n        full-design: 'true'", nightly)
        self.assertEqual([line.strip() for line in nightly.splitlines() if 'continue-on-error:' in line],
                         ["continue-on-error: ${{ github.event_name == 'schedule' }}"] * 2)
        release = (ROOT / '.github/workflows/macos-release.yml').read_text()
        self.assertIn('needs: candidate-verification', release.split('  release-preflight:\n')[1].split('  release:\n')[0])
        self.assertIn('needs: release-preflight', release.split('  release:\n')[1])
        self.assertIn('github.event.workflow_run.id || inputs.verification_run_id', release)
        self.assertEqual(release.count('github.event.workflow_run.head_sha || github.sha'), 3)
