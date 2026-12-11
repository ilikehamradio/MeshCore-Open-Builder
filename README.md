# MeshCore Open Builder

Builds [MeshCore Open](https://github.com/zjs81/meshcore-open) from upstream
source with the promo nags stripped:

- "Get a node" shop/partner banner on the launch (connect) screen
- DNS-driven banner loader
- Network-map "contribute" opt-in prompt (upload defaults to off)

and with extra features from [`patches/`](patches/):

- Channel message menu (long-press / right-click): **Message privately** opens a
  DM with the sender, adding them to contacts first if they're only known from
  an advert; **Add to contacts** saves the sender and, when the radio's contact
  list is full, offers to replace one (least recently active first, favorites
  excluded, chat history kept). Proposed upstream as
  [zjs81/meshcore-open#794](https://github.com/zjs81/meshcore-open/pull/794).

A GitHub Action polls upstream hourly and publishes a release per upstream tag.
Pushing a change to `patches/` or the build scripts rebuilds the current tag.

| Platform | Asset | Updates |
|---|---|---|
| Linux x86_64 | `MeshcoreOpen-x86_64.AppImage` | zsync / AppImageUpdate |
| Android arm64 | `MeshcoreOpen-<ver>-arm64-v8a.apk` | [Obtainium](https://obtainium.imranr.dev) |
| Windows x64 | `MeshcoreOpen-<ver>-windows-x64-setup.exe` | Built-in: the app checks `windows-update.json` on the latest release |

## Android + Obtainium

In Obtainium: **Add App** → `https://github.com/ilikehamradio/MeshCore-Open-Builder`.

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
python3 test_strip_nags.py
./build-appimage.sh                     # needs flutter + linux desktop deps
ALLOW_DEBUG_SIGNING=1 ./build-apk.sh    # needs flutter + JDK 17 + Android SDK
```

## Windows

The installer (Inno Setup, [`installer/meshcore-open.iss`](installer/meshcore-open.iss))
installs per user under `%LOCALAPPDATA%\Programs\MeshCore Open`, so no admin
rights or UAC prompt. It isn't code-signed, so SmartScreen may warn the first
time (More info → Run anyway).

Windows builds carry a self-updater ([`patches/windows/`](patches/windows/)).
Each build compiles in the CI run number as its build ID; the release's
`windows-update.json` names the newest build, its installer and SHA-256. Ten
seconds after launch and every 6 hours, the app fetches that file. When a newer
build exists it downloads and verifies the installer, then asks to
**Install and restart**: the app exits, the installer runs silently and
relaunches it. **Later** skips that build until the next launch. Rebuilds of
the same upstream version count as updates.

```sh
BUILD_ID=1 ./build-windows.sh   # Git Bash; needs flutter + VS C++ tools + Inno Setup 6
```

### Feature patches

`patches/*.patch` are applied in name order after the nag strip
(`apply-patches.sh`); `patches/windows/*.patch` only to the Windows build. A patch upstream has already merged is skipped; one that
no longer applies fails the build. Leave generated
`lib/l10n/app_localizations*.dart` out of patches: `flutter pub get`
regenerates them from the patched `.arb` files. Make a patch from a commit with:

```sh
git format-patch -1 <commit> --stdout -- <source files> > patches/NNNN-name.patch
```
