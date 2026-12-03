# PR and full verification

`Verify` now runs on pull requests targeting main. Require **PR Gate** in branch
protection; it is the only unconditional final check. Its dependency list includes
the selector and every job in this workflow. It rejects failure, cancellation,
`abandoned`, and any other result except success/skipped. A skipped selector is
also rejected. A cancelled workflow cannot produce a successful required gate.

The ordinary PR latency target is under 15 minutes, not a measured guarantee.
Linux Rust checks run in four independent crate shards alongside Go; formatting,
analysis and portable Dart contracts have their own Linux job. Native Flutter
checks have a 20-minute hard limit. Cold dependency compilation, runner queues,
and deliberately selected Apple integration jobs can exceed the target. Measure
first-run and warm-cache p50/p95 before treating the target as achieved.

## Existing check mapping

| Original check (12 expanded jobs) | PR behavior | Nightly / release tags |
| --- | --- | --- |
| Select affected checks | Always; Ubuntu; complete git diff including deletions/moves | Always; force full scope |
| Rust and Go checks (macos-26) | `Rust and Go checks (Linux, <check>)`: core, completion, terminal, zmodem, backend; conditional native/backend. `Rust native and bindings (macos-26)` on native Apple/ABI/hook/build/shell changes | All Linux shards plus original full native macOS suite |
| Dart and Flutter checks (macos-26) | `Dart and Flutter checks (Linux)` always: original formatting/analysis and pure Dart repository contracts. Remaining native work moves under Flutter terminal | Linux static/contract checks plus complete native Flutter coverage |
| Flutter terminal (macos-26) | Three disjoint macOS terminal-package shards, with PTY tests once on shard 0; 20-minute timeout per shard. Aggregation moves to **PR Gate** | Full native Flutter suite; 90-minute timeout |
| Rust SSH authentication, jumps, and forwarding | SSH/shared Rust runtime and network changes | Always |
| Go API and store contracts (MySQL) | Backend changes | Always |
| ZMODEM OpenSSH round trip (amd64) | ZMODEM/PTY/shared runtime changes | Always |
| Example widget tests (macos-26) | Only full scope; three deterministic file shards, blocking | Three shards; non-blocking off tags, blocking on `v*` tags |
| ZMODEM OpenSSH round trip (arm64) | Only full scope | Always |
| ZMODEM fail closed (Windows) | ZMODEM/shared runtime/Windows changes | Always |
| macOS app integration and release (macos-26) | Packaging/Xcode/release changes or forced label; full Apple scope | Always; full Apple scope |
| iOS simulator and device (macos-26) | iOS/OAuth/startup/shared support paths or forced label; full Apple scope | Always; full Apple scope |

Full scope includes `ci:full`, unknown tooling/new-module paths, or unavailable git
history. `ci:ios` and `ci:release` independently force iOS and macOS integration.
Label addition/removal reruns the PR workflow. Apple jobs no longer apply a second
filter internally, so a docs-only labeled PR cannot silently skip its requested
checks. Ordinary Dart UI changes do not force device/release builds. Goldens
remain blocking on macOS; only the Example widget matrix is allowed to fail in
non-tag full runs. No application runtime code or failing tests were disabled.

All complex job steps live in `.github/actions/verify-*/action.yml`; callers own
routing, runners, timeouts, service containers and matrices. The Example harness
adds only `--shard 0|1|2`: sorted discovered files are partitioned modulo three,
with the existing design/captured-benchmark exclusions unchanged. Each runner
still starts one Flutter process with concurrency two, preserves diagnostics,
and tears down its process group. Artifact names include the shard number.

## Branch protection migration

1. After this PR's checks appear, add **PR Gate** as the required GitHub Actions
   check on main (and to any matching repository ruleset).
2. Remove required `Flutter terminal (macos-26)` and any individual conditional
   checks from the old Verify matrix. Their skipped runs are represented safely
   by PR Gate; requiring them separately defeats path routing.
3. Keep PR review, conversation-resolution, and no-force-push policies unchanged.
   Update badges/scripts using renamed check names according to the table.
   The `Verify` workflow name and `verify.yml` badge URL remain unchanged;
   workflow_dispatch now belongs to `nightly-verify.yml`.

This PR does not modify repository settings. `macOS Update Checks`, native cache
acceptance, and the feature-branch preview remain separate workflows with their
existing purposes; they are not new required checks in this migration.

## Full verification and publication

`Nightly Verify` runs daily at **02:00 Asia/Shanghai** (`0 18 * * *` UTC), on `v*`
tags, and manually. Its workflow/ref concurrency never cancels an in-progress
run, and every matrix has fail-fast disabled. GitHub concurrency still has its
normal pending-run queue semantics; this does not promise an unlimited queue.
Tag preflight runs before the verification matrix. Manual full runs can opt in
to the same preflight or render failed-golden candidates for review.

**Automatic stable publication is now tag-driven**, because PR Verify no longer
runs on pushes and a nightly run may tolerate Example flakes. With
`MACOS_RELEASE_ENABLED=true`, a successful full `v1.1.<commit count>` tag run
triggers macOS Release. Preflight checks that the verified commit is on main and
that the tag matches the existing stable version scheme. Scheduled/manual full
runs cannot authorize automatic publication. Manual macOS Release from main
still publishes requested `0.1.x` prereleases as before. Existing immutable-release,
draft-resume, stale-build and signed test-channel safeguards remain in place.

Before creating a stable tag, commit non-empty `docs/release/<version>.md` for the
final commit-count version; account for the notes/merge commit in that count.
Stable releases now use that reviewed notes file instead of generated notes.
A tag created with GitHub's default GITHUB_TOKEN does not recursively start
workflows; push release tags through an authorized user/App token when needed.

