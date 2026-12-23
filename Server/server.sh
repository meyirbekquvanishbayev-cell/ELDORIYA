#!/bin/sh
# Linux x86-64. Run from the released package or with Godot in the source tree.
set -eu
umask 077
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
export ELDORIA_DATA="${ELDORIA_DATA:-${XDG_DATA_HOME:-$HOME/.local/share}/eldoria-private}"
export ELDORIA_PORT="${ELDORIA_PORT:-${PORT:-8443}}"
mkdir -p "$ELDORIA_DATA"
if [ -x "$root/Eldoria.x86_64" ] && [ -r "$root/Eldoria.pck" ]; then
    exec "$root/Eldoria.x86_64" --headless -- --eldoria-private
fi
if [ -f "$root/project.godot" ]; then
    exec godot --headless --path "$root" -- --eldoria-private
fi
echo 'Eldoria.x86_64 va Eldoria.pck fayllari bir jildda ekanini tekshiring.' >&2
exit 2
