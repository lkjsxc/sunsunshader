# Sunsun Shader

Sunsun Shader is a shaderpack for Minecraft Java Edition 26.3. This stage is a
neutral GLSL rendering baseline for OpenGL and native Vulkan, including Distant
Horizons (DH) terrain and water. The artistic Sunsun effects have not yet been
ported. The last Horizon pack, retained in Git history as commit
[`4aced69`](https://github.com/lkjsxc/sunsunshader/tree/4aced69), is the look source;
the Horizon engine and its shader format are no longer supported.

## Target and installation

Install Minecraft Java **26.3**, Java **25** (tested OpenJDK 25.0.5.1), Fabric
Loader **0.20.1**, Fabric API **0.168.0+26.3**, Sodium **0.9.2+mc26.3**, and
Distant Horizons **3.3.4-26.3**. Then select one renderer:

| Minecraft graphics backend | Shader loader | DH route |
| --- | --- | --- |
| OpenGL | Iris **1.11.7+mc26.3** | GL 4.5, terrain and water |
| Native Vulkan | Vitrail **0.13.0-beta+mc26.3** | Vulkan 1.4, terrain and water |

Do not install Iris and Vitrail together. Use the corresponding graphics
backend in Minecraft's video settings, and restart if changing it. Build the
ZIP as described below, or download the checked archive from GitHub Actions.
Place `sunsunshader.zip` (without extracting it) into the instance's
`shaderpacks/` directory and select it in the shader loader's shader-pack menu.

The same archive uses Iris/OptiFine-format programs on both routes.
The smoke tests use Mesa llvmpipe OpenGL and lavapipe Vulkan under Xvfb,
three chunks of vanilla terrain, and DH's 24-chunk radius. No hardware GPU
performance, NeoForge, other Minecraft versions, Voxy, combined LOD renderers,
or full transparency/depth/sky parity is qualified. DH shadows are disabled.

## Build and check

On Linux, install Python 3.11+ and `glslangValidator` (Ubuntu:
`sudo apt-get install glslang-tools`).

```sh
tools/check
```

This recursively expands shader includes for static validation, compiles and
links all GLSL program stages, and produces `dist/sunsunshader.zip`. The original
loader-compatible include directives remain in the archive. Hosted CI runs this
static part only; actual loader translation and driver behavior require the
following smoke test.

For the in-world smoke test, additionally install Xvfb, xdotool, ImageMagick,
GNU coreutils and Mesa GL/Vulkan software drivers. Use the closed demo runtime
from the LOD engineering report (on the development machine:
`/home/coder/.local/state/crew-m3/reports/sunsunshader-lod-mc/runtime/26.3`).
It contains the pinned client, JRE, classpath, assets and `dh-gl` / `dh-vk`
subdirectories with mods, options, config and a cached `saves/Demo_World`.
The runtime is external to Git; the smoke test copies the writable state and
never modifies the source saves. It uses a standard demo session, not a paid
account, and the saved camera is (-73.5, 84, 93.5), yaw/pitch 0.

```sh
tools/check /path/to/runtime/26.3 /path/to/evidence
```

Both backends run sequentially in separate temporary game directories and
private Xvfb displays, each with a hard 580-second bound including forced
termination. Java and Xvfb are terminated and reaped on exit. Evidence consists
of `gl.jpg`, `vk.jpg`, `sheet.png`, debug screenshots and console/Xvfb logs.
The command requires the pinned shader pack/pipeline and compile or draw log
evidence; visually inspect the screenshots for near/far terrain and camera
alignment. The neutral pack is not an image-quality or performance gate.

## Shader layout

`pack/shaders/` contains terrain and water `gbuffers_*` entrypoints, DH
`dh_terrain` and `dh_water` entrypoints, and a final color passthrough.
`lib/lighting.glsl`, `lib/atmosphere.glsl`, `lib/water.glsl`,
`lib/tonemap.glsl`, and `lib/lod/depth.glsl` reserve the shared implementation
boundaries for the look port. DH geometry bindings stay separate from vanilla
geometry bindings. No diagnostic tint or custom atmospheric effect is applied.

All shader code is Apache-2.0 licensed.
