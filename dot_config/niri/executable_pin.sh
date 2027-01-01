#!/bin/sh
# Pin the focused window: float it full height at the output's right edge,
# a third of the output wide but at most 1280px (the ultrawide's strip).
# niri-float-sticky then keeps it on every task, and pin.kdl reserves the
# strip so columns don't slide under it. One window is pinned at a time:
# pinning another tiles the old one back into the current task. Mod+P on a
# floating window, pinned or not, tiles it back instead.
#
# "pin.sh watch" runs for the whole session and drops the reservation as
# soon as the pinned window closes, plus any left over from last session.
set -eu

reservation=$HOME/.config/niri/pin.kdl

pinned() { sed -n 's|^// pinned window ||p' "$reservation" 2>/dev/null || true; }

if [ "${1:-}" = watch ]; then
    rm -f "$reservation"
    niri msg -j event-stream |
        jq --unbuffered 'select(.WindowClosed) | .WindowClosed.id' |
        while read -r id; do
            if [ "$id" = "$(pinned)" ]; then
                rm -f "$reservation"
            fi
        done
    exit
fi

win=$(niri msg -j focused-window)
id=$(printf '%s' "$win" | jq '.id')
[ "$id" = null ] && exit 0
old=$(pinned)

# If the watcher missed the pinned window closing (say it wasn't running),
# the strip is still reserved for a window that's gone. Release it.
if [ -n "$old" ] && [ "$(niri msg -j windows | jq "any(.[]; .id == $old)")" = false ]; then
    rm -f "$reservation"
    old=
fi

if [ "$(printf '%s' "$win" | jq '.is_floating')" = true ]; then
    niri msg action move-window-to-tiling --id "$id"
    if [ "$id" = "$old" ]; then
        rm -f "$reservation"
    fi
    exit
fi

if [ -n "$old" ]; then
    niri msg action move-window-to-tiling --id "$old"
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
x=$(niri msg -j windows |
    jq ".[] | select(.id == $id) | .layout.tile_pos_in_workspace_view[0] | floor")
niri msg action move-floating-window --id "$id" -x "$(printf '%+d' $((output_width - strip - x)))" -y 0

# niri reloads pin.kdl as soon as it changes, so swap it in whole. Outputs
# with their own struts in local.kdl (the ultrawide) ignore it.
printf '// pinned window %s\nlayout {\n    struts {\n        right %d\n    }\n}\n' \
    "$id" "$strip" >| "$reservation.new"
mv "$reservation.new" "$reservation"
