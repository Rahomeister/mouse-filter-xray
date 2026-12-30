# Mouse Filter X-Ray

Small Godot 4 editor plugin that draws `Control.mouse_filter` overlays directly in the 2D viewport.

I got tired of launching the game and digging through *Debugger -> Misc -> Last Clicked Control* just to find which transparent `Control` or `ColorRect` was swallowing button clicks, so I put this together to spot them while editing.

![Before and after preview](assets/preview.png)

## What it does
- Toggles an overlay in the 2D editor toolbar showing visible `Control` nodes (`STOP` in red, `PASS` in amber, `IGNORE` in green)
- Hides interactive controls (`Button`, `LineEdit`, `SpinBox`, etc.) by default so non-interactive blockers stand out
- Shows which node would catch a click under the cursor in the bottom-left corner of the 2D viewport
- Lets you batch-change `mouse_filter` on selected nodes (or their children) from the `Set Filter` menu with normal `Ctrl+Z` undo/redo
- Editor-only GDScript, doesn't touch exported builds

## Install

### Godot Asset Library
1. Open the Asset Library tab in Godot 4 and search for **Mouse Filter X-Ray**.
2. Download and install the addon.
3. Enable it under **Project -> Project Settings -> Plugins**.

### Manual
1. Download the latest archive from [Releases](https://github.com/Rahomeister/mouse-filter-xray/releases).
2. Copy `addons/mouse_filter_xray` into your project's `addons/` folder.
3. Enable **Mouse Filter X-Ray** under **Project -> Project Settings -> Plugins**.

## Notes
- Built for Godot 4.3+ (tested on Godot 4.8).
- Controls inside `CanvasLayer` nodes are currently skipped since they use a separate coordinate space.

## License
MIT