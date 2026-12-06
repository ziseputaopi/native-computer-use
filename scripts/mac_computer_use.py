#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Zero-dependency macOS native Computer Use backend using screencapture, osascript (System Events), pbcopy/pbpaste, and optional cliclick.
"""

import base64
import json
import os
import shutil
import subprocess
import sys
import time


def run_osascript(script: str) -> str:
    res = subprocess.run(["osascript", "-e", script], capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(res.stderr.strip() or "osascript failed")
    return res.stdout.strip()


def main():
    req = json.loads(base64.b64decode(sys.argv[1]).decode("utf-8"))
    cmd = req["cmd"]

    if cmd == "diagnose":
        has_cliclick = bool(shutil.which("cliclick"))
        try:
            cnt = run_osascript('tell application "System Events" to count (every process whose background only is false)')
            ok = True
            msg = "macOS Accessibility / System Events 连接正常。"
        except Exception as e:
            cnt = 0
            ok = False
            msg = f"macOS 辅助功能或沙箱受限：{e}。请在系统设置 -> 隐私与安全性 -> 辅助功能/屏幕录制中授权并关闭 Terminal Sandbox。"
        print(json.dumps({"ok": ok, "os": "macos", "visibleProcessCount": int(cnt), "cliclickInstalled": has_cliclick, "diagnosticMessage": msg}, ensure_ascii=False))
        return

    if cmd == "list-windows":
        jxa = """
        const se = Application('System Events');
        const out = [];
        se.processes.whose({backgroundOnly: false})().forEach(p => {
          try {
            const pName = p.name();
            const pid = p.unixId();
            p.windows().forEach(w => {
              const pos = w.position();
              const sz = w.size();
              out.push({hwnd: pid, pid: pid, processName: pName, title: w.name() || pName, bounds: {x: pos[0], y: pos[1], width: sz[0], height: sz[1]}});
            });
          } catch (e) {}
        });
        JSON.stringify(out);
        """
        res = subprocess.run(["osascript", "-l", "JavaScript", "-e", jxa], capture_output=True, text=True, check=True)
        wins = json.loads(res.stdout.strip() or "[]")
        print(json.dumps({"ok": True, "count": len(wins), "windows": wins}, ensure_ascii=False))
        return

    if cmd == "focus-window":
        title = req.get("title") or ""
        run_osascript(f'tell application "System Events" to set frontmost of (first process whose name contains "{title}") to true')
        print(json.dumps({"ok": True, "activated": True, "title": title}, ensure_ascii=False))
        return

    if cmd == "screenshot":
        out = os.path.abspath(req["output"])
        os.makedirs(os.path.dirname(out), exist_ok=True)
        subprocess.run(["screencapture", "-x", out], check=True)
        print(json.dumps({"ok": True, "path": out}, ensure_ascii=False))
        return

    if cmd == "type-text":
        old_cb = subprocess.run(["pbpaste"], capture_output=True).stdout
        try:
            subprocess.run(["pbcopy"], input=req["text"].encode("utf-8"), check=True)
            if not req.get("dryClipboardTest"):
                run_osascript('tell application "System Events" to keystroke "v" using command down')
                if req.get("enter"):
                    run_osascript('tell application "System Events" to key code 36')
                time.sleep(0.1)
        finally:
            subprocess.run(["pbcopy"], input=old_cb, check=False)
        print(json.dumps({"ok": True, "typedLength": len(req["text"]), "clipboardRestored": True}, ensure_ascii=False))
        return

    if cmd == "hotkey":
        keys = req["keys"].lower().split("+")
        main_key = keys[-1]
        mods = []
        for m in keys[:-1]:
            if m in ("cmd", "win", "super"):
                mods.append("command down")
            elif m in ("ctrl", "control"):
                mods.append("control down")
            elif m in ("alt", "option"):
                mods.append("option down")
            elif m == "shift":
                mods.append("shift down")
        using_clause = f" using {{{', '.join(mods)}}}" if mods else ""
        run_osascript(f'tell application "System Events" to keystroke "{main_key}"{using_clause}')
        print(json.dumps({"ok": True, "keys": req["keys"]}, ensure_ascii=False))
        return

    if cmd == "mouse":
        cli = shutil.which("cliclick")
        if not cli:
            raise RuntimeError("Install cliclick (`brew install cliclick`) on macOS for pixel mouse operations.")
        action = req["action"]
        x, y = int(req.get("x", 0)), int(req.get("y", 0))
        if action == "move":
            subprocess.run([cli, f"m:{x},{y}"], check=True)
        elif action == "click":
            op = "rc" if req.get("button") == "right" else ("dc" if int(req.get("clicks", 1)) == 2 else "c")
            subprocess.run([cli, f"{op}:{x},{y}"], check=True)
        elif action == "drag":
            subprocess.run([cli, f"dd:{x},{y}", f"du:{int(req['toX'])},{int(req['toY'])}"], check=True)
        print(json.dumps({"ok": True, "action": action, "cursorPos": {"x": x, "y": y}}, ensure_ascii=False))
        return

    raise ValueError(f"Unsupported macOS command: {cmd}")


if __name__ == "__main__":
    main()
