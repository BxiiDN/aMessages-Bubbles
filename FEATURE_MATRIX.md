# Feature matrix and test results

Status legend (per project rules, nothing is marked PASS without evidence):

* **PASS** – tested, with the evidence listed.
* **FAIL** – tested or required, and not working / not available.
* **PARTIAL** – some of it works or was verified; details in *Notes*.
* **NOT TESTED** – code exists (usually inherited unchanged from OpenBubbles) but has not
  been exercised on a device with an Apple Account by this project yet.

*Implementation* says where the code comes from: **Upstream** (OpenBubbles / rustpush,
unchanged), **AMB** (added or changed in aMessages Bubbles), **None** (not implemented).

Test environment so far: GitHub Actions `ubuntu-24.04`, Flutter 3.24.0, Dart 3.5,
Rust 1.100.1, Java 21 (Temurin 21.0.13). **No physical Android device, Apple Account,
Mac or iPhone was available to the build agent.** Device tests are listed with the exact
steps needed in [docs/TEST_PLAN.md](docs/TEST_PLAN.md).

Last updated: 2026-12-08. Release-signed build: run [47910568491](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47910568491). Final build evidence: commit `fda3fa2`, CI run [47834072937](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47834072937).

## 1. Build, packaging, project rules

| Item | Impl. | Status | Evidence / notes |
|---|---|---|---|
| Builds from public source only | AMB | PASS | Final run [47834072937](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47834072937) (commit `fda3fa2`): submodules fetched anonymously over HTTPS; no private repo; no prebuilt-binary download (no cargokit precompiled-binaries config). Earlier runs: #1 failed (submodule links lost in commit, fixed), #3 failed (Maven Central HTTP 429, retry added), #5 failed (Dart import clash from ML Kit change, fixed). |
| Universal APK (armeabi-v7a, arm64-v8a, x86_64) | AMB | PASS | Run [47834072937](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47834072937): 275.2 MB, `native-code: 'arm64-v8a' 'armeabi-v7a' 'x86_64'`, `librust_lib_bluebubbles.so` present for all three. (452 MB before dropping obsolete ABIs and the full ML Kit bundle.) |
| ARM64 APK | AMB | PASS | Run [47834072937](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47834072937): 104.7 MB, `native-code: 'arm64-v8a'`, versionCode 2001. |
| APK signature verification (`apksigner verify`) | AMB | PASS | Release run [47910568491](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47910568491): both APKs *Verifies*, schemes v2 + v3 (v1 not needed for minSdk 26). |
| SHA256SUMS.txt | AMB | PASS | Release run [47910568491](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47910568491): `4600190c174101d56629ab19135f6e029034b1e790f78866ebe5b94e2cfde428  aMessages-Bubbles-v1.0.0-arm64.apk`, `7892818dfe4570ad65c7f977ac4b78e8d9d6f79f2cf7c075a72ef6ac0efe1f01  aMessages-Bubbles-v1.0.0-universal.apk`. |
| Release signing with project key | AMB | PASS | Release run [47910568491](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47910568491): signer `CN=aMessages Bubbles, O=BxiiDN`, certificate SHA-256 `c54f4cf9c69be3abfc64fb5a984497b0028d496c715bbc4befc1002d581d2f1b`. Key only in repository secrets. |
| Draft GitHub Release v1.0.0 | AMB | PASS | Created by run [47910568491](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47910568491) with the three required files (draft, not yet published: device tests pending). |
| Reproducible build | AMB | PARTIAL | Sources pinned (pubspec.lock, Cargo.lock, submodule commits, Flutter/Java version, dependency-metadata block disabled). Bit-for-bit comparison of two independent builds not done yet. |
| Static analysis (`flutter analyze`) of project code and all 13 modified upstream Dart files | AMB | PASS | Run [47834072937](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47834072937), step 12: no errors. |
| Unit tests (`flutter test`, 6 tests for relay URL/code handling) | AMB | PASS | Run [47834072937](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47834072937), step 13: `+6: All tests passed!`. |
| Integration / instrumentation / UI tests | None | NOT TESTED | No emulator or device test harness yet. Upstream `test_driver/` not wired up. |
| No subscription / VIP / ads / IAP | AMB | PASS | Code review + build: `in_app_purchase_android`, billing flows and every `hw.openbubbles.app` call removed; `grep` over `lib/` and `android/` finds no `BillingClient`/`Purchase`/`mixpanel` usage. |
| No telemetry / trackers | AMB | PASS | Mixpanel and Play Install Referrer removed from pubspec and code; webhook log upload replaced with local share; no analytics/crash SDK in Gradle. |
| No dependency on OpenBubbles paid hosting | AMB | PASS | Code review: hosted device, ticket, waitlist, refund, restore and code-upload endpoints removed. |
| No extra aMessages Bubbles account | Upstream | PASS | Code review: only Apple Account sign-in exists. |
| Root not required | Upstream | PASS | Installed and launched on a non-rooted Xiaomi Pad 6 (2026-12-08). |
| Upstream licenses and attribution kept | AMB | PASS | LICENSE (Apache-2.0) kept, NOTICE added, submodules unmodified with own licenses. |
| Fully OSI open source | — | PARTIAL | All code public, but rustpush is SSPL-1.0 (not OSI) and `telephony_plus` has no explicit license. See NOTICE. |

