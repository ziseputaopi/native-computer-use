# Native Computer Use (`native-computer-use`)

Zero-dependency native desktop GUI automation toolkit and AI Agent Skill for **Windows** and **macOS**—no `pyautogui`, no `Pillow`, no Playwright, and no third-party `pip install` packages required.

Built for autonomous desktop agents that need reliable, DPI-accurate perception and interaction across native OS applications.

## Highlights

- **Zero External Dependencies**:
  - **Windows**: Pure PowerShell + .NET Win32 P/Invoke (`SetProcessDpiAwarenessContext` / `SetProcessDPIAware`, `System.Drawing`, `UIAutomationClient`, `SendInput`).
  - **macOS**: Pure Python standard library + native `Quartz` / `osascript` / `screencapture` / `pbcopy` & `pbpaste`.
- **1:1 Physical-Pixel DPI Alignment**: Eliminates scaling drift on HiDPI / 125%–200% displays so screenshot coordinates, window bounds, UI Automation element centers, and mouse inputs share one exact coordinate space.
- **UI Automation Element Tree Inspection**: Extracts interactive desktop controls (buttons, text fields, tabs, menu items) with exact `{x, y}` center click coordinates directly from Windows UIA / macOS Accessibility.
- **Lossless Unicode & CJK Text Input**: Injects arbitrary Chinese/Unicode text via clipboard paste while automatically backing up and restoring the user's original clipboard contents.
- **Terminal Sandbox Isolation Diagnostics**: Detects desktop/window-station isolation (`diagnose`) before attempting GUI actions so agents fail gracefully instead of clicking blindly.

## CLI Usage

```bash
# 1. Check GUI access & display DPI metrics
python scripts/computer_use.py diagnose

# 2. List visible windows with physical pixel bounds
python scripts/computer_use.py list-windows

# 3. Capture 1:1 physical-pixel screenshot (full screen or specific window)
python scripts/computer_use.py screenshot --output ./screen.png
python scripts/computer_use.py screenshot --title "Notepad" --output ./window.png

# 4. Inspect UI Automation controls & center click coordinates
python scripts/computer_use.py inspect-ui --title "Notepad" --limit 80

# 5. Mouse, Unicode text input & chord hotkeys
python scripts/computer_use.py mouse --action click --x 640 --y 420 --button left --clicks 1
python scripts/computer_use.py type-text --text "Hello 世界!" --enter
python scripts/computer_use.py hotkey --keys "ctrl+s"
```

## Project Layout

```text
native-computer-use/
├── plugin.json                     # Agent plugin manifest
├── skills/computer-use/SKILL.md    # Agent skill specification & safety guardrails
└── scripts/
    ├── computer_use.py             # Cross-platform unified CLI dispatcher
    ├── win_computer_use.ps1        # Windows Win32 + UIAutomationClient backend
    └── mac_computer_use.py         # macOS Quartz / osascript / screencapture backend
```

## License

MIT
