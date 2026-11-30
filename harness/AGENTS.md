# The Minecraft test instance

How to build a headless Minecraft client that loads this pack, so a change can
be checked against what the game actually renders.

`tools/validate.py` proves the shaders compile and link. It cannot tell you that
a pipeline renders black, that a pass went missing, or that a colour is wrong.
Four of the five defects in `tests.md` were invisible to the validator and only
appeared in a running client. That is what this folder is for.

Everything below was used on a Linux container with no root, no GPU and no
display server. Nothing here needs a Mojang account.

## Versions

| Piece | Version | Note |
| --- | --- | --- |
| Minecraft | 26.3 | client jar from Mojang, no launcher |
| Fabric loader | 0.20.1 | |
| Iris | 1.11.7+mc26.3 | builds the pipeline, compiles the pack |
| Sodium | 0.9.2+mc26.3 | |
| Java | Temurin 25.0.5.1+2 | 25 is the minimum the game accepts |
| Mesa | 25.0.7, llvmpipe | software GL, OpenGL 4.5 core |
| Display | 854x480 | weston headless + Xwayland, or Xvfb |
| Python | 3.13 + Pillow + python-xlib | for `drive.py` |

## Layout

```
/workspace/mc              game directory (assets, libraries, mods, saves, logs)
/workspace/x/root          Debian packages extracted without root
/workspace/x/jdk           Temurin 25
/workspace/mc/launch.sh    starts the client
/workspace/x/start-display.sh   starts weston + Xwayland on :99
/workspace/mc/drive.py     screenshots, keys, chat, log waiting
```

## 1. Java

```sh
curl -L -o /tmp/jdk25.tar.gz \
  "https://api.adoptium.net/v3/binary/latest/25/ga/linux/x64/jdk/hotspot/normal/eclipse?project=jdk"
mkdir -p /workspace/x/jdk && tar xzf /tmp/jdk25.tar.gz -C /workspace/x/jdk
/workspace/x/jdk/jdk-*/bin/java -version
```

## 2. Client files

`fetch.py` downloads the client jar, every Linux library, the natives and all
asset objects straight from Mojang, verifying each SHA-1. It reads the version
manifest from `/tmp/263.json` and the asset list from `assetindex.json`:

```sh
cd /workspace/mc
curl -sL https://launchermeta.mojang.com/mc/game/version_manifest_v2.json > /tmp/vm.json
python3 - <<'PY'
import json, urllib.request
vm = json.load(open("/tmp/vm.json"))
url = next(v["url"] for v in vm["versions"] if v["id"] == "26.3")
open("/tmp/263.json", "wb").write(urllib.request.urlopen(url).read())
ai = json.load(open("/tmp/263.json"))["assetIndex"]
open("/workspace/mc/assetindex.json", "wb").write(urllib.request.urlopen(ai["url"]).read())
print("manifest and asset index ready:", ai["id"])
PY
python3 fetch.py
```

Then unpack the natives, which `fetch.py` only downloads:

```sh
cd /workspace/mc
mkdir -p natives/linux/x64
for j in libraries/org/lwjgl/*/*/*-natives-linux.jar; do
  unzip -o -q "$j" -d natives/linux/x64
done
```

`classpath.txt` is every jar in `libraries/` plus the client jar plus the Fabric
loader, colon separated. Regenerate it after adding a mod:

```sh
cd /workspace/mc
find libraries -name '*.jar' | sort | paste -sd: > classpath.txt
printf ':%s:%s' "/workspace/mc/versions/26.3/26.3.jar" \
  "/workspace/mc/libraries/net/fabricmc/fabric-loader/0.20.1/fabric-loader-0.20.1.jar" >> classpath.txt
```

## 3. Mods

```sh
mkdir -p /workspace/mc/mods
# Iris and Sodium for 26.3, from Modrinth
curl -L -o mods/iris-fabric-1.11.7+mc26.3.jar "<modrinth file url>"
curl -L -o mods/sodium-fabric-0.9.2+mc26.3.jar "<modrinth file url>"
```

`config/iris.properties` picks the pack. Writing it by hand is faster than
clicking through the GUI:

```properties
enableShaders=true
shaderPack=Minescout Shaders.zip
colorSpace=SRGB
allowUnknownShaders=false
```

## 4. Display

The game needs an X display with GLX. `start-display.sh` runs weston's headless
backend at 854x480 with an Xwayland on `:99` inside it:

```sh
/workspace/x/start-display.sh     # prints "display :99 up"
```

The Debian packages behind it are extracted into `/workspace/x/root` with
`dpkg-deb -x` rather than installed, so two shims are needed:

- `pathmap.so` (`LD_PRELOAD`) retries missing `/usr` and `/lib` paths under
  `/workspace/x/root`.
- weston `dlopen()`s its backend by absolute path, and glibc does not consult
  the audit hook for absolute names, so `libexec_weston.so.0` and
  `libweston-14.so.0` are patched in place to point at `/workspace/x/w/libweston-14`
  and `/workspace/x/w2`, which are symlinks into the extracted tree. Without the
  patch weston dies with `Failed to load module:
  /usr/lib/x86_64-linux-gnu/libweston-14/headless-backend.so`.

