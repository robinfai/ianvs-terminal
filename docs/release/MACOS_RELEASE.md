# macOS releases and updates

Trail uses Sparkle 2.10.0 (pinned exactly), Developer ID signing, Apple
notarization, signed update archives and a signed appcast. GitHub Releases hosts
both the app and the feed. This release requires macOS 14 or later under the project
[latest-four-major-versions policy](../APPLE_PLATFORM_COMPATIBILITY.md). The menu **Trail → Check for Updates…** opens Sparkle's
standard UI. Release clients check daily; automatic download/install is disabled.
Installation restarts the application through its existing confirmation and Dart
shutdown/save handshake. Development builds and builds without an update key do
not contact the release feed.

## Main branch and versioning

The repository ruleset `main requires pull requests` targets `refs/heads/main`,
requires PRs, prohibits force pushes and deletion, and has no bypass actors.
It requires resolving review threads, but no mandatory second reviewer, so the
owner can merge their own PRs. Ruleset ID: `23715048`.

`macos-release.yml` supports two modes on main:

- Manual **Run workflow** publishes the requested version (default `0.1.1`) as a
  GitHub Pre-release, never Latest. Add `docs/release/<version>.md` first.
- Successful full verification of a `v1.1.<commit count>` tag publishes that
  stable version only when `MACOS_RELEASE_ENABLED=true` and the commit is on main.
  Add non-empty `docs/release/<version>.md` before tagging. Leave the variable
  unset during testing; ordinary pushes and nightly runs do not publish.

Before either mode can use release credentials, a read-only job checks the exact
candidate SHA against a completed Nightly Verify run from this repository. Manual
prereleases require a manual run on main. Stable releases use the triggering
tag run. Both require successful full design, both Linux Example shards, native
Example and every required platform and protocol job. A missing, skipped or
failed required check blocks release.

Both modes require valid signing, notarization, and Sparkle credentials. The
separate Verify workflow runs the PR gate; Nightly Verify runs the full tag matrix.
See [CI migration and check mapping](../ci-pr-nightly.md).

Each merged revision is versioned `1.1.<git rev-list --count HEAD>`;
its build number is that same commit count. Full git history and no history
rewrites are required. No version-bump commits or writes to main are needed.
This series follows the existing `v1.0.0` release; it does not change iOS versions.

Publication is serialized. Already-published or superseded versions are skipped.
A draft release is populated with all assets before being made public/latest.
Reruns can resume only a draft targeting the same commit. The stable feed URL is:

`https://github.com/robinfai/ianvs-terminal/releases/latest/download/appcast.xml`

Do not mark unrelated releases or releases without a signed appcast as latest.
Do not replace published application archives or rewrite tags. The 0.1.x test
channel intentionally advances only v0.1.0/appcast.xml and its SHA256SUMS after a
new signed release is public; CI requires increasing version and build numbers. To roll back code, merge a revert
PR to produce a higher version number. Existing clients without Sparkle need one
manual installation of the first updater-enabled release.

## One-time credentials

Configure in **Settings → Secrets and variables → Actions**. Never commit keys.
Free Apple accounts (Personal Teams) can be used for local development, but do
not meet Apple's [Developer ID requirements](https://developer.apple.com/developer-id/)
for the certificate and notarization required by this
production pipeline. Leave `MACOS_RELEASE_ENABLED` unset until a suitable Apple
Developer Program membership and all credentials below are ready. Sparkle keys
are generated separately and do not replace Apple's signing credentials.

After configuring credentials, manually publish a prerelease from Actions.
Set `MACOS_RELEASE_ENABLED=true` only when automatic stable publication is desired;
remove it or set it to `false` to disable automatic publication.
Once enabled, the workflow still fails before building/publishing if credentials
are missing. It does not silently downgrade public releases to ad-hoc or Apple
Development signing.

Repository secrets:

| Name | Value |
| --- | --- |
| `MACOS_CERTIFICATE_P12_BASE64` | Base64 of the exported Developer ID Application certificate **and private key** |
| `MACOS_PROVISIONPROFILE_BASE64` | Base64 Developer ID provisioning profile for `work.ianvs.trail`, authorizing its Keychain group |
| `MACOS_CERTIFICATE_PASSWORD` | Password protecting that P12 |
| `NOTARY_API_KEY_BASE64` | Optional: base64 of a team App Store Connect API `.p8` key; takes precedence over Apple account authentication |
| `APPLE_ID` | Developer Apple account email, when not using an API key |
| `APPLE_APP_SPECIFIC_PASSWORD` | Apple app-specific password, when not using an API key |
| `SPARKLE_PRIVATE_KEY` | Base64 32-byte Ed25519 seed exported by Sparkle `generate_keys -x`; this is the file's text, not base64 encoded a second time |

Repository variables:

| Name | Value |
| --- | --- |
| `MACOS_RELEASE_ENABLED` | Set to `true` to enable automatic or stable publication; manual prereleases do not require it |
| `MACOS_SIGNING_IDENTITY` | Exact identity, e.g. `Developer ID Application: Name (TEAMID)` |
| `APPLE_TEAM_ID` | Developer Team ID, when using Apple account authentication |
| `NOTARY_KEY_ID` | Apple API key ID (API key mode only) |
| `NOTARY_ISSUER_ID` | Apple API issuer ID (API key mode only) |
| `SPARKLE_PUBLIC_KEY` | Public key corresponding to `SPARKLE_PRIVATE_KEY` |

Use Sparkle's `generate_keys --account trail-production` once, then export and
back up the key securely. Keep this key across releases. Production CI verifies
that the public/private keys match before building. Certificates are imported
into a temporary runner keychain, signing files have restricted permissions, and
the keychain/files are deleted at job completion.

