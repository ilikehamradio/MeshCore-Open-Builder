# MeshCore Open Builder

Builds [MeshCore Open](https://github.com/zjs81/meshcore-open) from upstream
source with the promo nags stripped:

- "Get a node" shop/partner banner on the launch (connect) screen
- DNS-driven banner loader
- Network-map "contribute" opt-in prompt (upload defaults to off)

A GitHub Action polls upstream hourly and publishes a release per upstream tag:

| Platform | Asset | Updates |
|---|---|---|
| Linux x86_64 | `MeshcoreOpen-x86_64.AppImage` | zsync / AppImageUpdate |
| Android arm64 | `MeshcoreOpen-<ver>-arm64-v8a.apk` | [Obtainium](https://obtainium.imranr.dev) |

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
