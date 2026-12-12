"""Check read-only Actions evidence before granting access to release credentials."""
import argparse
import json
import re
import subprocess
import sys

WORKFLOW = '.github/workflows/nightly-verify.yml'
DESIGN_JOB = 'Flutter terminal (macos-26)'
DESIGN_STEP = 'Verify terminal packages and full design suite'
EXAMPLE_LINUX = [f'Example widget tests (Linux, shard {i})' for i in (0, 1)]
EXAMPLE_NATIVE = 'Example native tests (macos-26)'
REQUIRED = {
    'Select affected checks', 'Dart and Flutter checks (Linux)',
    'Go backend checks (Linux)', 'Go API and store contracts (MySQL)',
    'Rust native and bindings (macos-26)', 'Rust SSH authentication, jumps, and forwarding',
    'ZMODEM fail closed (Windows)', 'macOS app integration and release (macos-26)',
    'iOS simulator and device (macos-26)', DESIGN_JOB, EXAMPLE_NATIVE, *EXAMPLE_LINUX,
    *(f'Rust checks (Linux, {crate})' for crate in ('core', 'completion', 'terminal', 'zmodem')),
    *(f'ZMODEM OpenSSH round trip ({arch})' for arch in ('amd64', 'arm64')),
}
REQUIRED_STEPS = {
    DESIGN_JOB: DESIGN_STEP,
    EXAMPLE_NATIVE: 'Run ./.github/actions/verify-example-checks',
    **{name: 'Run ./.github/actions/verify-example-linux' for name in EXAMPLE_LINUX},
}


def verify(run, jobs, *, repo, sha, ref, event):
    """Reject missing, skipped, masked or failed candidate checks."""
    if not re.fullmatch('[0-9a-f]{40}', sha):
        raise ValueError('Expected a complete candidate commit SHA')
    expected = {'path': WORKFLOW, 'head_sha': sha, 'head_branch': ref,
                'event': event, 'status': 'completed'}
    for key, value in expected.items():
        if run.get(key) != value:
            raise ValueError(f'{key}: expected {value}, found {run.get(key)}')
    if run['repository']['full_name'] != repo or run['head_repository']['full_name'] != repo:
        raise ValueError('Verification must originate in the release repository')
    required = REQUIRED | ({'Release preflight'} if event == 'push' else set())
    seen = set()
    errors = []
    for job in jobs:
        name = job['name']
        if name in seen:
            errors.append(f'duplicate job {name}')
        seen.add(name)
        if name not in required and name in ('Warm prebuilt core cache (macos-26)', 'Release preflight'):
            if job['conclusion'] == 'skipped':
                continue
        if job['status'] != 'completed' or job['conclusion'] != 'success':
            errors.append(f'{name}: {job["conclusion"]}')
        steps = job['steps']
        for step in steps:
            if step['conclusion'] not in ('success', 'skipped'):
                errors.append(f'{name} / {step["name"]}: {step["conclusion"]}')
        if name in REQUIRED_STEPS and not any(
            step['name'] == REQUIRED_STEPS[name] and step['conclusion'] == 'success' for step in steps
        ):
            errors.append(f'{name}: missing successful {REQUIRED_STEPS[name]}')
    errors.extend(f'missing job {name}' for name in sorted(required - seen))
    if run['conclusion'] != 'success':
        errors.append(f'workflow: {run["conclusion"]}')
    if errors:
        raise ValueError('\n'.join(errors))


def api(path):
    return json.loads(subprocess.check_output(['gh', 'api', path]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repo', required=True)
    parser.add_argument('--run-id', required=True)
    parser.add_argument('--sha', required=True)
    parser.add_argument('--ref', required=True)
    parser.add_argument('--event', choices=('push', 'workflow_dispatch'), required=True)
    args = parser.parse_args()
    if not re.fullmatch('[1-9][0-9]*', args.run_id):
        parser.error('run ID must be a positive integer')
    path = f'repos/{args.repo}/actions/runs/{args.run_id}'
    run = api(path)
    attempt = run['run_attempt']
    lines = subprocess.check_output(
        ['gh', 'api', '--paginate', '--jq', '.jobs[] | @json',
         f'{path}/attempts/{attempt}/jobs?per_page=100'], text=True)
    verify(run, [json.loads(line) for line in lines.splitlines()], repo=args.repo,
           sha=args.sha, ref=args.ref, event=args.event)
    print(f'Candidate {args.sha} passed {run["html_url"]}/attempts/{attempt}')


if __name__ == '__main__':
    try:
        main()
    except (ValueError, KeyError, subprocess.CalledProcessError) as exc:
        sys.exit(f'Release verification rejected: {exc}')
