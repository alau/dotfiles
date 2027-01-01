#!/bin/sh
# Pin the focused window: float it full height at the output's right edge,
# a third of the output wide but at most the ultrawide's strip width.
# niri-float-sticky then keeps it on every task, and pin.kdl reserves the
# strip so columns don't slide under it. One window is pinned at a time:
# pinning another tiles the old one back into the current task. Mod+P on a
# floating window, pinned or not, tiles it back instead.
#
# "pin.sh watch" runs for the whole session and drops the reservation as
# soon as the pinned window closes, plus any left over from last session.
# "pin.sh refresh" re-places the pinned window for the output it's on now;
# dock.sh runs it when the ultrawide comes or goes.
set -eu
. "${0%/*}/lib.sh"

reservation=$HOME/.config/niri/pin.kdl

pinned() { sed -n 's|^// pinned window ||p' "$reservation" 2>/dev/null || true; }

# Float window $1 into the right strip of its output and reserve the strip.
place() {
    output_width=$(window_output_width "$1")
    strip=$((output_width / 3 < strip_max ? output_width / 3 : strip_max))
    float_at "$1" "$strip" $((output_width - strip))

    # niri reloads pin.kdl as soon as it changes, so swap it in whole.
    # Outputs with their own struts (the ultrawide) ignore it.
    printf '// pinned window %s\nlayout {\n    struts {\n        right %d\n    }\n}\n' \
        "$1" "$strip" >| "$reservation.new"
    mv "$reservation.new" "$reservation"
}

# True if window $1 still exists.
exists() { [ "$(niri msg -j windows | jq "any(.[]; .id == $1)")" = true ]; }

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

if [ "${1:-}" = refresh ]; then
    old=$(pinned)
    if [ -n "$old" ] && exists "$old"; then
        place "$old"
    fi
    exit
fi

win=$(niri msg -j focused-window)
id=$(printf '%s' "$win" | jq '.id')
[ "$id" = null ] && exit 0
old=$(pinned)

# If the watcher missed the pinned window closing (say it wasn't running),
# the strip is still reserved for a window that's gone. Release it.
if [ -n "$old" ] && ! exists "$old"; then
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

place "$id"
