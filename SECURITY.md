# Security policy

## Reporting a vulnerability

Please **do not** open a public issue for security problems. Use GitHub's private
vulnerability reporting: *Security → Report a vulnerability* on
https://github.com/BxiiDN/aMessages-Bubbles. Include affected version, device/Android
version, reproduction steps and impact. You should get an acknowledgement within 7 days.

Vulnerabilities in the iMessage/FaceTime protocol implementation should also be reported
upstream to [rustpush](https://github.com/OpenBubbles/rustpush), since aMessages Bubbles
uses it unmodified.

## Supported versions

Only the latest release receives fixes.

## Security model

* **End-to-end encryption is unchanged.** Message encryption, signing and sender
  verification are implemented by rustpush exactly as upstream; aMessages Bubbles does not
  modify that code.
* **Credentials stay on the device.** The Apple Account password is used for SRP sign-in
  with Apple only. Identity keys and session state are created on the device. The Rust
  `keystore` layer uses Android Keystore-backed keys on Android (upstream design).
* **No third parties receive credentials.** The relay/provider you host only answers
  validation-data requests. The anisette server only takes part in device provisioning.
* **No telemetry.** No analytics SDK, no crash reporter, no install-referrer, no
  developer webhook. Diagnostic exports are local files shared only if you choose to.
* **No paid or remote kill switch.** The app has no licence/subscription check and does
  not contact OpenBubbles' servers.
* **Relay transport.** The relay URL must be `https://`; plain `http://` is accepted only
  for private-network addresses (LAN, Tailscale/CGNAT, `.local`), because the relay code
  works like a bearer token.
* **Release signing.** Release APKs are signed with a key held only in GitHub Actions
  secrets / the maintainer's offline backup, never committed. SHA-256 checksums are
  published with every release.

## Known limitations / risks

* iMessage on non-Apple hardware is not sanctioned by Apple. Apple may block identities or
  registrations.
* Using another person's Mac shares that Mac's identity with your account. Only do this
  with their consent.
* The SideStore public anisette server is a third-party dependency for Apple sign-in.
* `telephony_plus` has no explicit upstream licence (see NOTICE).
* OSV-Scanner runs weekly and on lockfile changes (`.github/workflows/audit.yml`). 37 known
  advisories remain in Rust dependencies that need major-version upgrades inside rustpush
  (notably `zip` 2.x and the `reqwest` 0.11 / old `rustls` chain); details in
  FEATURE_MATRIX.md §7.
