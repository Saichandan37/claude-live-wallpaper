# Clawd Wallpaper

A moving Mac wallpaper: the little Claude Code alien on plain black, reacting to whatever turns up. A matching Live Photo is included for iPhone.

![Clawd reacting to a butterfly, a ball, a bug, a star, a UFO and rain](docs/demo.gif)

| | | |
|---|---|---|
| ![Butterfly](docs/butterfly.png) | ![Beach ball](docs/ball.png) | ![Bug](docs/bug.png) |
| ![Shooting star](docs/star.png) | ![UFO](docs/ufo.png) | ![Umbrella](docs/umbrella.png) |

## Mac

Needs macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`). Xcode isn't needed.

```bash
./ClawdWallpaper/build.sh
```

```bash
open "ClawdWallpaper/Clawd Wallpaper.app"
```

The wallpaper sits behind your desktop icons on every display. The alien in the menu bar pauses it, opens it at login, adds the iPhone version to Photos, or quits. Between acts, Clawd watches your pointer.

It stops drawing when windows cover it. It has no sound and records nothing. The only permission it asks for is adding to Photos, and only when you choose that menu item.

## iPhone

<img src="docs/iphone.png" width="220" alt="Clawd holding up a star">

iOS doesn't let apps set the wallpaper, so this is a Live Photo that plays when the phone wakes.

1. In the Mac menu bar, click the alien and choose **Add iPhone Wallpaper to Photos…**.
2. Let iCloud Photos sync it, or AirDrop it from the Photos app.
3. On the iPhone: **Settings > Wallpaper > Add New Wallpaper > Live Photo**.

Some iOS versions show "Motion not available" for Live Photos made by software. This one hasn't been confirmed on a device yet.

## Code

- `ClawdWallpaper/Sources/Scene.swift`: the drawing and all six acts
- `ClawdWallpaper/Sources/main.swift`: the Mac app
- `ClawdWallpaper/Sources/LivePhoto.swift`: the iPhone export

Unofficial fan project, not affiliated with or endorsed by Anthropic. Claude and its mascot belong to Anthropic.
