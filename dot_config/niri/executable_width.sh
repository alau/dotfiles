#!/bin/sh
# Step the focused column through preset-column-widths, stopping at either
# end. niri's own preset switching wraps around, so step back if it did.
# Usage: width.sh narrower|wider
set -eu

case "${1:-}" in
    wider)    step=switch-preset-column-width      undo=switch-preset-column-width-back ;;
    narrower) step=switch-preset-column-width-back undo=switch-preset-column-width ;;
    *) echo "usage: $0 narrower|wider" >&2; exit 2 ;;
esac

width() { niri msg -j focused-window | jq '.layout.tile_size[0]'; }

before=$(width)
[ "$before" = null ] && exit 0
niri msg action "$step"

# The tile size follows the client's resize, which lands a moment later.
# Wait up to half a second for it.
after=$before
for _ in 1 2 3 4 5 6 7 8 9 10; do
    sleep 0.05
    after=$(width)
    [ "$after" != "$before" ] && break
done

if awk -v d="$1" -v b="$before" -v a="$after" \
    'BEGIN { exit !((d == "wider" && a < b) || (d == "narrower" && a > b)) }'; then
    niri msg action "$undo"
fi
