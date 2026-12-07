# Research: can aMessages Bubbles activate iMessage on Android alone?

**Question asked:** make iMessage work from Android with **no Apple device at all** —
no Mac (physical or virtual), no Hackintosh, no jailbroken iPhone, no TrollStore, no
extra Apple hardware, no Mac/iPhone relay, no OpenBubbles Hosted — while still
respecting Apple's server-side security validation and **not** forging device
identities or using someone else's device identifiers without permission.

**Finding (2026-12-08): not achievable within those constraints.** This document records
exactly why, what was audited, every alternative that was evaluated, and what remains
legitimately possible. It is written so the research is preserved and can be revisited if
the landscape changes.

> **Ringkasan (Bahasa Indonesia).** iMessage di Android **tidak bisa** diaktifkan tanpa
> perangkat Apple apa pun dengan cara yang sah. Saat registrasi, Apple mewajibkan
> *validation data*: blob yang **hanya bisa dibuat oleh perangkat Apple asli** dan hanya
> berlaku 15 menit. Satu-satunya cara "tanpa perangkat Apple" yang pernah ada adalah
> **memalsukan identitas perangkat Apple** (memakai serial Mac asli milik orang lain +
> menjalankan biner rahasia Apple di emulator) — dan Apple sudah **memblokir** cara itu
> sejak Desember 2023. Cara itu juga melanggar aturan proyek Anda sendiri (dilarang
> memakai identitas perangkat orang lain / sertifikat palsu) dan tidak saya kerjakan.
> Semua fitur komunikasi yang sudah dibuat tetap utuh; yang tidak tersedia hanyalah
> aktivasi tanpa perangkat Apple. Rinciannya di bawah.

---

## 1. The one hard requirement: validation data

iMessage sign-in has two separate steps. Apple Account authentication (SRP + 2FA) and
the push/APNs connection can both be done from any platform — that part is "just"
re-implemented crypto and is what rustpush/pypush already do on Android. The wall is the
third step: **IDS registration**, where Apple requires a binary blob called
**validation data**.

Primary sources:

* OpenBubbles (the upstream this app is forked from) states plainly that during
  activation your machine's hardware identifiers (serial number, board ID, model) are
  sent to Apple, and that **"Apple hardware is REQUIRED to use OpenBubbles in any way,
  shape or form"** — see openbubbles.github.io/docs/info and .../Setup/machardware.
* OpenBubbles' own write-up of their Hosted product: the validation data **"must be
  generated with a genuine iDevice, and is only valid for 15 minutes,"** and Apple forces
  periodic re-registration, each time needing fresh validation data
  (openbubbles.app/blog/openbubbles_hosted.html).
* The pypush author's technical write-up describes validation data as Apple's mechanism
  to guarantee that **non-Apple-built devices cannot use iMessage**, generated from the
  device's serial number, model and disk UUID.

So validation data is, by design, a hardware-attestation step. It is not an oversight or
a bug to be "fixed" in the client — it is the security check the request itself asked to
respect.

## 2. What the code actually does (audit of this repo)

The protocol library is `rustpush` (git submodule, pinned, unmodified). The relevant
trait is `OSConfig::generate_validation_data()` (`rustpush/src/lib.rs`). It has exactly
**two** real implementations, and no third is possible without an Apple device:

| Impl | File | How it gets validation data | Needs an Apple device? |
|---|---|---|---|
| `MacOSConfig` | `rustpush/src/macos.rs` | Runs Apple's obfuscated validation routine (`open_absinthe::nac::ValidationCtx`) over a real Mac's `HardwareConfig` (serial, board-id, ROM, MLB…). | **Yes** — needs genuine Mac hardware identity, and the closed-source OpenAbsinthe to run Apple's routine. |
| `RelayConfig` | `rustpush/src/relay.rs` | Asks a registration provider over a relay for the blob. | **Yes** — the provider is a real Mac/iPhone. |

Two further facts from the audit:

* In the **open-source** build, `open_absinthe` resolves to **`OpenAbsinthe-Stub`** (the
  public submodule), which has no implementation. So even the `macos.rs` path does not
  function from public source — only the relay path does, and that needs an Apple device
  anyway. This is why aMessages Bubbles v1.0.0 activates only through a self-hosted relay.
* `generate_validation_data()` in `macos.rs` feeds `self.inner` (the `HardwareConfig`)
  into `ValidationCtx`. There is nothing an Android device can put there that Apple's
  servers will accept, because the value is cryptographically tied to Apple-fused hardware
  (see §4).

**Conclusion of the audit:** the dependency on an Apple device is not in the UI or in some
removable add-on — it is the `generate_validation_data` step at the core of IDS
registration. Removing the paywall/hosted/relay UI (already done) does not remove it.

## 3. Every "no Apple device" alternative evaluated

Each row is measured against the stated constraints: no Apple device/VM/Hackintosh/
jailbreak/relay, legitimate, and no forged or borrowed device identity.

