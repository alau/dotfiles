#!/bin/sh
# Pin the focused window: float it full height in the output's right 1280px.
# niri-float-sticky then keeps it on every task. Pinning a floating window
# tiles it back into the current task instead.
set -eu
strip=1280

win=$(niri msg -j focused-window)
id=$(printf '%s' "$win" | jq '.id')
[ "$id" = null ] && exit 0

if [ "$(printf '%s' "$win" | jq '.is_floating')" = true ]; then
    niri msg action move-window-to-tiling --id "$id"
    exit
fi

niri msg action move-window-to-floating --id "$id"
niri msg action set-window-width --id "$id" "$strip"
niri msg action set-window-height --id "$id" 100%

# An unsigned y is absolute within the working area, so 0 is just below the
# bar. x can't be done that way: struts may shrink the working area, and we
# want the output's right edge. So move x by the difference between where
# the tile is (measured from the output's left edge) and where it should be.
output_width=$(niri msg -j focused-output | jq '.logical.width')
x=$(niri msg -j focused-window | jq '.layout.tile_pos_in_workspace_view[0] | floor')
niri msg action move-floating-window --id "$id" -x "$(printf '%+d' $((output_width - strip - x)))" -y 0
