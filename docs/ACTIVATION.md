# Activation guide

> **Ringkasan (Bahasa Indonesia)**
> Apple mewajibkan *validation data* dari perangkat Apple asli. aMessages Bubbles
> mengambilnya dari **Mac atau iPhone Anda sendiri** (atau milik orang lain dengan izin)
> melalui **relay yang Anda host sendiri**. Tidak ada langganan, tidak ada server
> berbayar, dan tidak ada pemalsuan identitas perangkat di dalam aplikasi.
> Kode "hardware info" OpenBubbles (OABS / `MBxxxx-…`) **tidak didukung** karena
> membutuhkan komponen closed-source OpenBubbles.

## Why a real Apple device is needed

iMessage registration (IDS) must include validation data produced by Apple's own code
running on an Apple device. aMessages Bubbles never generates or forges that data on the
phone. It asks a *registration provider* running on a real Mac or iPhone, through a relay
you control. See [SELF_HOSTING.md](SELF_HOSTING.md) for setting both up.

## Supported activation methods

| Method | Status in aMessages Bubbles | Notes |
|---|---|---|
| Your own Mac + self-hosted relay | **Supported** | Mac must run a supported macOS version (see SELF_HOSTING.md) and stay reachable for re-registrations. |
| Someone else's Mac, with their permission | **Supported** | Same as above; the owner runs the provider and gives you the code. Apple may limit identities shared by many accounts. |
| QR code | **Supported** for relay codes | QR may contain `XXXX-XXXX-XXXX-XXXX` or `amessages-relay://connect?host=…&code=…`. OpenBubbles "OABS" QR codes are rejected (see below). |
| iPhone provider | **Supported via relay** | Needs `phone-registration-provider` on a jailbroken iPhone. Required for phone-number registration. |
| Free self-hosted mode | **Supported** | This *is* the relay mode. Everything runs on hardware you control. |
| Mac does not need to stay on | **Not available** | Only possible with OpenBubbles' closed-source OpenAbsinthe; not part of this project. |
| Activation with no Apple device at all | **Not available** | Researched; no legitimate, Apple-supported method exists. Emulating Apple's validation code would bypass an Apple security check, which this project does not do. |
| OpenBubbles paid "Hosted" | **Removed** | aMessages Bubbles has no subscriptions and does not use OpenBubbles' servers. |
| OpenBubbles hardware-info codes (OABS, `MBxxxx-xxxx-xxxx-xxxx`, Mac-Hardware-Info) | **Not supported** | Using them requires the closed-source OpenAbsinthe library; the public stub panics. The app shows an explanation instead. |

## Step by step

1. Set up a relay and a provider ([SELF_HOSTING.md](SELF_HOSTING.md)).
2. Install aMessages Bubbles ([INSTALL.md](INSTALL.md)) and open it.
3. On **Activation**, tap **Change Relay URL** and enter your relay URL.
4. Enter or scan the provider's code. Wait for "Provider connected".
5. Check the device shown (model, serial, OS version) and tap **Use this Device**.
6. Sign in with your Apple Account and complete two-factor authentication.
7. (Optional) Register your phone number. Needs an iPhone provider.

## Your Apple Account

* Your Apple Account password is used only to sign in with Apple (SRP). It is not sent to
  the relay, the provider, or the aMessages Bubbles developers.
* A new device appears in your Apple Account device list. You can remove it at any time
  from appleid.apple.com or from another Apple device.
* Do not disable Apple security features (two-factor authentication, Advanced Data
  Protection, etc.) to make activation work. If something only works with security turned
  off, treat it as a bug and report it.

## Troubleshooting

| Symptom | Likely cause / fix |
|---|---|
| "Relay server needed" | Set the relay URL first. |
| "Invalid URL" | Use `https://…`; plain `http://` only for LAN/Tailscale addresses. |
| "Could not reach provider" / 404 | Provider not connected to the relay, or code mistyped. Restart the provider and copy the code again. |
| "Validation failed" | The provider is connected but could not produce data (unsupported macOS version is the most common cause). |
| Account shows *Deregistered* later | Provider was offline at re-registration time. Bring it back online and tap **Retry now** in Settings → Profile. |
| "Code not supported" | You entered an OpenBubbles hardware-info code. Use a relay code instead. |