## Preflight and caches

The Ubuntu preflight has a five-minute ceiling. The offline Python validation
itself takes well below a minute and checks:

- A nonempty target-version notes file (a heading alone is insufficient).
- The app pubspec's version/build and the macOS Info.plist Flutter substitutions;
  conflicting app Xcode version overrides are rejected. RunnerTests' independent
  `1.0` version is deliberately excluded.
- Matching canonical/published Cargo versions for core and completion_core.
- The release builder still passes RELEASE_VERSION/RELEASE_BUILD through Flutter
  build flags. The root pubspec is an unversioned workspace; native crates have
  independent library versions. The existing `0.1.x` / `1.1.N` release overrides
  do not require rewriting the iOS/development app or crate versions.
- Nonempty certificate, password, provisioning profile, Sparkle keys and Developer
  ID identity; either the complete notarization API-key tuple or Apple-account
  tuple, using the existing precedence. Secret **names**, never values, appear in
  errors. Actual key validity and Apple connectivity still run on macOS before
  building via the existing notarytool/Sparkle checks.

Secrets and variables are unchanged; see [macOS release setup](release/MACOS_RELEASE.md).
PR jobs never require production signing secrets. Missing credentials on a tag
fail visibly in preflight rather than silently skipping verification as success.

Rust dependency caches now also cover Linux/Windows acceptance jobs. The shared
Rust action runs Xcode key generation only on macOS and retains its dependency-only
policy and scoped flutter-checks compiler-cache pilot. Flutter/pub caches use the
existing pinned composite. Go uses setup-go/go.sum. CocoaPods caches downloads
only for Apple integration and signed release builds, not generated projects,
keychains, signed artifacts, or test results.

## d995de9 failure investigation and validation limits

[Verify run 46608585832](https://github.com/robinfai/ianvs-terminal/actions/runs/46608585832)
failed at the old `Flutter terminal (macos-26)` aggregator. Its log reports
`NATIVE_RESULT: abandoned`, `FLUTTER_RESULT: abandoned`, `EXAMPLE_RESULT: success`.
The jobs API reports both native/static upstream jobs as cancelled, with no runner
name or steps. Their log endpoint returns BlobNotFound. The aggregator correctly
exited 1; this is not evidence of an application assertion failure. The available
records cannot establish why GitHub abandoned those two allocations. Other runs
of the same SHA succeeded. This refactor does not claim to fix a product bug or
hide cancellation; PR Gate explicitly rejects `abandoned` too.

Validation performed: actionlint 1.7.11 on every workflow and synthetic workflow
wrappers for all composite steps; YAML/needs/local-action checks; shell syntax;
CI policy tests including execution of PR Gate across every upstream status;
release preflight positive/negative tests and release helper tests. The local
host denies AF_UNIX sockets, preventing one unchanged native-cache test from
running; it remains enabled in GitHub CI. Six release tests require macOS and are
skipped by their existing platform guards on Linux. Flutter/Rust/Go builds,
Apple signing, runner availability, and the sub-15-minute target require hosted
CI; they are not established by local policy tests.

## First hosted PR run follow-up

The first hosted run exposed action-manifest restrictions missed by workflow-step
lint wrappers: composite metadata cannot use matrix expressions, and composite
conditions cannot read the vars context. Static action names and an explicitly
forwarded IANVS_NATIVE_HOOK_CACHE environment variable correct these failures;
regression tests now reject workflow-only contexts in every composite. The
execution-target documentation manifest also now references the extracted
verification scripts rather than their previous locations.

The Linux Rust core unit job reached 504 passing tests, two existing ignored
tests, and one failing assertion in
`shell_bootstrap::bash_preexec_tests::bash_preexec_status_survives_legacy_and_modern_prompt_dispatch`
(`native/core/src/shell_bootstrap/bash_preexec_tests.rs:146`). On `/bin/bash`,
`legacy-deferred-string` emitted preexec for `false` but no `command_finished`
event by the next observed prompt (expected 1, actual 0). This is an existing
Bash/PTY test or implementation portability issue exposed by moving the suite
to Linux; determining the missing event's cause requires a separate reproduction.
It remains **blocking**; no test filter, continue-on-error, or runtime-code fix
has been used to conceal it. The PR cannot yet be called fully verified.

## Timeout follow-up

Hosted run 46898127478 confirmed all three Example shards, Linux Dart checks,
SSH, MySQL, both ZMODEM architectures, Windows and iOS pass. The Flutter lane
hit its 20-minute limit: goldens alone took 691 seconds, then the full script
started additional native debug and generated-contract builds. PR terminal
checks now execute the existing PTY and terminal package suites in a focused
lane. The unchanged full Flutter action (goldens, archive, generated ABI/source
sync, standalone package tests and benchmarks) runs in Nightly/Release and a
separate blocking `Flutter full verification (macos-26)` job for `ci:full`.
PR Gate includes that conditional job. No failure is converted into success.
The 15-minute goal remains unmeasured until the revised lane completes in CI.

macOS integration completed its integration tests and first universal Release
build but reached 60 minutes during the required incremental rebuild. Its
explicit bound is now 90 minutes; Release resealing and RunnerTests remain
mandatory. Full Flutter verification also gets 90 minutes, independently of
the PR terminal lane's 20-minute bound.

The Linux core failure was on ubuntu-latest resolving to **Ubuntu 26.04.1**
(image 20261129.15.1). The runner is not silently downgraded and the test remains
blocking. Native cache acceptance separately rejected three remote cache write
errors; its product rebuild assertions had passed up to that transport failure.