`Xvfb :99 -screen 0 854x480x24` also works as a display and gives the same
OpenGL 4.5 llvmpipe, but read the GLX note at the end before choosing it.

## 5. Launch

```sh
export PATH=/workspace/x/jdk/jdk-*/bin:$PATH
export DISPLAY=:99
cd /workspace/mc && ./launch.sh > run.log 2>&1 &
```

`launch.sh` starts Fabric's `KnotClient` with the classpath from
`classpath.txt`, offline credentials and the natives path. Startup takes
40-90 s on llvmpipe; watch `logs/latest.log` for `Sound engine started` and the
absence of `Failed to create backend`.

## 6. Drive it

`drive.py` talks to `:99` through XTEST, so it types into whatever has focus:

```sh
python3 drive.py shot out.png          # screenshot the root window
python3 drive.py key Escape            # one keypress
python3 drive.py chat "/time set noon" # open chat, type, Enter
python3 drive.py type "hello"          # type without opening chat
python3 drive.py wait "Compiling" 120  # grep logs/latest.log
```

`click.py X Y` clicks at a pixel. Menus are reachable this way; the GUI is
scaled by `guiScale` in `options.txt`, so read coordinates off a screenshot.

Useful chat commands for a lighting check:

```
/gamemode creative
/time set noon
/weather clear
/execute in minecraft:the_nether run tp @s 0 70 0
/execute in minecraft:the_end run tp @s 0 80 0
```

## Verification checklist

Run these in order; each catches a different class of failure.

1. **Pipeline loads.** Grep `logs/latest.log` for `error` after joining a world.
   Iris prints the shader count it built; a pack that fails to compile silently
   falls back to vanilla and looks almost plausible.
2. **Every dimension has terrain.** Screenshot overworld, Nether and End. A
   Nether that loses its `gbuffers_*` passes renders as empty fog, which a
   screenshot shows at once and a log does not.
3. **Colour matches vanilla.** Capture the same viewpoint with the pack on and
   off (chat cannot toggle Iris; use the GUI, or edit `config/iris.properties`
   and reload), then compare mean luminance of the terrain. The numbers in
   `tests.md` came from PIL: `Image.open(p).convert("L")`, cropped to the
   terrain, then `.getdata()` averaged.

## Pitfalls

- **Replacing the pack zip changes nothing.** Iris reads the zip when it builds
  the pipeline. Apply a different pack and come back, or press `K` twice.
- **Each dimension has its own pipeline.** A teleport into another dimension
  rebuilds it, so a dimension change is the cheapest way to pick up a new build.
- **llvmpipe is slow.** Expect seconds per frame. Give the game 30 s after a
  teleport before screenshotting, and never read frame rate from it.
- **An unclean shutdown rewrites `options.txt`.** Keep `fullscreen:false`.
- **`/tmp` must be writable** for the X socket and lock files. If X fails with
  `Could not create lock file`, that is why.
- **A world must exist.** `saves/New World` was created once through the GUI;
  after that the client can join it directly.

## Known blocker: GLX visuals

MC 26.3 creates its window through SDL3, and SDL asks GLX for a framebuffer
config with sRGB and, with graphics on Fancy, multisampling. The software stack
here advertises neither. Probing the server directly with
`glXChooseFBConfig` gives:

```
plain 8/8/8/8 depth24 stencil8 : 6 configs
+ GLX_FRAMEBUFFER_SRGB_CAPABLE : 0 configs
+ GLX_SAMPLE_BUFFERS 1, 4x     : 0 configs
```

The client therefore stops with:

```
Failed to create window for OpenGL context: Couldn't find matching GLX visual
Failed to create backend Vulkan: Installed Vulkan doesn't implement the VK_KHR_surface extension
```

What has been ruled out:

- **Not the client.** The 06:34-06:57 runs logged `OpenGL Version: 4.5 (Core
  Profile) Mesa 25.0.7` from the same jar set, so the pack and the launch line
  are fine.
- **Not the X server's GLX version.** `glXQueryVersion` reports 1.4, and
  `glXChooseVisual` returns a visual for rgba + double buffer + depth 24, with
  or without alpha and stencil. Only the sRGB and multisample attributes come
  back empty.
- **Not the choice of server.** The probe above ran against Xvfb; Xwayland
  refuses the client with the identical error.
- **Not which Mesa is used.** Pointing the client at the extracted Mesa and at
  the container's own `/usr/lib/x86_64-linux-gnu` Mesa fails the same way.

What is left to try:

1. A Mesa build whose software rasteriser advertises sRGB-capable configs —
   check `glxinfo -t` on a distro where this is known to work and diff the
   config list.
2. `MESA_GL_VERSION_OVERRIDE=4.6` with a config set that includes sRGB (the
   override alone does not add configs, but it is cheap to combine).
3. A real GPU over a remote display. Nothing in the pack depends on the
   renderer, so a laptop with a working driver is a legitimate way to run the
   lighting checks in `docs/TESTING.md`.

When you get a client running, record the stack here: which server, which Mesa,
and the FBConfig count it reported.
