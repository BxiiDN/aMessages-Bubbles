# Device test plan (v1.0.0)

These are the tests that still need a real device and a real Apple Account before
`v1.0.0` can be published as a final release. Record each result in
[FEATURE_MATRIX.md](../FEATURE_MATRIX.md) with device, Android/OS version, date and a
short note or screenshot.

> **Bahasa Indonesia:** Daftar uji di bawah ini dilakukan di perangkat sungguhan
> (prioritas Xiaomi Pad 6, HyperOS). Tandai PASS/FAIL/PARTIAL di FEATURE_MATRIX.md
> beserta tanggal dan catatan singkat.

## Release criteria

`v1.0.0` may leave draft state only when all **R** items below are PASS on at least one
device, and none of them is FAIL on the priority device (Xiaomi Pad 6).

## Prerequisites

* Relay + provider running (docs/SELF_HOSTING.md).
* A test Apple Account (preferably not your main one) with 2FA.
* A second Apple device or a friend's iPhone to exchange messages with.

## Checklist

| # | R | Test | Expected |
|---|---|---|---|
| 1 | R | Install arm64 APK; check `sha256sum` matches SHA256SUMS.txt | Installs without root; hash matches |
| 2 | R | Activation: set relay URL, enter provider code | "Provider connected", device shown |
| 3 | R | Sign in with Apple Account + 2FA | Reaches chat list; new device visible in Apple Account |
| 4 | R | Send iMessage to an iPhone (e-mail handle) | Blue bubble, *Delivered* shown |
| 5 | R | Receive iMessage with app in background / screen off | Notification within seconds |
| 6 | R | Quick reply from notification | Reply delivered |
| 7 | R | Send & receive photo, video, voice message | Media opens on both sides |
| 8 | R | Group chat: create, send, receive | All members receive |
| 9 |   | Tapback, edit, unsend, reply thread, effect | Visible on iPhone |
| 10 |   | Typing indicator, read receipt | Visible both ways |
| 11 |   | FaceTime audio call in/out | Two-way audio |
| 12 |   | FaceTime video call in/out | Two-way video |
| 13 |   | Phone-number registration (iPhone provider only) | Number becomes iMessage handle |
| 14 |   | SMS/MMS forwarding | SMS sent/received via device SIM |
| 15 |   | Scheduled message, search, pin/mute/archive | Works as labelled |
| 16 |   | iCloud message sync, contacts sync | History/contacts appear |
| 17 |   | Find My, Shared Albums, OpenPigeon (installed separately) | Open and function |
| 18 | R | Turn provider off, wait for re-registration, turn back on, *Retry now* | Recovers without reinstall |
| 19 | R | Airplane mode 5 min, then back online | Queued messages delivered, no crash |
| 20 |   | Light / dark / OLED theme, tablet landscape split view | Layout correct on Pad 6 |
| 21 | R | 24 h idle: battery usage in Android settings | No abnormal drain; note % |
| 22 |   | RAM in Developer options → Memory | Note average |
| 23 | R | No crash/ANR dialogs during the session | None |
