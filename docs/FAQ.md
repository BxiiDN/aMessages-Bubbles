# FAQ

## Is this an official Apple app?

No. aMessages Bubbles is an independent, open-source fork of OpenBubbles (itself based on
BlueBubbles). It is not affiliated with or endorsed by Apple, OpenBubbles or BlueBubbles.
iMessage, FaceTime and iCloud are trademarks of Apple Inc.

## Does it cost anything?

No. No subscription, no premium tier, no ads, no in-app purchases, no extra account.
The only infrastructure is what you run yourself (relay + provider), see
[SELF_HOSTING.md](SELF_HOSTING.md).

## Can Apple block this?

Possibly. iMessage on non-Apple hardware is not supported by Apple. Apple may change its
servers, rate-limit identities shared by many accounts, or disable registrations. Use at
your own risk and keep your Apple Account secured with two-factor authentication.

## What data does the app send, and where?

* To Apple: everything needed for iMessage/FaceTime/iCloud, just like an Apple device.
* To your relay/provider: requests for validation data, nothing else.
* To SideStore's public anisette server: device-provisioning handshakes needed for Apple
  sign-in (no password).
* Optional features you enable (link previews, GIF search, Find My map tiles,
  geocoding via OpenStreetMap) contact their respective services.
* Nothing is sent to the aMessages Bubbles developers. There is no analytics, crash
  reporting or telemetry. "Export logs" and "Report issue" only create a local file and
  open the Android share sheet.

## Verification failed

If a message shows **Verification failed**, Apple's identity system could not confirm
that the sender's keys belong to the handle that sent it. Possible causes: the sender
recently re-registered, the sender's device is not a real Apple device, or a transient
Apple-server issue. Treat such messages with caution, the same as you would on an iPhone.
aMessages Bubbles keeps upstream's sender-verification behaviour unchanged.

## Why don't OpenBubbles activation codes work?

They contain Mac hardware information that is turned into validation data by OpenBubbles'
closed-source "OpenAbsinthe" library. That library is not public, so aMessages Bubbles
uses the open relay method instead.

## Do I need root?

No.

## OpenPigeon games?

aMessages Bubbles keeps upstream's Madrid extension host, which is the interface the
separately installed OpenPigeon app binds to. OpenPigeon itself is source-available under
the PolyForm Shield license and is **not** bundled.
