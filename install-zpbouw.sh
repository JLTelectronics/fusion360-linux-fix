#!/usr/bin/env bash
#
# install-zpbouw.sh
#
# Zet de add-in ZPBouw in Fusion (start mee met Fusion) en maakt de werkmap
# ZP-bouw in je Windows-gebruikersmap in de prefix. Daarmee kan een script of
# Claude vanuit Linux ontwerpen laten bouwen, .f3d's openen en Python in Fusion
# draaien, zonder te klikken. Zie addins/ZPBouw/ZPBouw.py voor de opdrachten.
#
# Gebruik (Fusion daarna (her)starten):
#   ./install-zpbouw.sh                       # standaard ~/.autodesk_fusion
#   ./install-zpbouw.sh /pad/naar/.autodesk_fusion
#   ./install-zpbouw.sh --remove
#
# Veilig om vaker te draaien.

set -euo pipefail

ACTION="install"
if [ "${1:-}" = "--remove" ]; then
    ACTION="remove"
    shift
fi
HERE="$(cd "$(dirname "$0")" && pwd)"
FUSION_ROOT="${1:-$HOME/.autodesk_fusion}"
USERDIR="$FUSION_ROOT/wineprefixes/default/drive_c/users/$USER"
ADDINS="$USERDIR/AppData/Roaming/Autodesk/Autodesk Fusion 360/API/AddIns"

if [ ! -d "$USERDIR" ]; then
    echo "Wine-gebruikersmap niet gevonden: $USERDIR (draai eerst de installer)" >&2
    exit 1
fi

if [ "$ACTION" = "remove" ]; then
    rm -rf "$ADDINS/ZPBouw"
    echo "ok   ZPBouw verwijderd (werkmap $USERDIR/ZP-bouw blijft staan)"
    exit 0
fi

mkdir -p "$ADDINS/ZPBouw" "$USERDIR/ZP-bouw"
cp "$HERE/addins/ZPBouw/ZPBouw.py" "$HERE/addins/ZPBouw/ZPBouw.manifest" "$ADDINS/ZPBouw/"
echo "fix  ZPBouw geinstalleerd in $ADDINS/ZPBouw"
echo "     werkmap: $USERDIR/ZP-bouw (log: bouw_f3d.log). Herstart Fusion."
