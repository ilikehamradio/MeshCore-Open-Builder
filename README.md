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

### Feature patches

`patches/*.patch` are applied in name order after the nag strip
(`apply-patches.sh`). A patch upstream has already merged is skipped; one that
no longer applies fails the build. Leave generated
`lib/l10n/app_localizations*.dart` out of patches: `flutter pub get`
regenerates them from the patched `.arb` files. Make a patch from a commit with:

```sh
git format-patch -1 <commit> --stdout -- <source files> > patches/NNNN-name.patch
```
