# Sunsun Shader

Sunsun Shader is a shaderpack for Minecraft Java Edition 26.3. It renders with GLSL on OpenGL and native Vulkan, including Distant Horizons
(DH) terrain and water. The Sunsun daylight look is being ported in slices:
surface lighting, darkness, the display tone map, the sky and atmosphere, and
fog with aerial perspective are in; shadows, water, clouds and haze are not yet. The last Horizon pack, retained in Git history as commit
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
links all GLSL program stages with and without `DISTANT_HORIZONS` defined, and produces `dist/sunsunshader.zip`. The original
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
termination. Java and Xvfb are terminated and reaped on exit. On its copy of the save
the test enables commands and freezes time and weather, then captures the
loaded view, fixed `noon`, `sunset` and `night` scenes through `/time set`, and
a sealed `cave` room with one torch and one glowstone built with `/fill`.
Evidence consists of `gl.jpg`, `vk.jpg`, `gl-<scene>.jpg`, `vk-<scene>.jpg`,
`sheet.png` (one row per scene, GL left, VK right), debug screenshots and
console/Xvfb logs.
The command requires the pinned shader pack/pipeline and compile or draw log
evidence; visually inspect the screenshots for near/far terrain and camera
alignment. The neutral pack is not an image-quality or performance gate.

## Shader layout

Geometry programs write one adapter-neutral surface contract
(`lib/surface.glsl`): `colortex0` linear albedo, `colortex1` octahedral world
normal plus block and sky light, `colortex2` surface class and emission.
`gbuffers_terrain` and `dh_terrain` write lit-later surfaces; `deferred` lights
them with `lib/lighting.glsl`. Geometry drawn after `deferred` (water, DH water,
and the `gbuffers_textured` / `gbuffers_basic` fallbacks for entities, hand,
particles and weather) is lit forward with the same functions and marked as
finished radiance. `deferred` replaces the vanilla sky, sun and moon with the
shared sky of `lib/atmosphere.glsl` (analytic Rayleigh/aerosol atmosphere,
stars, sun disc, a phased moon and rainbow) and the volumetric cumulus and
cirrus of `lib/clouds.glsl`, which the water reflects too; vanilla clouds are
off and `dh_generic` (DH's flat clouds and beacon beams) draws nothing. `composite` is the
only fog pass: after translucents it applies the height fog and aerial
perspective once to the nearest vanilla or DH surface, toward the same
atmosphere colour, and dissolves terrain where DH terrain ends rather than at
the vanilla render distance. Enclosed air collects no sky colour. Lighting follows the Sunsun balance: the sky
level drives diffuse sky and bounce, the sun and moon light direct faces, block
light is a warm lamp that fades under open daylight, and emitters (block
emission attribute, DH illuminated/lava classes) glow; zero incoming light stays
zero. There is no shadow map yet, so the sky level also gates direct light.
`lib/lod/depth.glsl` resolves each pixel to sky, vanilla or DH depth and
reconstructs a view-space position with that source's own inverse projection;
raw depths from the two projections are never compared. `final` is the only
display transform: the Sunsun filmic toe and shoulder (`lib/tonemap.glsl`).
DH geometry bindings stay separate from vanilla geometry bindings. `lib/water.glsl` is reserved for the
water slice.

All shader code is Apache-2.0 licensed.
