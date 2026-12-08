# Visual regression baselines

These PNG files are inputs to the adjacent `*_visual_capture_test.dart` and
`settings_final_capture_test.dart` tests. Their subdirectories identify the
existing fixture groups; they are not historical review screenshots or proof
that the current build passes.

Run the affected test from `example/` without `--update-goldens` to compare the
current UI. Update a baseline only when an intentional UI change has been
reviewed. The capture suites target macOS rendering with fixed font assets;
follow the platform requirements in each test.

The capture suites share `../visual_capture_fonts.dart`, which loads Roboto
(regular, medium, bold, italic and bold italic) and Material Icons from the
pinned Flutter SDK, Noto Sans SC from `../fonts/`, and JetBrains Mono from the
repository's native screenshot renderer. See `../fonts/README.md` for the CJK
asset's source, revision and license. No system font files are loaded.

The helper replaces text and component-theme font families while preserving
their other styles and state-dependent colors. Its code typography, terminal
fixtures and `monospace` alias use the same loaded JetBrains Mono asset. Noto
Sans SC supplies Chinese glyphs; JetBrains Mono also supplies shortcut symbols
missing from Roboto and Noto Sans SC. The fixtures do not use the production
terminal's system-font fallback chain. Production themes remain unchanged.

macOS 26 with Flutter 3.44.2 is the CI reference environment. Its directory
contains all 53 expectations. We compared all 53 reviewed macOS 27 captures
against the macOS 26 captures through the application comparator. Forty-four
passed the existing limits and share the macOS 26 expectation. Nine require
a macOS 27 override: the command palette, profiles sheet, compact scaled profile,
advanced profile tab and five shortcut views. The comparator lists these keys
explicitly so that deleting an override fails verification.

Capture shared expectations on macOS 26. On macOS 27 update individual
platform-specific tests and stage only the reviewed override files. Reassess
exceptions against fresh captures from both hosts when fonts or engines change.
Unknown macOS major versions fail explicitly. Run the complete design suite
with `flutter test test/design` from `example/`.

The comparator permits a difference only if **all** of these hold:

- Dimensions and every alpha value are identical.
- At most 0.45% of pixels differ, and no RGB channel changes by more than 56/255.
- In both images, each changed pixel's 3×3 neighborhood has at least 20/255
  contrast in one RGB channel. For each channel its local range must also be
  at least twice that pixel's channel change.

These limits add small headroom to the reviewed fixed-font CoreText differences
(maximum 0.41029% changed pixels and 52/255 channel delta). The neighborhood
check rejects flat-color noise and shifts of solid-color boundaries that could
otherwise fit the amplitude/area budget. It does not identify fonts: similarly
small icon-edge or other edge changes can pass, so intentional UI changes still
require review. The contract tests cover threshold boundaries, a shifted region,
flat-color changes, alpha, dimensions, missing files and diff artifacts.

Rejections retain Flutter's failure images and errors; updates retain Flutter's
original implementation. `--update-goldens` writes the selected expectation for the fixture.
CI's initial comparison remains failure-blocking; a later candidate
capture may use `--update-goldens` for review artifacts, never to approve or
automatically commit a baseline. Preserve complete relative paths when copying
reviewed candidates, since several fixtures share a filename.

Design-review screenshots, logs and videos belong in `build/`, not `docs/` or
this baseline directory.

## PR 12 mainline preparation (2026-10-20)

The six macOS 26 shell/layout baselines were reviewed from CI run 39137267977
(head b33bd616): app-surfaces/current/{01-desktop-shell,02-command-palette,
03-profiles-sheet}.png and terminal-layout-review-20260916/implementation-
{dark,light,narrow}.png. Every changed pixel is confined to the bottom status
bar: the Shell status and details action moved from the middle to the right.
The user reviewed the before/current/diff comparison and requested that the
current UI become the baseline. The original CI testImage PNGs are used without
resizing or retouching. Comparator tolerances are unchanged.

Mainline reconciliation retains the current PR's single-row tab chrome and
sidebar layout, including AI actions, close/Cmd-number slots and native mouse
routing. It incorporates main's SSH-directory grouping, explicit job-control
suppression for cleanup subshells, and Xcode architecture verification support.

The same six macOS 27 fixtures were rendered locally on macOS 27.0.1 after
reconciliation. Initial rendering used Flutter 3.44.8; final comparison uses
the pinned Flutter 3.44.2 SDK as well. Their pixel differences have the same
status-bar-only bounds as the macOS 26 review; the current local PNGs update
only macos-27. Each OS keeps its own original rendering.

## 0.1.0 release preparation (2026-10-31)

Reviewed 51 macOS 26 CI testImage captures from run 41174633399, artifact
13033340481, against the previous baselines and the separately reviewed macOS 27
IDE presentation. Changes reflect the intentional surface palette, icon, focus
color, header, field, and shortcut layout changes. The original macOS 26 PNG
bytes are retained; comparator thresholds are unchanged. Basename plus exact
master-image pixel hash identified each destination. Flutter's flat failure
artifact names collided for SSH dark and Profile general; those two captures
were then reviewed from run 41176466420, artifact 13033533996, which contained
only those two failures. Their original macOS 26 captures complete the update;
no macOS 27 output was copied across OS directories.

## Worktree integration (2026-11-03)

Reviewed 43 macOS 26 failure-image pairs from CI run 41565414225, artifact
13199598820 (head e3c74e8915db29a945fb01d7d66e2db00cced081). The changes
reflect the current mainline UI: help tooltips replace persistent field prose,
settings use compact section controls, SSH forms use the shared field styling,
and Profiles uses selection plus an explicit Open action in a two-column view.
The terminal-layout changes are confined to tab/chrome controls. The reviewed
original CI testImage bytes were matched to each existing baseline by basename
and the exact decoded master-image pixel hash, then copied without alteration.
Comparator thresholds and OS-specific routing are unchanged.

The 44 corresponding macOS 27 fixtures were rendered and reviewed locally on
macOS 27.0.1 with Flutter 3.44.2. They retain that OS's original PNG output;
no image was copied between OS directories. The final macOS 26 Profile General and shared sync-service dropdown captures
were reviewed from run 41573476367, artifact 13203206442 (head b8da153e).
Profile General restores the capture lost to the earlier 01-general.png name
collision; the dropdown change is confined to that control and the next row's
position. Exact master-image pixel hashes again identify their destinations.
The original macOS 26 PNG bytes complete this update.
