#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Cross-platform zero-dependency Computer Use CLI dispatcher.
"""

import argparse
import base64
import json
import os
import platform
import subprocess
import sys
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8")


def dispatch(payload: dict) -> dict:
    script_dir = Path(__file__).resolve().parent
    b64 = base64.b64encode(json.dumps(payload, ensure_ascii=False).encode("utf-8")).decode("ascii")
    sys_name = platform.system().lower()

    if sys_name == "windows":
        ps1_path = str(script_dir / "win_computer_use.ps1")
        # Use -EncodedCommand reading UTF-8 script so Restricted ExecutionPolicy never blocks execution
        bootstrap = (
            f"& ([scriptblock]::Create((Get-Content -LiteralPath '{ps1_path}' -Raw -Encoding UTF8))) "
            f"-PayloadBase64 '{b64}'"
        )
        enc = base64.b64encode(bootstrap.encode("utf-16le")).decode("ascii")
        res = subprocess.run(
            [r"C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe", "-NoProfile", "-Sta", "-EncodedCommand", enc],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
    elif sys_name == "darwin":
        mac_py = str(script_dir / "mac_computer_use.py")
        res = subprocess.run([sys.executable, mac_py, b64], capture_output=True, text=True, encoding="utf-8", errors="replace")
    else:
        raise RuntimeError(f"Unsupported OS '{sys_name}' for desktop computer-use.")

    if res.returncode != 0:
        raise RuntimeError(f"computer-use failed (exit {res.returncode}): {(res.stderr or res.stdout).strip()}")

    lines = [ln.strip() for ln in res.stdout.splitlines() if ln.strip().startswith("{")]
    if not lines:
        raise RuntimeError(f"Unexpected output from backend: {res.stdout.strip()}")
    return json.loads(lines[-1])


def main():
    parser = argparse.ArgumentParser(description="Zero-dependency Native Desktop Computer Use CLI")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("diagnose")
    sub.add_parser("selftest")
    sub.add_parser("list-windows")

    p_focus = sub.add_parser("focus-window")
    p_focus.add_argument("--hwnd", type=int, default=None)
    p_focus.add_argument("--title", type=str, default=None)

    p_shot = sub.add_parser("screenshot")
    p_shot.add_argument("--output", required=True)
    p_shot.add_argument("--hwnd", type=int, default=None)
    p_shot.add_argument("--title", type=str, default=None)
    p_shot.add_argument("--all-monitors", action="store_true")

    p_ui = sub.add_parser("inspect-ui")
    p_ui.add_argument("--hwnd", type=int, default=None)
    p_ui.add_argument("--title", type=str, default=None)
    p_ui.add_argument("--limit", type=int, default=80)

    p_mouse = sub.add_parser("mouse")
    p_mouse.add_argument("--action", required=True, choices=["move", "click", "drag", "wheel"])
    p_mouse.add_argument("--x", type=int, default=None)
    p_mouse.add_argument("--y", type=int, default=None)
    p_mouse.add_argument("--to-x", type=int, default=None)
    p_mouse.add_argument("--to-y", type=int, default=None)
    p_mouse.add_argument("--steps", type=int, default=20)
    p_mouse.add_argument("--button", default="left", choices=["left", "middle", "right"])
    p_mouse.add_argument("--clicks", type=int, default=1)
    p_mouse.add_argument("--delta", type=int, default=-120)
    p_mouse.add_argument("--horizontal", action="store_true")

    p_type = sub.add_parser("type-text")
    p_type.add_argument("--text", required=True)
    p_type.add_argument("--enter", action="store_true")
    p_type.add_argument("--dry-clipboard-test", action="store_true")

    p_hk = sub.add_parser("hotkey")
    p_hk.add_argument("--keys", required=True)

    args = parser.parse_args()
    payload = {"cmd": args.cmd}
    if args.cmd == "focus-window":
        payload.update({"hwnd": args.hwnd, "title": args.title})
    elif args.cmd == "screenshot":
        payload.update({"output": args.output, "hwnd": args.hwnd, "title": args.title, "allMonitors": args.all_monitors})
    elif args.cmd == "inspect-ui":
        payload.update({"hwnd": args.hwnd, "title": args.title, "limit": args.limit})
    elif args.cmd == "mouse":
        payload.update(
            {
                "action": args.action,
                "x": args.x,
                "y": args.y,
                "toX": args.to_x,
                "toY": args.to_y,
                "steps": args.steps,
                "button": args.button,
                "clicks": args.clicks,
                "delta": args.delta,
                "horizontal": args.horizontal,
            }
        )
    elif args.cmd == "type-text":
        payload.update({"text": args.text, "enter": args.enter, "dryClipboardTest": args.dry_clipboard_test})
    elif args.cmd == "hotkey":
        payload.update({"keys": args.keys})

    out = dispatch(payload)
    print(json.dumps(out, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
