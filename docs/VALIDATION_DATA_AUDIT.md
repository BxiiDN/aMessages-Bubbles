# Audit: validation data, Tahoe provider, and native (Android/Windows/Linux) alternatives

Scope of the task: keep macOS Tahoe 26 as the target *if* a macOS component is unavoidable,
but **prioritise a provider that runs natively on Android / Windows / Linux with no macOS at
all** — without forging attestation, certificates, or device identity. This document is the
component-level audit requested: what exactly blocks it, which forks/alternatives were
checked, and what was concluded.

> **Ringkasan (Bahasa Indonesia).** Dari seluruh proses iMessage, **hanya satu komponen**
> yang butuh perangkat Apple: pembuatan *validation data* (header `X-Mme-Nas-Qualify` saat
> registrasi IDS). Semua yang lain — login Apple Account + 2FA, anisette, koneksi APNs,
> IDS lookup, enkripsi, kirim/terima — **sudah jalan native di Android**. Validation data
> dibuat oleh 3 fungsi tertutup (`nacInit`/`nacKeyEstablishment`/`nacSign`) di dalam biner
> Apple `identityservicesd`, dan butuh identitas hardware Apple asli sebagai masukan.
> **Tahoe (26) belum didukung provider mana pun**, dan dukungan macOS baru hanya untuk
> arm64 (Apple Silicon), sedangkan Hackintosh AMD Anda x86_64. Provider native di
> Android/Windows/Linux = metode emulasi pypush, yang **butuh biner Apple + identitas
> perangkat asli** dan **sudah diblokir Apple sejak Desember 2023**. Membuat validation
> data tanpa identitas hardware Apple berarti memalsukan/menembus validasi Apple — tidak
> dikerjakan. Rinciannya di bawah; tidak ada klaim berhasil palsu.

---

## 1. Which component actually blocks it (code-level)

The full iMessage flow was traced in `rustpush` (the protocol library this app links).
Only one step needs Apple hardware.

| Component | Where (code) | Needs Apple hardware? |
|---|---|---|
| Apple Account auth (SRP) + 2FA | `rustpush/src/auth.rs` | **No** — uses **anisette** headers from `omnisette::AnisetteClient` (a public anisette server, e.g. `ani.sidestore.io`). No validation data. |
| Anisette / device provisioning | `omnisette` | **No** — fetched from a public anisette server. |
| APNs / push connection | `rustpush` (APNs client) | **No** — plain TLS client, runs on Android. |
| IDS identity lookup, key publishing | `rustpush/src/ids/*` | **No** — runs on Android. |
| End-to-end encryption (NGM/pair-ec) | `rustpush` | **No** — runs on Android. |
| **IDS registration qualify** | `rustpush/src/auth.rs:386` → `generate_validation_data()`, used at `auth.rs:399` as header **`X-Mme-Nas-Qualify`** | **YES** — this is the only Apple-hardware-bound call. |

This is proven by the app's own relay architecture: in relay mode the Android device does
**everything** (auth, APNs, IDS, encryption) locally and fetches **only** the validation
data blob from the provider. So the entire "needs an Apple device" problem reduces to one
function: `generate_validation_data()`.

## 2. How validation data is produced, and why it is Apple-hardware-bound

`generate_validation_data()` has two real implementations in rustpush
(`src/macos.rs`, `src/relay.rs`); both ultimately run three private functions inside
Apple's `identityservicesd`: **`nacInit` → `nacKeyEstablishment` → `nacSign`**. Audit of
`mac-registration-provider` (`nac/nac.go`, `nac/offsets.go`) shows exactly how:

1. It `dlopen`s the macOS binary
   `/System/Library/PrivateFrameworks/IDS.framework/…/identityservicesd`.
2. It computes `sha256(identityservicesd)` and looks that hash up in a table
   (`nac/offsets.go`) to get four numbers per build: a reference symbol/address and the
   in-binary addresses of `nacInit`, `nacKeyEstablishment`, `nacSign`.
3. It calls those three functions. `nacInit` ingests the machine's **HardwareConfig**
   (serial number, board-id, ROM, MLB, model). `nacSign` returns the signed blob.

Two consequences:

* The routine only exists as **closed, obfuscated Apple machine code** inside an Apple
  Mach-O binary. There is no source and no open re-implementation.
* Its input is a **genuine Apple hardware identity**, and its output is validated
  server-side by Apple. Producing a server-accepted blob therefore requires either real
  Apple hardware, or **forging that hardware identity** — which is exactly what this
  project (and this task) forbids.

## 3. Why macOS Tahoe 26 is not supported — specifically

The offset table is keyed by the **exact sha256 of each macOS build's `identityservicesd`**.
Supporting a new macOS build means: obtain that build's binary, reverse-engineer the three
function offsets + a reference symbol, and add an entry. It is per-build reverse
engineering.

Audited the most actively maintained fork, **`lcd1232/mac-registration-provider`** (newer
than the archived `beeper/` upstream). Its full supported matrix (`README.md`,
`nac/offsets.go`):

