#!/usr/bin/env python3
"""Mouse and keyboard from Moonlight onto the virtual X screen.

Sunshine turns Moonlight's mouse and keyboard into virtual Linux input devices
(uinput). The virtual screen (Xvfb) does not read input devices, so this script
reads them and replays every event on the screen through XTEST.

Controllers are not touched here: chiaki-ng reads them itself through SDL.
"""

import os
import re
import selectors
import sys
import time

import evdev
from evdev import ecodes as e
from Xlib import X, display
from Xlib.ext import xtest

if os.environ.get("INPUT_BRIDGE", "true").lower() not in ("1", "true", "yes", "on"):
    print("[input-bridge] deaktiviert (INPUT_BRIDGE)")
    while True:
        time.sleep(3600)

# Only Sunshine's own devices, never the server's real keyboards.
NAME_FILTER = re.compile(os.environ.get("INPUT_BRIDGE_DEVICES", r"passthrough|sunshine|wolf"), re.I)

BUTTONS = {
    e.BTN_LEFT: 1, e.BTN_MIDDLE: 2, e.BTN_RIGHT: 3,
    e.BTN_SIDE: 8, e.BTN_EXTRA: 9, e.BTN_BACK: 8, e.BTN_FORWARD: 9,
}

dpy = display.Display()
if not dpy.has_extension("XTEST"):
    sys.exit("[input-bridge] X-Server hat keine XTEST-Erweiterung")
screen = dpy.screen()


def kind_of(dev):
    """'keyboard', 'mouse', 'absmouse' or None for anything else."""
    caps = dev.capabilities()
    keys = set(caps.get(e.EV_KEY, []))
    rel = set(caps.get(e.EV_REL, []))
    abs_codes = {c[0] if isinstance(c, tuple) else c for c in caps.get(e.EV_ABS, [])}
    if e.BTN_GAMEPAD in keys or e.BTN_SOUTH in keys or e.BTN_JOYSTICK in keys:
        return None
    if e.BTN_LEFT in keys and e.REL_X in rel:
        return "mouse"
    if e.BTN_LEFT in keys and e.ABS_X in abs_codes and e.ABS_MT_POSITION_X not in abs_codes:
        return "absmouse"
    if e.KEY_A in keys and e.KEY_ENTER in keys:
        return "keyboard"
    return None


class Device:
    def __init__(self, dev, kind):
        self.dev = dev
        self.kind = kind
        self.dx = self.dy = 0
        self.ax = self.ay = None
        if kind == "absmouse":
            self.xinfo = dev.absinfo(e.ABS_X)
            self.yinfo = dev.absinfo(e.ABS_Y)

    def scale(self, value, info, size):
        span = max(1, info.max - info.min)
        return int((value - info.min) * (size - 1) / span)

    def handle(self, ev):
        if ev.type == e.EV_KEY:
            if ev.value == 2:  # key repeat: the X server repeats by itself
                return
            kind = X.ButtonPress if ev.value else X.ButtonRelease
            if ev.code in BUTTONS:
                xtest.fake_input(dpy, kind, BUTTONS[ev.code])
            elif ev.code < 248:
                # With the evdev keymap, X keycodes are Linux key codes + 8.
                xtest.fake_input(dpy, X.KeyPress if ev.value else X.KeyRelease, ev.code + 8)
        elif ev.type == e.EV_REL:
            if ev.code == e.REL_X:
                self.dx += ev.value
            elif ev.code == e.REL_Y:
                self.dy += ev.value
            elif ev.code == e.REL_WHEEL:
                self.click(4 if ev.value > 0 else 5, abs(ev.value))
            elif ev.code == e.REL_HWHEEL:
                self.click(7 if ev.value > 0 else 6, abs(ev.value))
        elif ev.type == e.EV_ABS:
            if ev.code == e.ABS_X:
                self.ax = self.scale(ev.value, self.xinfo, screen.width_in_pixels)
            elif ev.code == e.ABS_Y:
                self.ay = self.scale(ev.value, self.yinfo, screen.height_in_pixels)
        elif ev.type == e.EV_SYN and ev.code == e.SYN_REPORT:
            if self.dx or self.dy:
                xtest.fake_input(dpy, X.MotionNotify, True, x=self.dx, y=self.dy)
                self.dx = self.dy = 0
            if self.ax is not None and self.ay is not None:
                xtest.fake_input(dpy, X.MotionNotify, False, x=self.ax, y=self.ay)
        dpy.flush()

    @staticmethod
    def click(button, count):
        for _ in range(max(1, count)):
            xtest.fake_input(dpy, X.ButtonPress, button)
            xtest.fake_input(dpy, X.ButtonRelease, button)


sel = selectors.DefaultSelector()
open_paths = {}
ignored = {}  # path -> creation time of a node that is not ours


def node_id(path):
    try:
        st = os.stat(path)
        return (st.st_rdev, st.st_ctime_ns)
    except OSError:
        return None


def scan():
    for path in evdev.list_devices():
        if path in open_paths:
            continue
        ident = node_id(path)
        if ignored.get(path) == ident:
            continue
        try:
            dev = evdev.InputDevice(path)
        except OSError:
            continue
        kind = kind_of(dev) if NAME_FILTER.search(dev.name or "") else None
        if kind is None:
            dev.close()
            ignored[path] = ident
            continue
        print(f"[input-bridge] {kind}: {dev.name} ({path})")
        open_paths[path] = Device(dev, kind)
        sel.register(dev, selectors.EVENT_READ, open_paths[path])


def drop(item):
    path = item.dev.path
    print(f"[input-bridge] entfernt: {path}")
    try:
        sel.unregister(item.dev)
        item.dev.close()
    except Exception:
        pass
    open_paths.pop(path, None)


print("[input-bridge] gestartet")
last_scan = 0.0
while True:
    now = time.monotonic()
    if now - last_scan > 2:
        scan()
        last_scan = now
    for key, _ in sel.select(timeout=1):
        item = key.data
        try:
            for ev in item.dev.read():
                item.handle(ev)
        except OSError:
            drop(item)
