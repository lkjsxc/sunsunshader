#!/usr/bin/env bash
# Invoked by tools/check under a process-group hard timeout.
set -euo pipefail
runtime=$1
route=$2
evidence=$3
archive=$4
case "$route" in gl|vk) ;; *) exit 2;; esac
SUNSUN_SCENES=(
    # Peaceful first: a creeper reaching the camera during a slow software-GL/VK
    # frame ended a run on the death screen (12-03).
    "noon|difficulty peaceful;time set 6000"
    "sunset|time set 12600"
    "night|time set 18000"
    # Build and light the sealed room before teleporting into it.
    "cave|fill -80 37 88 -66 45 105 stone hollow;setblock -70 38 99 torch;setblock -76 42 105 glowstone;tp @s -73.5 40 93.5 0 10"
    # A plains village on a cleared coast platform (the demo save is taiga
    # forest): grass and a sand beach at y=63, houses from vanilla templates,
    # lamp posts and two oaks. The camera stands on a mound at the west edge facing the sea.
    "village|time set 5000;tp @s -46 64 44 -90 8;fill -44 64 30 -6 84 58 air;fill -58 64 28 -45 84 58 air;fill -58 63 28 -45 63 58 grass_block;fill -49 63 34 -45 69 38 grass_block;fill -44 63 30 -17 63 58 grass_block;fill -16 63 30 -10 63 58 sand;place template minecraft:village/plains/houses/plains_small_house_1 -36 63 34;place template minecraft:village/plains/houses/plains_medium_house_1 -28 63 46;place template minecraft:village/plains/houses/plains_big_house_1 -40 63 48;place template minecraft:village/plains/houses/plains_library_1 -26 63 33;place template minecraft:village/plains/houses/plains_meeting_point_4 -33 63 42;place feature minecraft:oak -22 63 50;place feature minecraft:oak -22 63 40;fill -31 64 45 -31 66 45 oak_fence;setblock -31 67 45 lantern;fill -24 64 43 -24 66 43 oak_fence;setblock -24 67 43 lantern;@sleep 12;tp @s -47 70 36 -62 4;kill @e[type=!player];@sleep 12"
    # The same village under the moon.
    "village-night|time set 18000;@sleep 8"
    # Shallow sand terraces off a beach, looking east over the sea (1, 2, 3 and
    # 4 blocks of water): the turquoise shelf, absorption and reflection.
    "shore|time set 4500;fill -30 63 60 -9 90 84 air;fill -8 63 60 20 90 84 air;fill -30 62 60 -10 62 84 sand;fill -9 55 62 -4 61 82 sand;fill -3 55 62 2 60 82 sand;fill 3 55 62 8 59 82 sand;fill 9 55 62 14 58 82 sand;tp @s -11 63 72 -90 9;kill @e[type=!player];@sleep 12"
    # The same shore with the low sun rising over the sea.
    "shore-golden|time set 23300;@sleep 8"
)
# SUNSUN_ONLY="name ..." captures just those scenes (probe runs).
source="$runtime/dh-$route"
scratch=$(mktemp -d "${TMPDIR:-/tmp}/sunsun-$route.XXXXXXXX")
game="$scratch/game"
log="$evidence/$route.log"
xlog="$evidence/$route-xvfb.log"
X= G=
cleanup() {
    trap - EXIT INT TERM HUP
    for pid in "$G" "$X"; do
        if [[ -n "$pid" ]]; then kill -TERM "$pid" 2>/dev/null || true; fi
    done
    sleep 2
    for pid in "$G" "$X"; do
        if [[ -n "$pid" ]]; then
            kill -KILL "$pid" 2>/dev/null || true
            wait "$pid" 2>/dev/null || true
        fi
    done
    rm -rf -- "$scratch"
}
trap cleanup EXIT
trap 'exit 143' TERM HUP
trap 'exit 130' INT
rm -f "$evidence/$route.jpg" "$evidence/$route-debug.jpg"
mkdir -p "$game/saves" "$game/shaderpacks" "$game/tmp" "$scratch/xdg"
chmod 700 "$scratch/xdg"
# The sibling's closed demo saves already have the fixed camera at
# (-73.5, 84, 93.5), yaw/pitch 0, and populated DH caches.
cp -a "$source/saves/Demo_World" "$game/saves/"
cp -a "$source/config" "$source/mods" "$source/options.txt" "$game/"
cp "$archive" "$game/shaderpacks/sunsunshader.zip"
# Scene fixture: on the copy only, allow commands and freeze time and weather
# so each /time scene below stays fixed while it is captured.
python3 "$(dirname -- "$0")/scene-fixture.py" "$game/saves/Demo_World"
mkdir -p "$game/vitrail"
printf '%s\n' sunsunshader.zip > "$game/vitrail/pack.txt"
sed -i 's/^shaderPack=.*/shaderPack=sunsunshader.zip/;s/^enableShaders=.*/enableShaders=true/' "$game/config/iris.properties"
# A missed chat-open keystroke must not let typed commands change the pack.
sed -i -E \
    -e 's/^pauseOnLostFocus:.*/pauseOnLostFocus:false/' \
    -e 's/^(key_(iris[.]keybind|key[.]vitrail)[^:]*):.*/\1:key.keyboard.unknown/' \
    "$game/options.txt"