* **Intel / x86_64:** 10.14.6 … up to **14.3** (Sonoma). Nothing newer.
* **Apple Silicon / arm64:** … 14.0–14.3, **15.7.4** (build 24G517), **27.0** (build 26A428).

Therefore:

1. **No macOS 26 (Tahoe) entry exists at all** — not for Intel, not for Apple Silicon.
   No one in the ecosystem has published Tahoe offsets.
2. Every entry newer than Sonoma (15.7.4, 27.0) is **arm64-only**. Per the fork's own
   release notes, on these newer releases Apple ships `identityservicesd` as **arm64e-only**,
   so there is no x86_64 binary to derive offsets from.

**For this project's hardware** (ASUS TUF, AMD Ryzen 7 6800H = x86_64; a Hackintosh runs
macOS in x86_64 mode, never arm64): the usable ceiling is the Intel column, i.e. **macOS
14.3**. macOS Tahoe on x86_64 is unsupported by every provider, and the arm64 path is
physically unavailable on an AMD CPU.

**Can the Tahoe offsets simply be "derived here"?** No. It requires (a) the exact Tahoe
x86_64 `identityservicesd` binary, (b) disassembly/RE to locate the three functions, and
(c) testing on a real Tahoe machine. None of that exists in this build environment, and
shipping guessed offsets and calling them working would be a false success — explicitly
disallowed. Even with the binary, Apple's move to arm64e-only IDS on new macOS means an
x86_64 Tahoe `identityservicesd` with the needed functions may not exist to target.

## 4. Native provider on Android / Windows / Linux — evaluated

The goal was a provider needing no macOS. Producing validation data off-macOS has only two
conceivable routes, both evaluated:

| Route | What it is | Verdict |
|---|---|---|
| **Emulate Apple's `identityservicesd`** (the original pypush method: Unicorn CPU emulator + a custom Mach-O loader running the Apple framework on Linux/Windows/Android) | Runs Apple's real `nac*` code off-macOS | Needs (a) Apple's **proprietary binary** redistributed, and (b) a **real Apple device's identifiers** as input (pypush shipped a `data.plist` taken from a real Mac). Apple **blocked this in December 2023** (the Beeper Mini shutdown). Fails "no forged/borrowed identity" and is non-functional. |
| **Clean-room re-implement the `nac` algorithm** | Reproduce the routine in open code | The routine is a deliberately obfuscated anti-tamper function whose output must validate against an Apple server-side secret tied to Apple hardware. Reproducing it to pass Apple's check = **defeating Apple's device-validation security check**. Forbidden by the task ("jangan memalsukan atestasi… identitas perangkat") and by this project's rules. Also no one has done it. |

Both native routes collapse to the same wall: validation data is, by design, a hardware
root-of-trust. There is no software-only way to mint a server-accepted blob without an
Apple hardware identity, and supplying one you don't own is forging/borrowing an identity.

Adjacent architectures were also checked and rejected against the stated constraints:

* **Third-party cloud registration** (Sunbird / Nothing Chats model): an Android app sends
  the Apple Account to a remote server that registers it against Apple's network as an
  "authorized hardware node." That is a relay on Apple hardware **and** hands the Apple
  Account to a third party — against the no-relay and no-credentials-to-third-parties rules.
* **Android/StrongBox hardware attestation as a substitute**: Apple only accepts its own
  validation-data format from Apple hardware; Android attestation is meaningless to Apple's
  IDS servers.
* **Beeper/OpenBubbles hosted**: paid relays on real Apple hardware — forbidden.

## 5. Conclusion (no false success)

* The only component blocking Android-native iMessage activation is
  `generate_validation_data()` (the `X-Mme-Nas-Qualify` qualify blob at IDS registration).
* That blob can only be produced by Apple's closed `nac*` code **over a genuine Apple
  hardware identity**, validated server-side by Apple.
* **macOS Tahoe 26** is supported by **no** provider, and all post-Sonoma support is
  arm64-only — unavailable on the x86_64 Hackintosh anyway.
* A **native Android/Windows/Linux provider** is not achievable without either Apple's
  proprietary binary **plus** a real device identity (blocked since Dec 2023), or forging
  the hardware identity / defeating Apple's validation — which this project does not do.

Nothing here is a dead end in the app itself: every non-activation feature already runs
natively on Android and stays free and open-source. What cannot be delivered, honestly, is
validation data without a genuine Apple device — and no false "it works" will be published.

### What would change this

A published, tested set of Tahoe **x86_64** `identityservicesd` offsets from the community
(then a Hackintosh-Tahoe provider becomes a *macOS-based optional path*, still subject to
the SMBIOS-identity caveat); an official Apple interoperability API; or a regulator-mandated
validation path. This document should be revisited if any appears.

*Audited 2026-12-08 against: rustpush (`auth.rs`, `macos.rs`, `relay.rs`); beeper and
lcd1232 `mac-registration-provider` (`nac/nac.go`, `nac/offsets.go`, README);
pypush/Beeper history; OpenBubbles docs. Sources listed in `RESEARCH_ANDROID_ONLY.md`.*
