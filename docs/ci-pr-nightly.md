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

| Check | PR behavior | Scheduled Nightly / release tags |
| --- | --- | --- |
| Select affected checks | Always; Ubuntu (`fetch-depth: 2`); compare the tested merge to its validated base parent, including deletions/moves | Always; force full scope |
| Rust checks (Linux, `<check>`) | Dynamic crate shards (`core`, `completion`, `terminal`, `zmodem`) only when `native/` or package native hooks change | All 4 Rust shards plus macOS `Rust native and bindings (macos-26)` |
| Go backend checks (Linux) | `backend/` changes only (`gofmt`, `go vet`, `go test -race`); decoupled from Rust | Always |
| Dart and Flutter checks (Linux) | Always (`ubuntu-latest`, cached Flutter SDK): formatting, analysis, single-invocation repo contract tests | Always |
| Example widget tests (Linux, shard `0..1`) | Default on `example/`, `packages/`, `native/`, or root `pubspec.*` changes: 2 Linux shards running 305+ portable `example/test/` files including SSH recovery and keyboard traversal, plus the design-only PR contracts (zero macOS runners, zero Rust compilation) | Always (non-blocking off tags, blocking on `v*` tags) |
| Example native tests (macos-26) | Single `macos-26` runner for the 7 macOS-only FFI/ACP/recording `example/test/` files, triggered only on native/ACP/recording/dependency changes; reuses SHA-256 verified prebuilt `libianvs_core.dylib` and cached ACP dylib | Always (non-blocking off tags, blocking on `v*` tags) |
| Visual smoke (macos-26) | Only on shared UI/shell/layout/composer/terminal/assets/design changes: runs the 2 macOS 26 golden comparisons using the SHA-256 verified prebuilt `libianvs_core.dylib` cache | Full 53-image golden suite runs in `Flutter terminal (macos-26)` |
| Flutter terminal (macos-26, `pty` / `terminal`) | Only when `packages/` or `native/` or root `pubspec.*` changes (never triggered by `example/`-only PRs); runs real Cargo Hook + `sccache`, 20-minute timeout | Full native Flutter suite + 53 visual baselines; 90-minute timeout |
| Rust native and bindings (macos-26) | Native Apple/ABI/hook/build/shell changes | Always |
| Rust SSH authentication, jumps, and forwarding | SSH/shared Rust runtime and network changes | Always |
| Go API and store contracts (MySQL) | Backend changes | Always |
| ZMODEM OpenSSH round trip (`amd64` / `arm64`) | `amd64` on ZMODEM/PTY/shared runtime changes; `arm64` on full scope | Both `amd64` and `arm64` |
| ZMODEM fail closed (Windows) | ZMODEM/shared runtime/Windows changes | Always |
| macOS app integration and release (macos-26) | `example/macos/`, `tools/release/`, non-iOS `example/integration_test/`, or `ci:release`; uses PR Debug mode (`VERIFY_APPLE_FULL=0`) unless `ci:full`/`ci:release` | Always with `VERIFY_APPLE_FULL=1` (full universal Release + resealing) |
| iOS simulator and device (macos-26) | `example/ios/`, `ios/`, iOS integration tests, or `ci:ios`; uses PR Debug mode (`VERIFY_APPLE_FULL=0`) unless `ci:full` | Always with `VERIFY_APPLE_FULL=1` (Device Release + Archive + arm64 export checks) |

Full scope includes `ci:full`, unknown tooling/new-module paths, or unavailable git
history. `ci:ios` forces iOS verification and `ci:release` forces full macOS Release verification (`apple_full=true`).
Label addition/removal reruns the PR workflow. All non-routing jobs use shallow checkouts (`fetch-depth: 1`),
and non-hook macOS test jobs (`ui-contracts`, `example-checks`) reuse a SHA-256 and `lipo`-verified
prebuilt `libianvs_core.dylib` keyed by exact git tree blob hashes (`git ls-files -s native/ packages/ianvs_pty/hook/ tools/build_core.sh`),
Xcode version, host architecture, and Rust version. `flutter-checks`, `flutter-full`, `macos-app`, `Nightly Verify`,
and `native-cache-acceptance` retain real Cargo Hook compilation.

## Visual verification