## 2. Activation

| Method | Impl. | Status | Notes |
|---|---|---|---|
| Own Mac via self-hosted relay | AMB (+ Upstream rustpush `RelayConfig`) | NOT TESTED | Needs a Mac on a supported macOS version (≤ 14.3) running mac-registration-provider. |
| Another person's Mac, with permission | AMB | NOT TESTED | Same mechanism; owner shares the relay code. |
| QR code (`XXXX-…` or `amessages-relay://`) | AMB | PARTIAL | Parsing covered by unit tests (`looksLikeRelayCode`, URL normalisation). Camera scan not tested on device. |
| iPhone provider | Upstream + AMB | NOT TESTED | Needs jailbroken iPhone with phone-registration-provider. |
| Free self-hosted mode | AMB | NOT TESTED | Relay + provider documented in docs/SELF_HOSTING.md. |
| Mac may be turned off after activation | None | FAIL | Requires closed-source OpenAbsinthe. Open path needs provider online at each re-registration. |
| Activation without any Apple device | None | FAIL | Researched; no legitimate method. Not implemented by design (would bypass Apple validation). |
| OpenBubbles hardware-info / OABS codes | Removed | FAIL (intended) | Rejected with explanation; the public OpenAbsinthe stub cannot process them. |
| Apple Account sign-in + 2FA | Upstream | NOT TESTED | Uses SideStore public anisette server (third party). |

## 3. Messaging

| Feature | Impl. | Status | Notes |
|---|---|---|---|
| Send / receive iMessage | Upstream | NOT TESTED | |
| Send via Apple Account e-mail handle | Upstream | NOT TESTED | |
| Phone-number registration | Upstream | NOT TESTED | Needs iPhone provider. |
| FaceTime audio | Upstream | NOT TESTED | rustpush `facetime.rs`/`avconference.rs`. |
| FaceTime video | Upstream | NOT TESTED | |
| SMS / MMS via relay (forwarding) | Upstream | NOT TESTED | Uses `telephony_plus`. |
| Group conversations | Upstream | NOT TESTED | |
| Photos, video, audio, documents, GIF, stickers | Upstream | NOT TESTED | GIF search needs a GIPHY key (empty by default). |
| Voice messages | Upstream | NOT TESTED | |
| Tapbacks / emoji reactions | Upstream | NOT TESTED | |
| Edit message | Upstream | NOT TESTED | |
| Unsend message | Upstream | NOT TESTED | |
| Reply (threads) | Upstream | NOT TESTED | |
| Message effects / animations | Upstream | NOT TESTED | |
| Typing indicator | Upstream | NOT TESTED | |
| Read receipts | Upstream | NOT TESTED | |
| Delivered status | Upstream | NOT TESTED | |
| Local scheduled messages | Upstream | NOT TESTED | Settings → Scheduling. |
| Message search | Upstream | NOT TESTED | |
| Pin / mute / archive | Upstream | NOT TESTED | |
| Contact sync (Android address book) | Upstream | NOT TESTED | Desktop Google CardDAV needs own OAuth client. |
| iCloud message history sync | Upstream | NOT TESTED | CloudKit client in rustpush. |
| Local backup / restore | Upstream | PARTIAL (impl.) / NOT TESTED | Settings and theme backup exist; full message-database backup not implemented. |
| Real-time notifications | Upstream | NOT TESTED | Persistent APS connection in a foreground service. |
| Quick reply from notification | Upstream | NOT TESTED | `RemoteInput` in notification code. |
| Sender identity verification | Upstream | NOT TESTED | Unchanged rustpush behaviour. |

## 4. Integrations

| Feature | Impl. | Status | Notes |
|---|---|---|---|
| OpenPigeon (Madrid extension host) | Upstream | NOT TESTED | Host interface kept; OpenPigeon installed separately (not bundled; PolyForm Shield). |
| Compatible mini games | Upstream | NOT TESTED | Via OpenPigeon / iMessage extensions. |
| Find My (with location sharing consent) | Upstream | NOT TESTED | |
| iCloud Shared Albums | Upstream | NOT TESTED | `www.icloud.com/photostream/join` links handled. |
| Cross-device sync | Upstream | NOT TESTED | Via iCloud/CloudKit. |
| Multiple separate Apple Accounts | None | FAIL | App supports a single Apple Account per install. |
| Media quality settings | Upstream | NOT TESTED | |
| Storage / cache management | Upstream | NOT TESTED | |
| Self-hosted anisette server | None | FAIL | URL is fixed in rustpush's omnisette dependency; planned. |

