#!/usr/bin/env bash
#
# fix-fusion-webengine-gpu.sh
#
# Fixes the "Not Responding" hang right after logging in to Fusion.
#
# Symptom in the launch log, dozens of times per second:
#   ERROR:shared_context_state.cc ... Failed to make current since context is marked as lost
#   ERROR:d3d_image_backing_factory.cc ... Unable to create shared handle for DXGIResource 80004001
#
# Root cause: Fusion draws its interface with QtWebEngine (embedded Chromium).
# Under Wine, Chromium's GPU path loses its context and the UI stops responding.
# On Fusion 2702 the graphicsApiOptionId setting (fix-fusion-ui-renderer.sh) does
# not help -- it no longer has a Software value, and D3D11 still hangs.
#
# Fix: start QtWebEngine without GPU. Only the interface is drawn by the CPU;
# the 3D canvas keeps its own GPU driver.
#   * Fusion 2702: QTWEBENGINE_CHROMIUM_FLAGS="--disable-gpu ..." is enough.
#   * Fusion 2706 builds QTWEBENGINE_CHROMIUM_FLAGS itself and overwrites ours
#     (log: "Chromium Graphics: Automatic", the errors come back). It does read
#     its own NEUTRON_CHROME_DISABLE_* variables, so those are set as well.
# Setting it in HKCU\Environment does NOT work (Fusion ignores it), so it has to
# be in the environment of the launcher. This script adds one export line there.
#
# Usage:
#   ./fix-fusion-webengine-gpu.sh            # add the flags to the launcher
#   ./fix-fusion-webengine-gpu.sh --revert   # remove them again
#   ./fix-fusion-webengine-gpu.sh [--revert] /pad/naar/.autodesk_fusion
#
# Caveat: re-running the wizard may download a fresh launcher and undo this.
# Just run this script again afterwards. Safe to run more than once.

set -euo pipefail

ACTION="apply"
if [ "${1:-}" = "--revert" ]; then
    ACTION="revert"
    shift
fi
FUSION_ROOT="${1:-$HOME/.autodesk_fusion}"
LAUNCHER="$FUSION_ROOT/bin/autodesk_fusion_launcher.sh"
FLAGS="--disable-gpu --disable-gpu-compositing"
MARKER="# fix-fusion-webengine-gpu.sh"
NEUTRON="NEUTRON_CHROME_DISABLE_GPU=1 NEUTRON_CHROME_DISABLE_ACCELERATED_COMPOSITING=1 NEUTRON_CHROME_DISABLE_GPU_RASTERIZATION=1 NEUTRON_CHROME_DISABLE_ACCELERATED_2D_CANVAS=1"

# Haalt alles weg wat dit script (ook een oudere versie) in de launcher zette.
remove_block() {
    sed -i -e "/^$MARKER/d" -e '/^export QTWEBENGINE_CHROMIUM_FLAGS=/d' -e '/^export NEUTRON_CHROME_DISABLE_/d' "$LAUNCHER"
}

if [ ! -f "$LAUNCHER" ]; then
    echo "Launcher niet gevonden: $LAUNCHER" >&2
    echo "Geef eventueel het pad naar je .autodesk_fusion map mee." >&2
    exit 1
fi

if [ "$ACTION" = "revert" ]; then
    if grep -q "$MARKER" "$LAUNCHER"; then
        remove_block
        echo "fix  QtWebEngine-vlaggen uit $LAUNCHER gehaald"
    else
        echo "ok   $LAUNCHER bevat de vlaggen niet"
    fi
    exit 0
fi

if grep -q "^export NEUTRON_CHROME_DISABLE_GPU=" "$LAUNCHER" && grep -q "$MARKER" "$LAUNCHER"; then
    echo "ok   $LAUNCHER zet de vlaggen al"
    exit 0
fi
remove_block   # oudere versie (alleen QTWEBENGINE_CHROMIUM_FLAGS) vervangen

# Direct na de shebang, zodat alles wat de launcher start de variabele erft.
sed -i "1a $MARKER: Fusion-interface (QtWebEngine) zonder GPU, tegen de hang na inloggen.\nexport QTWEBENGINE_CHROMIUM_FLAGS=\"$FLAGS\"\nexport $NEUTRON" "$LAUNCHER"
bash -n "$LAUNCHER"
echo "fix  $LAUNCHER start QtWebEngine nu met: $FLAGS (+ NEUTRON_CHROME_DISABLE_* voor Fusion 2706)"
