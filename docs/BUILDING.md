# Building from source

Everything needed to build aMessages Bubbles is public source code. No proprietary
SDK or private repository is required.

## What gets built

| Part | Language | Source |
|---|---|---|
| App UI and logic | Dart / Flutter | this repository (`lib/`) |
| Android host code, services, FaceTime UI glue | Kotlin | this repository (`android/`) |
| Bridge crate `rust_lib_bluebubbles` | Rust (flutter_rust_bridge + uniffi) | this repository (`rust/`) |
| iMessage / FaceTime / iCloud protocol library | Rust | submodule `rustpush` (OpenBubbles, SSPL-1.0), pinned commit |
| Android SMS/MMS plugin | Kotlin/Dart | submodule `telephony_plus` (OpenBubbles), pinned commit |

`rustpush` pulls in its own submodules (apple-private-apis, OpenAbsinthe **stub**, forks of
rustls/quinn/rtc). The OpenAbsinthe stub has no implementation; aMessages Bubbles never
calls it because it activates only through a relay.

## Easiest: GitHub Actions

Every push to `main` runs `.github/workflows/build.yml`:

1. fetches the pinned submodules over HTTPS,
2. installs Flutter 3.24.0, Java 21, stable Rust with the Android targets, `protoc`,
3. runs `flutter analyze` on project code and `flutter test`,
4. builds `app-prod-release.apk` (universal: armeabi-v7a, arm64-v8a, x86_64) and the
   split arm64 APK,
5. verifies signatures with `apksigner`, checks the Rust library is present and writes
   `SHA256SUMS.txt`,
6. uploads them as a workflow artifact.

Pushing a tag `vX.Y.Z` additionally creates a **draft** GitHub Release with
`aMessages-Bubbles-vX.Y.Z-universal.apk`, `aMessages-Bubbles-vX.Y.Z-arm64.apk` and
`SHA256SUMS.txt`, but only when the release-signing secrets below are configured.

## Release signing (one-time setup)

The signing key is **never** stored in the repository. Add these repository secrets
(GitHub → Settings → Secrets and variables → Actions → *New repository secret*):

| Secret | Value |
|---|---|
| `AMB_KEYSTORE_BASE64` | the `.jks` keystore, base64-encoded (`base64 -w0 release.jks`) |
| `AMB_KEYSTORE_PASSWORD` | keystore password |
| `AMB_KEY_ALIAS` | key alias |
| `AMB_KEY_PASSWORD` | key password |

Create a keystore with:

```sh
keytool -genkeypair -v -keystore release.jks -storetype JKS -keyalg RSA -keysize 4096 \
  -validity 10000 -alias amessages -dname "CN=aMessages Bubbles"
```

Back up the keystore and passwords offline. Losing them means users cannot update
without uninstalling.

Without these secrets CI still builds, but signs with the debug key and the release job
refuses to publish.

## Local build

```sh
git clone --recurse-submodules https://github.com/BxiiDN/aMessages-Bubbles
# if rustpush's nested SSH submodule URLs fail:
git config --global url."https://github.com/".insteadOf "git@github.com:"
git submodule update --init --recursive

# FairPlay certificate slots (same as CI)
mkdir -p rustpush/certs/fairplay
for n in 4056631661436364584235346952193 4056631661436364584235346952194 \
         4056631661436364584235346952195 4056631661436364584235346952196 \
         4056631661436364584235346952197 4056631661436364584235346952198 \
         4056631661436364584235346952199 4056631661436364584235346952200 \
         4056631661436364584235346952201 4056631661436364584235346952208; do
  cp rustpush/certs/legacy-fairplay/fairplay.pem rustpush/certs/fairplay/$n.pem
  cp rustpush/certs/legacy-fairplay/fairplay.crt rustpush/certs/fairplay/$n.crt
done

flutter pub get
flutter test
flutter build apk --release --flavor prod
```

Requirements: Flutter 3.24.0, Android SDK 36 + NDK, Java 21, Rust (stable) with
`aarch64-linux-android`, `armv7-linux-androideabi`, `x86_64-linux-android`, and `protoc`.

For local release signing create `android/key.properties` (git-ignored):

```
storeFile=/absolute/path/release.jks
storePassword=...
keyAlias=amessages
keyPassword=...
```

## Reproducibility

* Dart dependencies are pinned by `pubspec.lock`, Rust dependencies by `rust/Cargo.lock`
  (including git dependencies by commit), upstream code by submodule commit.
* Flutter and Java versions are pinned in the workflow; the Rust toolchain version used
  is printed in the CI log of every build.
* The Google "dependency metadata" block is disabled so APK contents depend only on
  source.
* Bit-for-bit identical APKs additionally require the same Rust toolchain and NDK
  versions; this has not been verified yet (see FEATURE_MATRIX.md).

## Desktop (Windows / Linux)

Upstream contains Flutter desktop runners and rustpush is portable, so desktop builds are
architecturally possible. They are not built or tested by this project yet. The Google
CardDAV contact sync on desktop needs your own OAuth client:
`--dart-define=AMB_GOOGLE_CLIENT_ID=... --dart-define=AMB_GOOGLE_CLIENT_SECRET=...`.