| Change or event | Blocking visual coverage |
| --- | --- |
| Ordinary Flutter/application PR | Linux Example shards run widget contracts for 320-point layout, input menu state across keyboard resize, SSH recovery with draft and output, keyboard-only command palette traversal, and the 12-point rule-editor gap. |
| Shared UI, shell/layout, composer, terminal painting, assets or design fixtures | Same contracts plus two screenshots on macOS 26, Flutter 3.44.2: the desktop command palette (shared chrome, typography and icons) and narrow four-pane terminal (paint, active pane and scaled titles). |
| PR with full CI scope | Runs the two PR screenshots and widget contracts. The full native verification and Example matrix run independently. |
| Nightly, manual full run or release tag after preflight | All 53 image comparisons and the full design suite. The visual-review-macos-26 artifact pairs expected and actual images by their full relative paths. Rejections also retain Flutter’s isolated and masked diffs. |

Paths are selected by `tools/ci/changed_jobs.py`. The UI job runs independently of the PTY and terminal package jobs. It sets up
the pinned SDK and verifies the prebuilt native core before loading it. The same **PR Gate** aggregates it.
See [baseline policy](../example/test/design/goldens/README.md) for OS-specific
expectations and the unchanged comparator limits.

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
requires the ID of a successful manual Nightly Verify run from main at the
exact requested SHA. Manual and tag runs require every Example shard and
the full design suite to pass before the commit is eligible for publication. Existing immutable-release,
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

## Failure diagnosis and regression checks

The PR terminal lane builds only `ianvs_pty`; standalone `ianvs_terminal_core`
builds belong to full verification. The old cache gate incorrectly required both
packages in every lane, despite real cache requests/hits from the PR tests.
The gate now accepts a declared suite (`pr-terminal` or `full`), never derives its
expectations from observed events, and still rejects missing builds, zero requests,
invalid counters, and unknown suites. Full verification still requires both packages.
Negative tests prove a missing PTY build fails the PR gate and a missing standalone
build fails the full gate. The PR runs the original unfiltered terminal `flutter test` once, alongside an
independent PTY lane. The initial three-way terminal split repeated the same
Native Hook build and competed to write identical immutable cache keys. The
2026-12-03 four-lane measurement passed tests but took 24m35s including queues,
with 28, 7 and 59 cache write errors in the terminal shards. Coalescing only the
terminal partitions removes those duplicate builds/writers without dropping a
test. PTY and terminal retain their different deployment-target cache boundaries.
The optional numeric partition harness and its complete-coverage regression tests
remain available; Nightly and full Flutter retain their original commands.

Ubuntu 26.04's systemd profile installs `PROMPT_COMMAND` as an array plus OSC 3008
signalling. The isolated bash-preexec compatibility fixture assigned a string to
that inherited array, changing index 0 but leaving the system profile's tail.
That unexpected callback consumed/rearmed the fixture's preexec state at the wrong
point: `precmd`, `precmd.pwd`, then `preexec(false)` appeared at the next prompt,
without `command_finished`. This was fixture contamination, not a missing native
application event established by the test. See the upstream profile:
https://github.com/systemd/systemd/blob/main/profile.d/80-systemd-osc-context.sh

The fixture now unsets its own dispatcher before constructing each declared
string/sparse-array style. The real-PTY test deliberately seeds an inherited array
tail on every platform, reproducing the original failure before this fix, and
asserts the tail never runs afterward. All original exact event-count, exit-code,
raw/Composer, legacy/modern, deferred/installed, and prompt-preservation assertions
remain. No runner profile is disabled, no older runner is substituted, and no
application runtime source is changed. Canonical and packaged test sources match.
Optional IANVS_TEST_BASH adds a release to the installed-shell matrix (it cannot
remove installed-shell coverage); assertion failures retain raw terminal bytes.
Local Bash 5.2.37 and a source-built GNU Bash 5.3.9 pass the strengthened tests.

The full Flutter, macOS app and iOS lanes have 90-minute bounds: their complete
build/signature/incremental-rebuild checks remain intact. Both PR native Flutter lanes
retain their 20-minute bounds. Full hosted results and ordinary-PR wall time
(including queue time) are recorded in the PR description; local checks do not
establish the 15-minute target.
