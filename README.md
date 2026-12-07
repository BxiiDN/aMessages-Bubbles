<p align="center">
  <img src="assets/icon/icon.png" width="128" alt="aMessages Bubbles logo">
</p>

<h1 align="center">aMessages Bubbles</h1>

<p align="center">
Free, open-source iMessage client for Android.<br>
No subscription · no premium tier · no ads · no trackers · no extra account · no root.
</p>

---

aMessages Bubbles is a community fork of [OpenBubbles](https://github.com/OpenBubbles/openbubbles-app)
(itself based on [BlueBubbles](https://github.com/BlueBubblesApp/bluebubbles-app)). It talks
to Apple's servers directly through the [rustpush](https://github.com/OpenBubbles/rustpush)
protocol library and gets the Apple-device validation it needs from **your own** Mac or
iPhone through a relay **you** host.

> **Bahasa Indonesia** – aMessages Bubbles adalah aplikasi iMessage untuk Android yang
> sepenuhnya gratis: tanpa langganan, tanpa VIP/premium, tanpa iklan, tanpa pelacak, tanpa
> akun tambahan, tanpa root. Aktivasi memakai Mac/iPhone Anda sendiri (atau milik orang lain
> dengan izin) melalui relay yang Anda host sendiri. Lihat
> [docs/ACTIVATION.md](docs/ACTIVATION.md) dan [docs/SELF_HOSTING.md](docs/SELF_HOSTING.md).

## Status

**v1.0.0 is a release candidate.** It builds from public source in CI, but the
end-to-end features (activation, sending/receiving iMessage, FaceTime, …) have **not yet
been verified on a real device with a real Apple Account**. See
[FEATURE_MATRIX.md](FEATURE_MATRIX.md) for exactly what has and has not been tested.

## What changed compared to OpenBubbles

| Removed | Why |
|---|---|
| Google Play Billing, paid "Hosted" devices, waitlist/tickets, refunds | No paywall, no dependency on OpenBubbles' paid servers |
| Mixpanel analytics, Play Install Referrer | No telemetry or trackers |
| Discord-webhook log upload | Logs are exported locally through the share sheet only |
| Bundled App-Review test identity and review bypass | No fake/test identity in production builds |
| OpenBubbles' Google OAuth client and Beeper access token | Not ours to reuse |
| Uploading device codes to `hw.openbubbles.app` | No third-party server for codes |

| Added / changed | |
|---|---|
| Self-hosted relay activation for **all** providers (Mac and iPhone) | Works from public source; validation data is fetched live from your device |
| Relay URL + optional token stored on-device, URL validation | Plain `http://` only for LAN/Tailscale |
| `amessages-relay://` QR/link format | Scan a code from your own relay setup |
| New name, application ID `io.github.bxiidn.amessagesbubbles`, original logo | Installs side by side with OpenBubbles |
| CI that builds signed universal + arm64 APKs with checksums | Reproducible-oriented, pinned sources |

## Activation in one picture

```
Android (aMessages Bubbles) ──HTTPS──► your relay ◄──WSS── your Mac / iPhone (provider)
          │
          └──────────── iMessage, end-to-end encrypted ───────────► Apple
```

> **Can it work with no Apple device at all?** No — not without faking an Apple device,
> which this project will not do. iMessage registration requires Apple-hardware *validation
> data*; the full technical reasoning and every alternative evaluated are in
> [docs/RESEARCH_ANDROID_ONLY.md](docs/RESEARCH_ANDROID_ONLY.md).

Requirements and limits (honest version):

* A real Apple device you control or may use **with permission**, running a registration
  provider. Supported macOS versions are limited by the provider (see SELF_HOSTING.md).
* The provider must be reachable whenever the phone re-registers with Apple.
* Activation with **no** Apple device, or with the Mac permanently off, is **not** offered:
  the only known way needs closed-source code or bypassing Apple's device validation.
* Phone-number registration needs an iPhone provider; otherwise iMessage works with your
  Apple Account e-mail.

## Documentation

* [Installation](docs/INSTALL.md)
* [Activation](docs/ACTIVATION.md)
* [Self-hosting the relay and provider](docs/SELF_HOSTING.md)
* [Building from source & release signing](docs/BUILDING.md)
* [FAQ](docs/FAQ.md)
* [Feature matrix & test results](FEATURE_MATRIX.md)
* [Security policy](SECURITY.md) · [Changelog](CHANGELOG.md)

## Licenses

* App code (this repository): **Apache-2.0**, see [LICENSE](LICENSE).
* `rustpush` (submodule, linked into the APK): **SSPL-1.0** by the rustpush developers.
  Its extra permissions are granted to OpenBubbles only and do not extend to this fork, so
  APKs of aMessages Bubbles are distributed under SSPL's terms for that component, with
  complete corresponding source in this repository and its pinned submodules.
* Full third-party attribution: [NOTICE](NOTICE).

SSPL is not an OSI-approved open-source license. All source code is public and the app is
free of charge, but strictly speaking the combined APK is "source-available + copyleft"
rather than OSI open source.

## Disclaimer

Not affiliated with, authorized or endorsed by Apple Inc., OpenBubbles or BlueBubbles.
iMessage, FaceTime, iCloud and Apple are trademarks of Apple Inc. Apple does not support
iMessage on non-Apple devices and may restrict it at any time.
