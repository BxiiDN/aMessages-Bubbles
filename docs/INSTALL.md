# Installation

> **Bahasa Indonesia:** Unduh APK dari halaman GitHub Releases, cocokkan SHA-256-nya
> dengan `SHA256SUMS.txt`, izinkan "Instal aplikasi tak dikenal" untuk browser/file
> manager Anda, lalu buka APK-nya. Tidak perlu root. Untuk Xiaomi Pad 6 (Snapdragon 870)
> pilih APK **arm64**.

## Requirements

* Android 8.0 (API 26) or newer. Built against API 36; runs on newer Android versions
  through Android's compatibility layer.
* No root.
* An Apple Account and access to a registration provider (see [ACTIVATION.md](ACTIVATION.md)).

## Which APK?

| File | For |
|---|---|
| `aMessages-Bubbles-v1.0.0-arm64.apk` | Almost all phones and tablets from the last ~8 years (ARM64), including Xiaomi Pad 6. Smaller download. |
| `aMessages-Bubbles-v1.0.0-universal.apk` | Contains ARM64, ARM32 and x86_64 native code. Use for old 32-bit devices, emulators and Chromebooks. |

Stay with the variant you installed first: the arm64 APK has a higher internal version
code than the universal APK, so switching from arm64 to universal requires uninstalling.

## Verify the download

```sh
sha256sum -c SHA256SUMS.txt
```

On Android you can compare the hash shown by a file manager (e.g. "Properties" →
"SHA-256") with the line in `SHA256SUMS.txt`.

The release APKs are signed with the project's release key. If you previously installed a
test build signed with a different key, uninstall it first (Android refuses updates with a
different signature).

## Install

1. Open the APK from your browser's downloads or a file manager.
2. Allow "Install unknown apps" for that app when Android asks.
3. Open **aMessages Bubbles** and follow the setup.

### OEM-specific notes

Messaging apps need to run in the background to receive iMessages in real time.

* **HyperOS / MIUI (Xiaomi, incl. Pad 6):** Settings → Apps → aMessages Bubbles →
  Battery saver → *No restrictions*; enable **Autostart**; lock the app in Recents.
* **One UI (Samsung):** Settings → Battery → Background usage limits → add the app to
  *Never sleeping apps*.
* **ColorOS / OxygenOS:** Settings → Battery → App battery management → allow background
  activity and auto-launch.
* **Stock Android:** accept the battery-optimisation prompt during setup.

These steps keep notifications working; they do not disable any Apple or Android security
feature.

## Build from source

See [BUILDING.md](BUILDING.md).