# Never use or modify another worker's display or runtime cache.
Xvfb -displayfd 3 -screen 0 960x540x24 +extension GLX -nolisten tcp -ac -noreset 3>"$scratch/display" >"$xlog" 2>&1 &
X=$!
for ((i=0; i<100; i++)); do
    [[ -s "$scratch/display" ]] && break
    kill -0 "$X" || exit 1
    sleep 0.1
done
export DISPLAY=":$(cat "$scratch/display")"
[[ "$DISPLAY" =~ ^:[0-9]+$ ]]
export SDL_VIDEO_X11_FORCE_EGL=1 SDL_VIDEO_FORCE_EGL=1 SDL_OPENGL_EGL=1
export LIBGL_ALWAYS_SOFTWARE=true LP_NUM_THREADS=4
export VK_ICD_FILENAMES="${VK_ICD_FILENAMES:-/usr/share/vulkan/icd.d/lvp_icd.json}"
export XDG_RUNTIME_DIR="$scratch/xdg" XDG_CACHE_HOME="$scratch/xdg/cache" XDG_CONFIG_HOME="$scratch/xdg/config"
export TMPDIR="$game/tmp"
ulimit -c 0
cd "$game"
# The fixture classpath is absolute; rebase it if the runtime was moved.
classpath=$(python3 - "$runtime" <<'PY'
import sys
from pathlib import Path
root = Path(sys.argv[1])
entries = (root / "classpath").read_text().strip().split(":")
rebased = []
for entry in entries:
    p = Path(entry)
    if "libraries" in p.parts:
        p = root.joinpath(*p.parts[p.parts.index("libraries"):])
    elif p.name == "client.jar":
        p = root / p.name
    else:
        raise SystemExit(f"Unexpected classpath entry: {entry}")
    if not p.is_file():
        raise SystemExit(f"Missing runtime dependency: {p}")
    rebased.append(str(p))
print(":".join(rebased))
PY
)
"$runtime/jre/usr/lib/jvm/java-25-openjdk-amd64/bin/java" \
    -Xmx3G -XX:ActiveProcessorCount=5 -XX:StackShadowPages=32 \
    --enable-native-access=ALL-UNNAMED --add-exports java.base/jdk.internal.misc=ALL-UNNAMED \
    -Djava.io.tmpdir="$TMPDIR" -Duser.home="$game" -Dfabric.development=true -Dfabric.gameVersion=26.3 \
    -Dorg.lwjgl.system.SharedLibraryExtractPath="$game/natives" -Djava.awt.headless=false \
    -Dminecraft.launcher.brand=sunsun-smoke -Dminecraft.launcher.version=1 \
    -cp "$classpath" net.fabricmc.loader.impl.launch.knot.KnotClient \
    --username Dev --version 26.3 --gameDir "$game" --assetsDir "$runtime/assets" --assetIndex 34 \
    --uuid 00000000000000000000000000000000 --accessToken 0 --versionType release \
    --width 960 --height 540 --demo --quickPlaySingleplayer Demo_World >"$log" 2>&1 &
