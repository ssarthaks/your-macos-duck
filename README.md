# MyDuck

A tiny, chaotic desktop duck buddy for macOS that walks anywhere across your screen, dances, naps, quacks, and bounces off your screen edges when you throw it. Just a fun project to have a buddy on your screen while you work.

## Install with Homebrew

```bash
brew install --cask ssarthaks/tap/myduck
```

> **First launch:** MyDuck is ad-hoc signed without an Apple Developer ID certificate yet. If macOS blocks the first launch, open **System Settings → Privacy & Security**, scroll down to MyDuck, and click **Open Anyway**.

## Features

- **Three Ducks to Choose From (First-Launch Picker & Settings):**
  - **Shuba Duck (Primary):** The iconic white dancing duck — keeps walking or flops down for a nap.
  - **Yellow Duckling (Secondary):** Procedural vector duckling with smooth skeletal animation and moods.
  - **3D White Duck (Ternary):** Real-time SceneKit 3D duck model with lighting, soft 3D ground shadows, and expressive animations.
- **Click & Throw Physics:** Grab your duck and flick it across the screen — it tumbles mid-air, bounces off walls, ceiling, and floor, skids to a stop, and gets dizzy on hard bonks.
- **Roam Anywhere, Top/Bottom Strip, or Stay Put:** Let the duck wander freely across your desktop, pace left and right along the top or bottom of the screen, or toggle **Stay in Place (Don't Roam)** and **Keep Duck Awake (Don't Sleep)** from onboarding, the menubar, right-click menu, or Settings.
- **Funny Timepass Antics:** Poke it repeatedly for a dramatic flip-fling, double-click for a spin dance, right-click for **Fling Duck!**, **Drop a Snack**, or **Switch Duck**, and toggle synthesized quacks.
- **Polite macOS Citizen:** Lives in the menubar, hides in full-screen apps, pauses when your Mac sleeps or locks, and supports multi-display setups.

## Build from Source

Requires macOS 14+ and Swift 6:

```bash
swift build
VERSION=1.0.0 scripts/build-app.sh
```
