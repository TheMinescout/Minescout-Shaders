#!/usr/bin/env python3
"""Drive the headless Minecraft instance on :99 via XTEST and grab frames.

  drive.py shot out.png
  drive.py key Return
  drive.py chat "/time set night"      # opens chat, types, sends
  drive.py wait "pattern" [timeout_s]  # tail logs/latest.log
"""
import re
import sys
import time

from PIL import Image
from Xlib import X, XK, display
from Xlib.ext import xtest

DISP = ":99"
LOG = "/workspace/mc/logs/latest.log"

d = display.Display(DISP)
root = d.screen().root

SHIFT = d.keysym_to_keycode(XK.string_to_keysym("Shift_L"))


def shot(path):
    geom = root.get_geometry()
    raw = root.get_image(0, 0, geom.width, geom.height, X.ZPixmap, 0xFFFFFFFF)
    img = Image.frombytes("RGB", (geom.width, geom.height), raw.data, "raw", "BGRX")
    img.save(path)
    print("saved %s %dx%d" % (path, img.width, img.height))


def press(keycode, shift=False):
    if shift:
        xtest.fake_input(d, X.KeyPress, SHIFT)
    xtest.fake_input(d, X.KeyPress, keycode)
    xtest.fake_input(d, X.KeyRelease, keycode)
    if shift:
        xtest.fake_input(d, X.KeyRelease, SHIFT)
    d.sync()
    time.sleep(0.03)


def key(name):
    press(d.keysym_to_keycode(XK.string_to_keysym(name)))


def type_text(text):
    for ch in text:
        keysym = ord(ch)
        keycode = d.keysym_to_keycode(keysym)
        if keycode == 0:
            continue
        shift = d.keycode_to_keysym(keycode, 0) != keysym
        press(keycode, shift)


def chat(command):
    key("t")
    time.sleep(0.4)
    type_text(command)
    time.sleep(0.2)
    key("Return")
    time.sleep(0.4)
    print("chat: %s" % command)


def wait(pattern, timeout=300):
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            with open(LOG, "r", errors="replace") as handle:
                if re.search(pattern, handle.read()):
                    print("found: %s" % pattern)
                    return 0
        except FileNotFoundError:
            pass
        time.sleep(2)
    print("timeout waiting for %s" % pattern)
    return 1


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "shot":
        shot(sys.argv[2])
    elif cmd == "key":
        key(sys.argv[2])
    elif cmd == "chat":
        chat(sys.argv[2])
    elif cmd == "type":
        type_text(sys.argv[2])
    elif cmd == "wait":
        sys.exit(wait(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 300))
    else:
        raise SystemExit("unknown command %s" % cmd)