## Release validation

The workflow builds a universal app, signs nested Mach-O binaries and bundles
inside-out, verifies both architectures, submits to Apple, requires `Accepted`,
staples the ticket, runs Gatekeeper assessment, then packages/signs the final
archive bytes. It also creates a compressed DMG containing the same app and an
Applications shortcut, signs and notarizes the DMG, staples its ticket, and
verifies the image and Gatekeeper assessment before publishing.
It uploads the ZIP, DMG, signed `appcast.xml`, and `SHA256SUMS` (covering both
archives and the feed). Sparkle continues to use the ZIP.
For first install, open the DMG and drag Trail.app to Applications. The ZIP
remains available for manual extraction.

PR checks run release helper tests, real EdDSA validation/tampering tests, build
the macOS client, and run RunnerTests (including safe shutdown and update config).
The existing general Verify workflow remains separate.

## Isolated end-to-end acceptance

Run on a Mac with a graphical login. This uses temporary test keys and an ad-hoc
signed copy, and does **not** establish production notarization/Gatekeeper success.

```sh
# From the repository root:
bash tools/release/fetch_sparkle.sh /tmp/trail-sparkle
(cd example && flutter build macos --release)
bash tools/release/prepare_update_test.sh \
  example/build/macos/Build/Products/Release/Trail.app \
  /tmp/trail-update-fixture /tmp/trail-sparkle/bin 9123
python3 -m http.server 9123 --bind 127.0.0.1 \
  --directory /tmp/trail-update-fixture/downloads
```

Open `/tmp/trail-update-fixture/installed/Trail Update Test.app`. Its bundle ID is
`work.ianvs.trail.update-test`, separating application support and preferences from
Trail. Only this test identity accepts an HTTP loopback feed. All other feeds must
use HTTPS. The fixture starts at build 900001 and offers build 900002.

1. Select **Check for Updates…**; verify the offered version is 9.0.900002.
2. Download; request Install and Relaunch. Cancel the Trail quit confirmation;
   verify the old client remains running and has not been replaced.
3. Retry and confirm quit; verify the app restarts and the installed bundle's
   `CFBundleVersion` is 900002. Check again; it must report up to date.
4. For a fresh fixture, alter a byte in the ZIP after signing. Download must fail
   verification and the installed build must remain 900001. Also test an altered
   signed feed and unavailable server; neither may report an update as installed.
5. Repeat an old-to-new upgrade with real notarized releases from GitHub on a Mac
   with normal Gatekeeper settings before calling production updates verified.

Keep the test private key out of evidence/PR attachments. Stop the loopback server
and close the test client after acceptance.

## 发布前检查（2026-11-05 事故记录）

0.1.4 曾因遗漏 `docs/release/0.1.4.md` 在版本选择步骤失败，自动更新仍显示
0.1.3 为最新版本。以后每次手动发布前，必须确认目标版本说明文件存在于将要
构建的 **远端 main 提交**，不能只存在于工作区或 PR 分支。

- 触发前检查版本说明、目标提交、版本号和现有 release，缺少说明先补齐并合并。
- 触发后跟进版本选择、构建、签名、公证、发布和测试通道 appcast 更新。
- 只有 release 已公开且 appcast 指向新版本，才能报告“已发布/可自动更新”。
- 本地构建成功、任务排队或触发成功均不等于已发布；失败必须说明原因。

## 0.1.0 测试版与跨项目凭据复用

同一 Apple Developer 团队的 Developer ID Application 证书可用于 Trail 和
Linefold，无需为每个 app 重新申请证书。保留 Trail 自己的 bundle ID、entitlements
和 Sparkle 密钥。不要复制 Linefold 的 Quick Look 签名逻辑或更新密钥。

可从本机加密 P12 复用证书与导出密码。GitHub repository Secrets 不能读回，
也不会自动共享到其他仓库；需将 Apple 登录邮箱、专用密码分别保存至本仓库
`APPLE_ID`、`APPLE_APP_SPECIFIC_PASSWORD`。不要提交私钥或把密码发送到聊天。

先在 main 上手动运行 Nightly Verify，记下成功运行的数字 ID。若 main 已前移，重新验证新提交。发布操作示例：

```sh
gh workflow run macos-release.yml --repo robinfai/ianvs-terminal --ref main -f version=0.1.0 -f verification_run_id="$VERIFIED_RUN_ID"
```

该操作签名、公证并发布 `v0.1.0`，产物为 universal ZIP、DMG、签名 appcast 和 SHA256SUMS。
不设置 Latest。0.1.x 测试版共用 `v0.1.0/appcast.xml`，使已发布的 0.1.0
无需重新安装即可发现 0.1.1。每次发布先完成签名、公证及新版本发布，再更新
该签名清单和对应校验文件；旧 ZIP 和标签保持不变。后续正式版需另行规划 stable feed 迁移。发布后仍需在真实 macOS 上下载、
解压、启动并验证终端功能。CI 成功不代表支持窗口内所有系统版本均已实测。

参考：[Apple Developer ID](https://developer.apple.com/developer-id/)、
[Apple 公证](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)、
[GitHub CI 证书](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications)。

Developer ID 不支持原生 Apple 登录 entitlement；macOS 由客户端调用 ASWebAuthenticationSession 直达 Apple 授权，服务端校验后自动回到 App，iOS 保留原生登录。认证会话可能由 macOS 默认浏览器承载，但不经过管理控制台中转页。分发流水线校验 profile 的类型、有效期、团队、Bundle ID 及 Keychain 授权，嵌入 profile 后签名、公证。不要通过重新生成 profile 或强加 entitlement 来绕过平台限制。
