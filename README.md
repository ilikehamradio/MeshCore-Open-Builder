# MeshCore Open Builder

<a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium://add/https://github.com/ilikehamradio/MeshCore-Open-Builder"><img src="docs/get-it-on-obtainium.png" height="60" alt="Get it on Obtainium"></a>

On Android, with [Obtainium](https://github.com/ImranR98/Obtainium/releases/latest) installed, tap the button. If you
have the official app, [uninstall it first](#android--obtainium).

Builds [MeshCore Open](https://github.com/zjs81/meshcore-open) from upstream
source with the promo nags stripped:

- "Get a node" shop/partner banner on the launch (connect) screen
- DNS-driven banner loader
- Network-map "contribute" opt-in prompt (upload defaults to off)

Holiday themes remain available under Themes, but are manual only. The stock
theme is the default; updates preserve your saved selection. Holiday message
animations are unchanged.

The builds also include an [in-app updater](#in-app-updates) from [`patches/`](patches/).

The channel message menu's **Message privately** and **Add to contacts** started
here and are part of MeshCore Open itself since BETA-99.0.6.

A GitHub Action polls upstream hourly and builds the newest upstream release
with our patches. Changes to the builder also trigger builds, even if upstream
has not released anything new. Each successful build gets a new release tag,
using `<upstream-version>.<CI-run-number>` (for example, `99.0.6.77`).
The APK's version name matches the release tag and its Android version code
is independently increasing (1,000,000 + CI run number), so Obtainium can see
downstream-only upgrades. The package name and signing key are unchanged.

The three platform artifacts and update feeds are verified and published
together; if a build fails, the previous release stays available and the next
hourly check retries the unpublished change.

| Platform | Asset | Updates |
|---|---|---|
| Linux x86_64 | `MeshcoreOpen-x86_64.AppImage` | In-app, or zsync / AppImageUpdate |
| Android arm64 | `MeshcoreOpen-<ver>-arm64-v8a.apk` | In-app, or [Obtainium](https://obtainium.imranr.dev) |
| Windows x64 | `MeshcoreOpen-<ver>-windows-x64-setup.exe` | In-app (see below) |

## Android + Obtainium

Tap the button at the top, or in Obtainium: **Add App** → `https://github.com/ilikehamradio/MeshCore-Open-Builder`.

The APK uses the official package `com.meshcore.meshcore_open` and label
"MeshCore Open", but is signed with a different key, so the official app must
be uninstalled first (Android refuses to replace an app signed by another key).
The radio keeps its own contacts/channels.

### Signing (maintainer, one-time)

```sh
./setup-signing.sh
```

Creates `~/.local/share/meshcore-open-builder/release.jks` and stores it as repo
secrets. **Back that directory up** — a different key means users must
uninstall and reinstall.

## Local builds

```sh
python3 -m unittest test_strip_nags test_release_version
./build-appimage.sh                     # needs flutter + linux desktop deps
ALLOW_DEBUG_SIGNING=1 ./build-apk.sh    # needs flutter + JDK 17 + Android SDK
```

## Windows

The installer (Inno Setup, [`installer/meshcore-open.iss`](installer/meshcore-open.iss))
installs per user under `%LOCALAPPDATA%\Programs\MeshCore Open`, so no admin
rights or UAC prompt. It isn't code-signed, so SmartScreen may warn the first
time (More info → Run anyway).

```sh
BUILD_ID=1 ./build-windows.sh   # Git Bash; needs flutter + VS C++ tools + Inno Setup 6
```

## In-app updates

All three builds carry a self-updater ([`patches/0002-builder-self-update.patch`](patches/0002-builder-self-update.patch)).
Each build compiles in the CI run number as its build ID, and each release has
one feed per platform (`windows-update.json`, `linux-update.json`,
`android-update.json`) naming the newest build, its file and SHA-256. Ten
seconds after launch and every 6 hours the app fetches its feed; when a newer
build exists it downloads and verifies it, then asks before installing:

| Platform | Install |
|---|---|
| Windows | **Install and restart**: the installer runs silently and relaunches the app |
| Linux AppImage | **Install and restart**: the running AppImage file is replaced in place and relaunched (its folder must be writable) |
| Android | **Install**: hands the APK to Android's installer, which asks you to confirm. The first time, Android asks you to allow installs from MeshCore Open |

**Later** skips that build until the next launch. Rebuilds of the same upstream
version count as updates. Local builds without `BUILD_ID` don't self-update.

### Feature patches

`patches/*.patch` are applied in name order after the nag strip
(`apply-patches.sh`); a `patches/<platform>/` folder can hold patches for one build only. A patch upstream has already merged is skipped; one that
no longer applies fails the build. Leave generated
`lib/l10n/app_localizations*.dart` out of patches: `flutter pub get`
regenerates them from the patched `.arb` files. Make a patch from a commit with:

```sh
git format-patch -1 <commit> --stdout -- <source files> > patches/NNNN-name.patch
```