G=$!
wait_log() {
    local pattern=$1 seconds=$2
    for ((i=0; i<seconds; i++)); do
        if grep -Eq "$pattern" "$log"; then return 0; fi
        kill -0 "$G" 2>/dev/null || { tail -60 "$log" >&2; return 1; }
        sleep 1
    done
    echo "Missing log evidence ($route): $pattern" >&2
    tail -60 "$log" >&2
    return 1
}
wait_log 'logged in with entity id [0-9]+ at \(-73\.5, 84\.0, 93\.5\)' 150
if [[ "$route" == gl ]]; then
    wait_log 'Using shaderpack: sunsunshader\.zip' 30
    wait_log 'Creating pipeline for dimension minecraft:overworld' 30
    wait_log 'Shader loaded sucessfully\.' 90
    grep -Ei 'Using shaderpack|Creating pipeline|Loading shader|Shader loaded|logged in with entity id|OPEN_GL|GL version' "$log"
else
    wait_log 'Drawing the distant far terrain pass with dh_terrain of sunsunshader(\.zip)? at render stage' 90
    wait_log 'The distant pass records its first draw with dh_terrain' 30
    wait_log 'The distant_water pass records its first draw with dh_water' 30
    wait_log 'records its first draw with gbuffers_terrain' 30
    grep -Ei 'compiled ahead|Drawing the distant|first draw|logged in with entity id|Blaze3D: VULKAN|Vulkan driver' "$log"
fi
# Let the fixture's cached LODs and near terrain finish drawing.
sleep 15
kill -0 "$G"
if grep -Eiq 'shader compilation failed|failed to compile (shader|program)|shader compile error|failed to load shaderpack|error compiling shader|failed to link (shader|program)|Shader compilation error' "$log"; then
    echo "Shader compilation/load failure in $log" >&2
    exit 1
fi
# The standard demo opens its Continue Playing dialog on every join.
# Dismiss that UI without moving the in-world camera.
import -window root -quality 90 "$evidence/$route-before-dismiss.jpg"
xdotool mousemove --sync 590 378 click 1
sleep 10
# Hide HUD for the visual evidence; restore it before the F3 capture.
xdotool key F1
sleep 2
import -window root -quality 94 "$evidence/$route.jpg"
xdotool key F1
xdotool key F3
sleep 2
import -window root -quality 94 "$evidence/$route-debug.jpg"
xdotool key F3
# Fixed scenes: "name|command". Chat is part of the hidden HUD.
for scene in "${SUNSUN_SCENES[@]}"; do
    name=${scene%%|*}
    if [[ -n "${SUNSUN_ONLY:-}" && " $SUNSUN_ONLY " != *" $name "* ]]; then continue; fi
    IFS=';' read -ra commands <<<"${scene#*|}"
    for command in "${commands[@]}"; do
        if [[ "$command" == "@sleep "* ]]; then sleep "${command#@sleep }"; continue; fi
        xdotool key slash
        sleep 1
        xdotool type --delay 20 "$command"
        xdotool key Return
        sleep 2
    done
    sleep 5
    xdotool key F1
    sleep 2
    import -window root -quality 94 "$evidence/$route-$name.jpg"
    xdotool key F1
done
kill -0 "$G"
if grep -Eiq '\[CHAT\].*shaders (are )?disabled' "$log"; then
    echo "Shaderpack was disabled during the smoke test ($route): $log" >&2
    exit 1
fi
echo "$route screenshot: $evidence/$route.jpg"
