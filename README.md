# JingleBell

**Bring the magic of Christmas to your desktop.**

JingleBell is a lightweight, 100% native macOS Swift / SwiftUI / AppKit + Core Animation Christmas desktop decoration utility.

## Features

- **Desktop Snowfall & Accumulation**: Full-screen multi-depth snowfall with wind drift, flutter, and realistic snow accumulation that settles onto the macOS Dock top edge and desktop bottom edges until melted gradually or cleared. Supports adjustable intensity, speed, max drift depth, low-power mode, and multi-display setups.
- **Christmas Animals**: Original procedural vector winter companions (**Reindeer**, **Snow Rabbit**, **Arctic Fox**, **Penguin**, **Polar Bear**) strolling and hopping along the bottom of your screen without blocking clicks or windows.
- **Animated Christmas Tree**: 3 procedural designs (`Classic Evergreen`, `Frosted Alpine Pine`, `Golden Royal Spruce`), 3 sizes, glowing top star, twinkling ornaments, optional gift boxes, and drag-to-reposition support.
- **Santa Hat Overlays**: Click-through floating festive Santa hats along the Dock top edge + dynamic Santa hat on JingleBell's own Dock icon.
- **Christmas Countdown**: Live local-timezone countdown (`Days · Hours · Minutes · Seconds`) to December 25 in both the Menu Bar and a draggable desktop widget.
- **Weather Effects**: Light Snow, Heavy Snow, Gentle Rain, Winter Wind, Ambient Sparkles, and explicit Mixed Snow & Rain (rain and snow never overlap unless Mixed is chosen).
- **Christmas Sound Effects**: 4 synthesized offline `.wav` audio assets (`Gentle Christmas Bells`, `Winter Wind Ambience`, `Snow Footsteps`, `Festive Notification Chime`) — **all muted/disabled by default** so audio never plays unexpectedly.
- **Menu Bar Integration**: Persistent `MenuBarExtra` with quick toggles, countdown readout, and background operation when the main window is closed.

## Build & Run

Requires macOS 13.0+ and Xcode / Swift 6.

```bash
# Run automated tests
swift test --disable-sandbox

# Build & sign JingleBell.app
./scripts/build-app.sh
open build/JingleBell.app
```

## Architecture

```
JingleBell/
  Package.swift
  Resources/Info.plist
  Sources/
    JingleBellCore/       # Models, CountdownCalculator, SettingsStore, DisplayManager, SoundEngine, AnimationEngine, JingleBellController
    JingleBell/
      App/                # JingleBellApp, Sidebar navigation
      Core/               # OverlayWindow, OverlayManager
      Overlays/           # Snowfall, Animals, ChristmasTree, SantaHats, Countdown, Weather
      Features/           # Dashboard, Sections, Sounds, Settings
      MenuBar/            # MenuBarView
      Theme/              # Deep evergreen, warm gold, cream & festive red adaptive theme
  Tests/JingleBellCoreTests/
  scripts/
    generate-sounds.swift
    generate-icon.swift
    build-app.sh
```

## Known macOS Limitations

- **Direct Third-Party Dock Icon Modification**: macOS System Integrity Protection (SIP) prevents third-party apps from reading exact Dock icon frames or modifying other apps' icons/bundles. JingleBell never modifies system files or other apps; instead it safely decorates its own Dock icon and displays a click-through floating Santa hat strip along the Dock edge.
- **Full-Screen Spaces**: Standard macOS overlay windows cannot render on top of another application's dedicated native Full-Screen Space. Overlays run cleanly over desktop wallpapers and standard/maximized desktop Spaces.

## Asset Licensing

All visual graphics (snowflakes, winter animals, Christmas trees, Santa hats, app icon) and `.wav` audio assets are 100% procedurally generated in Swift using SF Symbols, Core Graphics, and Core Animation. No copyrighted third-party assets are included.

## License

MIT — see [LICENSE](LICENSE).
