<div align="center">

<img src="assets/icon.png" width="140" alt="ScrollSplit icon">

# ScrollSplit

**Natural scrolling on the trackpad, classic scrolling on the mouse.**

</div>

macOS has one "Natural scrolling" switch shared by mouse and trackpad: change one, and the other changes too.
ScrollSplit is a tiny menu bar app that reverses the mouse wheel only, and leaves the trackpad alone.

## Install

1. Download [`ScrollSplit.dmg`](https://github.com/AndreaPolazzo/ScrollSplit/releases/latest/download/ScrollSplit.dmg), open it and drag **ScrollSplit** onto **Applications**
2. Launch it. The app isn't notarized by Apple, so macOS blocks it: go to **System Settings → Privacy & Security** and click **Open Anyway**
3. Grant the **Accessibility** permission when asked (needed to modify scroll events)
4. Keep **Natural scrolling** turned on in System Settings

Prefer the bare app? Every [release](https://github.com/AndreaPolazzo/ScrollSplit/releases/latest) also includes `ScrollSplit.zip`.

Requires macOS 13 or later, Apple Silicon or Intel.

## Good to know

- **Magic Mouse**: not supported. ScrollSplit works with mice that have a real wheel.
- **Privacy**: it only sees scrolling. It doesn't read what you type and never goes online.
- **Battery**: when you're not scrolling, it does nothing.
- **Updates**: you shouldn't have to grant the permission again.

## Build from source

```bash
xcode-select --install
git clone https://github.com/AndreaPolazzo/ScrollSplit.git
cd ScrollSplit
./build.sh
```

Local builds are ad-hoc signed, so the Accessibility permission must be granted again after each build.

## License

[MIT](LICENSE)
