# Sunsun Shader

Sunsun Shader is a shader pack for Minecraft Java Edition 26.3. It runs on OpenGL with Iris and native Vulkan with Vitrail. It renders directional shadows, reflective water, layered clouds, atmospheric haze and bloom. Unlit Overworld interiors stay dark. Both renderers support Distant Horizons (DH) terrain and water.

## Install

Install Minecraft Java **26.3**, Java **25** (tested with OpenJDK 25.0.5.1), Fabric Loader **0.20.1**, Fabric API **0.168.0+26.3**, Sodium **0.9.2+mc26.3** and Distant Horizons **3.3.4-26.3**. Choose one shader loader:

| Minecraft graphics backend | Shader loader |
| --- | --- |
| OpenGL 4.5 | Iris **1.11.7+mc26.3** |
| Native Vulkan 1.4 | Vitrail **0.13.0-beta+mc26.3** |

Install only one of Iris and Vitrail. Use the corresponding graphics backend in Minecraft's video settings. Restart the game when you switch backends.

Download [sunsunshader-0.3.0.zip](https://github.com/lkjsxc/sunsunshader/releases/download/v0.3.0/sunsunshader-0.3.0.zip). Put the ZIP in your instance's `shaderpacks/` directory without extracting it. Select the pack in your shader loader's shader-pack menu.

SHA-256 `58b73a5c50bcd0843e0c72815103ba84e1c71040c91e8769e2bf3c6aae73fdb4`

[Release notes and screenshots](docs/v0.3.0-release.md)

## Known gaps

- DH shadows are disabled, and DH beacon beams are omitted.
- Block faces next to wall torches can still look too warm.
- Clouds cast no ground shadows. Heavy rain darkens and thickens cumulus. Rain stratus is absent.
- The in-world checks use Mesa software drivers. Hardware GPU timing is still unmeasured.

## Build and check

On Linux, install Python 3.11+ and `glslangValidator` (the `glslang-tools` package on Ubuntu).

```sh
tools/check
```

This compiles and links the GLSL programs with and without Distant Horizons enabled and builds `dist/sunsunshader.zip`. Hosted CI runs this check.

To also run both in-world smoke tests, install Xvfb, xdotool, ImageMagick, GNU coreutils and Mesa software drivers. Use a prepared demo runtime with the pinned client, Java, assets, classpath and `dh-gl` and `dh-vk` fixture directories. The smoke test copies the save before running.

```sh
tools/check /path/to/runtime/26.3 /path/to/evidence
```

The evidence includes loader logs and a screenshot sheet with OpenGL on the left and Vulkan on the right.

Sunsun Shader is licensed under Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