## 5. Design and UI

| Feature | Impl. | Status | Notes |
|---|---|---|---|
| Name "aMessages Bubbles", unique app ID `io.github.bxiidn.amessagesbubbles` | AMB | PASS | `aapt2 dump badging`: `package: name='io.github.bxiidn.amessagesbubbles' versionName='1.0.0'`, `application-label:'aMessages Bubbles'` (run [47834072937](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47834072937)). |
| Original logo (launcher, adaptive, monochrome, splash) | AMB | PARTIAL | Generated from the provided logo; rendered previews checked; not yet seen on a launcher. |
| Apple-Messages-inspired UI, blue/green bubbles | Upstream | NOT TESTED | |
| Light / dark / AMOLED ("OLED Dark") | Upstream | NOT TESTED | |
| Adaptive phone / tablet layout, split view | Upstream | NOT TESTED | Tablet mode in upstream. |
| Portrait and landscape | Upstream | NOT TESTED | |
| Theme / font / text-size settings | Upstream | NOT TESTED | |
| Indonesian UI language | None | FAIL | Upstream has no localisation framework; UI is English only. Docs are partly bilingual. |

## 6. Compatibility

| Target | Status | Notes |
|---|---|---|
| minSdk 26 (Android 8.0) – targetSdk 36 | PARTIAL | Manifest values verified with `aapt2` (compileSdk 36). Not run on any Android version yet. |
| Android 17 | NOT TESTED | Built against API 36; runs through compatibility behaviour. |
| ARM64 / ARM32 / x86_64 native libraries | PARTIAL | Rust library present for all three ABIs in the universal APK (run [47834072937](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47834072937)). Not executed on hardware. |
| Xiaomi Pad 6 (HyperOS, SD 870) | PARTIAL | 2026-12-08, owner's device: release arm64 APK installs without root, launches, launcher icon and name correct, setup reaches *Activation* (step 5 of 9) in landscape tablet layout with dark theme. Activation not done yet (needs provider). |
| MIUI, One UI, ColorOS, OxygenOS, stock | NOT TESTED | OEM background-restriction tips in docs/INSTALL.md. |
| Windows / Linux | NOT TESTED | Runners exist upstream; not built by CI. |

## 7. Security and privacy

| Item | Status | Evidence / notes |
|---|---|---|
| End-to-end encryption preserved | PASS (code review) | rustpush used unmodified at pinned commit. Runtime not tested. |
| Credentials in Android Keystore | PASS (code review) | `AndroidNativeKeystore.kt` uses `AndroidKeyStore`; desktop uses a software keystore (not shipped). |
| Credentials not sent to third parties | PASS (code review) | Relay receives only validation requests; webhook uploads removed. |
| No telemetry | PASS (code review) | See section 1. |
| Upstream OAuth client / tokens removed | PASS | Found by GitHub push protection; replaced by build-time defines. |
| Dependency vulnerability audit (OSV-Scanner on `rust/Cargo.lock` + `pubspec.lock`) | PARTIAL | Workflow `audit.yml`. Upstream lockfiles: **72** known vulnerabilities in 39 packages ([run 47823479311](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47823479311)). After semver-compatible bumps (`openssl` 0.10.82, `tokio` 1.51.6, `rustls` 0.23.48, `rustls-webpki` 0.103.17, `zip` 2.6.1, `bytes`, `rand`, `ring` 0.17.14, `time`, `url`, `serde_json`, `jose`, `shared_preferences_android`): **37** in 22 Rust packages, Dart clean ([run 47831511087](https://github.com/BxiiDN/aMessages-Bubbles/actions/runs/47831511087)). Remaining fixes need major-version changes inside rustpush/its deps: `zip` 2→9 (2 critical), `reqwest` 0.11 → old `rustls` 0.20/0.21 + `rustls-webpki` 0.101 + `h2` 0.3 + `webpki-roots` 0.25, `ring` 0.16, `cookie` 0.17, `idna` 0.3, `quick-xml` 0.32, `xmas-elf` 0.9, `memmap2` 0.5, plus unmaintained-crate notices (`bincode`, `paste`, `instant`, `proc-macro-error2`, …). |
| Network-loss / reconnect behaviour | NOT TESTED | |
| RAM / battery / crash / ANR measurements | NOT TESTED | |

## Known issues and risks

1. Activation needs a provider on macOS ≤ 14.3 (or a jailbroken iPhone) that stays reachable.
2. rustpush's activation path signs requests with the legacy FairPlay certificate bundled in
   the public rustpush repository (upstream design; per-version certificates are not public).
   aMessages Bubbles adds no certificates of its own.
3. Apple may block or rate-limit unofficial clients and shared provider identities.
4. Anisette provisioning depends on SideStore's public server.
5. `telephony_plus` license is unspecified upstream.
