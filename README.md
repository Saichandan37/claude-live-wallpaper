# Clawd Wallpaper

![All 20 Clawd reactions](claude_animation.png)

A moving Mac wallpaper: the little Claude Code alien on plain black, reacting to whatever turns up. Twenty matching Live Photos are included for iPhone.

- **[Play with it on Claude](https://claude.ai/artifact/Qc2wBnsaxFcQfFab8NaMJ6)**: pick any animation, in your browser
- **[Preview all 20 animations](https://saichandan37.github.io/claude-live-wallpaper/#animations)** on the website
- **[Download it for Mac and iPhone](https://saichandan37.github.io/claude-live-wallpaper/)**
- **[Code on GitHub](https://github.com/Saichandan37/claude-live-wallpaper)**

![Clawd reacting to a butterfly, a ball, a bug, a star, a UFO, rain, a ghost, a balloon, a coffee, a disco ball, a cat, a rocket, snow, bubbles, a flower, a present, fireworks, a skateboard, a birthday cake and the moon](docs/demo.gif)

| | | | |
|---|---|---|---|
| ![Butterfly](docs/butterfly.png) | ![Beach ball](docs/ball.png) | ![Bug](docs/bug.png) | ![Shooting star](docs/star.png) |
| ![UFO](docs/ufo.png) | ![Umbrella](docs/umbrella.png) | ![Ghost](docs/ghost.png) | ![Balloon](docs/balloon.png) |
| ![Coffee](docs/coffee.png) | ![Disco ball](docs/disco.png) | ![Cat](docs/cat.png) | ![Rocket](docs/rocket.png) |
| ![Snow](docs/snow.png) | ![Bubbles](docs/bubbles.png) | ![Flower](docs/flower.png) | ![Present](docs/present.png) |
| ![Fireworks](docs/fireworks.png) | ![Skateboard](docs/skateboard.png) | ![Birthday cake](docs/cake.png) | ![Moon](docs/moon.png) |


To build it yourself, you need macOS 14 or later and Apple's Command Line Tools (`xcode-select --install`). Xcode isn't needed.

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

iOS doesn't let apps set the wallpaper, so these are Live Photos that play for about 3 seconds when the phone wakes. There's one for each reaction.

1. In the Mac menu bar, click the alien and choose **Add iPhone Wallpapers to Photos…**.
2. Let iCloud Photos sync them, or AirDrop them from the Photos app.
3. On the iPhone: **Settings > Wallpaper > Add New Wallpaper > Live Photo**. Repeat for each reaction you want, then touch and hold the Lock Screen to swipe between them.

Some iOS versions show "Motion not available" for Live Photos made by software. These haven't been confirmed on a device yet.

## Code

- `docs/`: the website. `./ClawdWallpaper/build.sh --release` refreshes its downloads
- `ClawdWallpaper/Sources/Scene.swift`: the drawing and all 20 acts
- `ClawdWallpaper/Sources/main.swift`: the Mac app
- `ClawdWallpaper/Sources/LivePhoto.swift`: the iPhone export
- `ClawdAndroid/` and `ClawdWindows/`: the same wallpaper for Android and Windows, still being tested
- `pixel-alien-page/`: the page on Claude, with the same animations
- `THIRD-PARTY.md`: the license of the borrowed Live Photo data

Unofficial fan project, not affiliated with or endorsed by Anthropic. Claude and its mascot belong to Anthropic.
