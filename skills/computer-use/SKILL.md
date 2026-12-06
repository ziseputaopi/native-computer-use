---
name: computer-use
description: Zero-dependency native desktop GUI automation on Windows (Win32 SetProcessDPIAware + System.Drawing + UIAutomationClient) and macOS (Quartz / osascript / screencapture). Supports 1:1 physical-pixel screenshots, window enumeration & activation, UI Automation interactive element center coordinates, mouse click/double-click/middle/right/drag/wheel, lossless clipboard Chinese text input with clipboard restoration, chord hotkeys (win+r, ctrl+s), and Terminal Sandbox isolation diagnostics.
---

# Computer Use (`computer-use`)

Zero-external-dependency native desktop GUI automation toolkit. All coordinates use **1:1 physical screen pixels** (`Per-Monitor DPI Aware V2` on Windows, e.g. `2560×1440`) so screenshot pixel coordinates, window rects, UI Automation element centers, and mouse input coordinates align with zero scaling drift.

**Unified Entrypoint**: `${PLUGIN_ROOT}/scripts/computer_use.py`

> **Focus & Authorization Guardrail**: Prefer background CLI/API/file tools first. Only perform foreground window activation (`focus-window`), physical mouse actions (`mouse`), or keyboard input (`type-text`, `hotkey`) when desktop GUI operation is needed and authorized by the user for the current task.

## 1. CLI Reference

```powershell
$cu = "$env:USERPROFILE\.gemini\config\plugins\computer-use\scripts\computer_use.py"

# 1) Environment & Terminal Sandbox Isolation Diagnostic
python $cu diagnose

# 2) Enumerate Visible Windows (returns hwnd, pid, processName, title, bounds in physical px)
python $cu list-windows

# 3) 1:1 Physical-Pixel Screenshot (full screen or specific window by --hwnd or --title)
python $cu screenshot --output "D:/path/screen.png"
python $cu screenshot --title "记事本" --output "D:/path/window.png"
python $cu screenshot --hwnd 131942   --output "D:/path/window.png"

# 4) Inspect UI Automation Interactive Controls & Exact Center Coordinates {x, y}
python $cu inspect-ui --title "记事本" --limit 80
python $cu inspect-ui --hwnd 131942   --limit 80

# 5) Activate / Bring Window to Foreground
python $cu focus-window --title "记事本"
python $cu focus-window --hwnd 131942

# 6) Mouse Operations (move / click / drag / wheel; buttons: left | middle | right; clicks: 1 | 2)
python $cu mouse --action move  --x 1280 --y 720
python $cu mouse --action click --x 640  --y 420 --button left --clicks 1
python $cu mouse --action click --x 640  --y 420 --button left --clicks 2
python $cu mouse --action click --x 640  --y 420 --button right
python $cu mouse --action drag  --x 400  --y 400 --to-x 800 --to-y 400 --steps 25
python $cu mouse --action wheel --x 900  --y 500 --delta -360

# 7) Lossless Clipboard Chinese/Unicode Input (automatically backs up & restores user clipboard!)
python $cu type-text --text "你好，世界！2026全栈测试" --enter

# 8) Chord Hotkeys & Special Keys (e.g. win+r, ctrl+s, ctrl+shift+esc, alt+f4, enter, esc)
python $cu hotkey --keys "ctrl+s"
python $cu hotkey --keys "win+r"
```

## 2. Recommended GUI Loop

1. **Diagnose once** (`python $cu diagnose`) if unsure whether Terminal Sandbox restricts WinSta0 desktop access. If `sandboxIsolated: true`, instruct the user to disable **Terminal Sandbox** in Antigravity Settings so subprocesses can access the interactive desktop.
2. **Locate target precisely**: Run `list-windows` + `inspect-ui --hwnd <id>` first. Prefer semantic UI Automation `center.x, center.y` coordinates over visually guessing pixel positions; take a `screenshot` when canvas/custom-drawn controls lack UIA nodes or to visually confirm results.
3. **Act & Verify**: Focus the target window (`focus-window`), perform the minimal mouse/keyboard action, wait briefly for UI settle, and verify the new state via `inspect-ui` or `screenshot`.
