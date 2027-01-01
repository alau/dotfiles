#!/bin/sh
# Pin the focused window: float it full height at the output's right edge,
# a third of the output wide but at most 1280px (the ultrawide's strip).
# niri-float-sticky then keeps it on every task. Pinning a floating window
# tiles it back into the current task instead.
set -eu

win=$(niri msg -j focused-window)
id=$(printf '%s' "$win" | jq '.id')
[ "$id" = null ] && exit 0

if [ "$(printf '%s' "$win" | jq '.is_floating')" = true ]; then
    niri msg action move-window-to-tiling --id "$id"
    exit
fi

output_width=$(niri msg -j focused-output | jq '.logical.width')
strip=$((output_width / 3 < 1280 ? output_width / 3 : 1280))

niri msg action move-window-to-floating --id "$id"
niri msg action set-window-width --id "$id" "$strip"
niri msg action set-window-height --id "$id" 100%

# An unsigned y is absolute within the working area, so 0 is just below the
# bar. x can't be done that way: struts may shrink the working area, and we
# want the output's right edge. So move x by the difference between where
# the tile is (measured from the output's left edge) and where it should be.
x=$(niri msg -j focused-window | jq '.layout.tile_pos_in_workspace_view[0] | floor')
niri msg action move-floating-window --id "$id" -x "$(printf '%+d' $((output_width - strip - x)))" -y 0
