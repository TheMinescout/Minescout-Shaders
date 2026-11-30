#!/bin/bash
# Headless display for the Minecraft test instance: weston (headless backend,
# 854x480) hosting Xwayland on :99. Mesa llvmpipe does the rendering.
#
# Debian packages are extracted without root into /workspace/x/root:
#   - pathmap.so  redirects open()/stat() of missing /usr and /lib paths there
#   - wlib/       a copy of libexec_weston.so.0 whose compiled-in module
#                 directory was rewritten to /workspace/x/w/libweston-14,
#                 because weston dlopen()s its backend by absolute path and
#                 glibc does not consult the audit hook for those
#   - /workspace/x/w  symlink to the extracted /usr/lib/x86_64-linux-gnu
set -u

ROOT=/workspace/x/root
export XDG_RUNTIME_DIR=/workspace/x/run
export LD_PRELOAD=/workspace/x/pathmap.so
export LD_LIBRARY_PATH="/workspace/x/wlib:$ROOT/usr/lib/x86_64-linux-gnu:$ROOT/usr/lib/x86_64-linux-gnu/weston:$ROOT/lib/x86_64-linux-gnu"

mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

if [ -e /tmp/.X11-unix/X99 ]; then
    echo "display :99 already up"
    exit 0
fi

"$ROOT/usr/bin/weston" --backend=headless-backend.so --socket=wayland-1 \
    --width=854 --height=480 --idle-time=0 --no-config \
    > /workspace/x/weston.log 2>&1 &
sleep 4

if ! grep -q "Output 'headless' enabled" /workspace/x/weston.log; then
    echo "weston failed to start:" >&2
    tail -5 /workspace/x/weston.log >&2
    exit 1
fi

WAYLAND_DISPLAY=wayland-1 "$ROOT/usr/bin/Xwayland" :99 \
    > /workspace/x/xwayland.log 2>&1 &
sleep 4

if [ -e /tmp/.X11-unix/X99 ]; then
    echo "display :99 up (854x480, llvmpipe)"
else
    echo "Xwayland failed:" >&2
    tail -5 /workspace/x/xwayland.log >&2
    exit 1
fi