| Approach | How it would work | Why it fails the constraints |
|---|---|---|
| **Emulate Apple's validation binaries on Android** (the original pypush method: Unicorn CPU emulator + MachO loader running `IMDAppleServices` routines) | Run Apple's obfuscated `nac*` code on-device | (a) Requires **distributing Apple's proprietary binaries**; (b) still needs a **real Apple device's serial/identifiers** baked in — pypush shipped a `data.plist` taken "from a real Mac device"; (c) **Apple blocked this in Dec 2023** (the Beeper Mini shutdown). Violates "no forged identity / no other device's identity without permission" and Apple's validation. Not implemented. |
| **Bundle or crowd-source real Mac serials** | Ship `data.plist` with a genuine Mac identity, or share one between users | Explicitly forbidden by the project rules (using another device's identity without permission). Also gets the identity banned quickly when shared. |
| **Run macOS in a VM / Hackintosh on the device** | Generate validation data locally in a macOS guest | Forbidden by the request ("no Mac physical or virtual, no Hackintosh"). Also needs Apple's binaries and a genuine hardware identity the VM cannot provide. |
| **Third-party cloud registration (Sunbird / Nothing Chats model)** | Android app sends your Apple ID to a remote server that registers you against Apple's network as an "authorized hardware node" | This **is** a relay on Apple hardware (forbidden: "no Mac/iPhone relay"), and it means handing your Apple Account to a third party — flagged repeatedly as a security/privacy disaster and contrary to this project's no-credentials-to-third-parties rule. |
| **App Attest / DeviceCheck style attestation from Android** | Produce Apple's hardware attestation ourselves | Apple's attestation is derived from the **Secure Enclave**, "a snapshot of the hardware properties of the device from boot… It cannot be modified." An Android SoC has no Apple Secure Enclave, so it cannot produce a value Apple will accept. |
| **Ask Apple for legitimate access** | Official API | Apple has chosen since 2013 not to offer iMessage on Android and provides no such API. |

There is no remaining path that is simultaneously (1) Android-only, (2) legitimate, and
(3) free of a forged or borrowed Apple identity. The three constraints are mutually
exclusive with how Apple designed IDS.

## 4. Why this is structural, not a temporary gap

Validation data is a hardware root-of-trust check. Apple's newer attestation (App Attest)
makes the same point explicit: the attestation is derived from the Secure Enclave and
**cannot be modified**, and iOS 26 further closed the physical jailbreak avenues that used
to let people run a provider on cheap old iPhones. The direction of travel is toward
*more* hardware binding, not less. A client-side "fix" cannot manufacture an Apple
hardware root of trust that does not exist on the device. Any future change here would
have to come from Apple (an official API or a regulatory interoperability mandate), not
from this app.

> **Follow-up (2026-12-08):** a component-level audit of the provider/`nac` mechanism, the Tahoe gap, and native Android/Windows/Linux alternatives is in [VALIDATION_DATA_AUDIT.md](VALIDATION_DATA_AUDIT.md).

## 5. What this means for aMessages Bubbles

Nothing already built is removed. Everything that does **not** depend on
`generate_validation_data` stays exactly as developed:

* Apple Account authentication and 2FA, APNs/push connection, end-to-end encryption,
  message send/receive, sync, FaceTime, tapbacks, edit/unsend, group chats, media, etc.
  (all implemented in rustpush; status tracked in `FEATURE_MATRIX.md`).
* The app remains free, open-source, no-subscription, no-ads, no-telemetry, no-root.

What is **not** available, and will be stated honestly in the app and README, is
activation with **no Apple device at all**. Per the project's own rules and this
research, aMessages Bubbles will **not**:

* forge an Apple device identity or bundle/borrow a real device's identifiers,
* ship or emulate Apple's proprietary validation binaries,
* route the user's Apple Account through a third-party cloud registration server.

### Legitimate activation paths that remain

These need an Apple device **once per re-registration**, not permanently in the user's
hand:

1. **A genuine Mac on macOS ≤ 14.3** (own, or someone else's with permission) running a
   registration provider, connected to the user's own self-hosted relay. Documented in
   `docs/SELF_HOSTING.md`.
2. **A genuine iPhone** running a provider (needs a jailbroken iOS version; iOS 26.2.1 is
   not currently jailbreakable — only Dopamine 3.0 on A12/A13 at iOS 26.0–26.0.1).
3. **Any spare/old Apple device** kept online as the provider. For e-mail-handle iMessage
   it needs no SIM.

### If the landscape changes

Re-open this research if any of these happen: Apple ships an official interoperability
API; a regulator mandates iMessage interoperability with a sanctioned validation path; or
a genuinely license-clean, non-forging on-device validation method appears. Until then,
the honest status is: **Android-only activation is not possible without faking an Apple
device, which this project does not do.**

---

*Sources consulted: OpenBubbles docs and Hosted blog; Beeper blog and 2023–2024 press
coverage of the Beeper Mini shutdown; the pypush project and its author's technical
write-up; Apple WWDC/App Attest and platform-security documentation; 2026 coverage of
Sunbird/Nothing Chats and of iOS 26 jailbreak status. Recorded 2026-12-08.*
