#!/bin/sh
# Step the focused column through the preset widths, stopping at either end.
# niri's own preset switching wraps around, and IPC doesn't expose the
# working area needed to tell which preset a column is at, so this sets the
# widths itself and remembers each window's preset. A window this hasn't
# resized yet is assumed to be at default-column-width: ⅓ on the ultrawide,
# ½ everywhere else.
# Usage: width.sh narrower|wider
set -eu
. "${0%/*}/lib.sh"

# Keep in step with preset-column-widths in config.kdl.
presets="33.333 50 66.667 100"

case "${1:-}" in
    wider)    step=1 ;;
    narrower) step=-1 ;;
    *) echo "usage: $0 narrower|wider" >&2; exit 2 ;;
esac

win=$(niri msg -j focused-window)
id=$(printf '%s' "$win" | jq '.id')
[ "$id" = null ] && exit 0
# Floating windows (the pin, Slack) aren't in a column.
[ "$(printf '%s' "$win" | jq '.is_floating')" = true ] && exit 0

if [ "$(niri msg -j focused-output | jq -r '.name')" = "$(ultrawide_output)" ]; then
    default=1
else
    default=2
fi

state=${XDG_RUNTIME_DIR:?}/niri-width/$id
mkdir -p "${state%/*}"
current=$(cat "$state" 2>/dev/null || echo "$default")
next=$((current + step))
set -- $presets
if [ "$next" -lt 1 ] || [ "$next" -gt $# ]; then
    exit 0
fi
eval "width=\${$next}"

niri msg action set-column-width "$width%"
echo "$next" >| "$state"
