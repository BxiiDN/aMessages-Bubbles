# Changelog

All notable changes to aMessages Bubbles are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/) and the project uses
[Semantic Versioning](https://semver.org/).

## [1.0.0] - unreleased (release candidate)

First release of aMessages Bubbles, forked from OpenBubbles app commit `eed1b63`
(2026-04-14) with rustpush `a7fab47` and telephony_plus `5210e94`.

### Added
- Self-hosted relay activation for both Mac and iPhone registration providers. Validation
  data is requested live from the user's own device for every registration, so activation
  works from public source without the closed-source OpenAbsinthe library.
- Relay settings dialog with URL validation (HTTPS required except for LAN/Tailscale
  addresses) and an optional access token, stored on-device.
- `amessages-relay://connect?host=…&code=…` links and QR codes.
- Clear in-app explanation when an unsupported OpenBubbles hardware-info code is used.
- Original app icon (adaptive, monochrome/themed, legacy), splash and desktop icons.
- Unit tests for relay URL/code handling.
- GitHub Actions build: universal + arm64 release APKs, apksigner verification,
  SHA256SUMS.txt, draft release on tags. Signing keys only from repository secrets.
- Documentation: README, INSTALL, ACTIVATION, SELF_HOSTING, BUILDING, FAQ, SECURITY,
  NOTICE, FEATURE_MATRIX.

### Changed
- Replaced the `google_ml_kit` meta-package (OCR, translation, face/pose detection, …) with
  only the two on-device features the app uses (entity extraction, smart reply), cutting
  the APK size substantially.
- Native libraries for obsolete ABIs (mips, mips64, armeabi, x86) are no longer packaged.
- Dependencies with published security advisories bumped to patched semver-compatible
  versions (see FEATURE_MATRIX.md §7 for what remains).
- Application ID `io.github.bxiidn.amessagesbubbles`, name "aMessages Bubbles";
  single `prod` flavor; minimum Android 8.0 (API 26).
- In-app links point to this project's repository and docs; upstream is credited in About.
- "Report issue" / "Export logs" now write a local file and open the share sheet instead
  of uploading to a developer webhook.
- Device activation codes are only shared locally (QR/clipboard), never uploaded.

### Removed
- Google Play Billing, paid hosted devices, ticket/waitlist/refund flows and every call to
  `hw.openbubbles.app`.
- Mixpanel analytics and Play Install Referrer.
- Bundled App-Review test identity (`hw_testing.plist`, `id_testing.plist`) and the
  `testing-please-letmein` bypass.
- Hard-coded Beeper access token and default Beeper relay.
- OpenBubbles' Google OAuth client credentials (desktop CardDAV sync now needs your own,
  via `--dart-define`).
- Play Store review prompt and upstream Discord link.
