#!/bin/sh
# "dock.sh watch" runs for the whole session and reacts to the ultrawide
# coming and going. While it's connected, Slack floats in its left strip,
# including Slack windows that open later; when it goes, those windows tile
# back into the focused task on the laptop. Either way, the pinned window is re-placed for
# the output it ends up on.
#
# niri has no event for outputs changing, but workspaces move when one comes
# or goes, so every WorkspacesChanged re-checks the outputs. A window can
# close between an event and the action on it, so actions may fail; the
# watcher carries on regardless.
set -eu
niri=${0%/*}
. "$niri/lib.sh"

[ "${1:-}" = watch ] || { echo "usage: $0 watch" >&2; exit 2; }

# Slack windows this has floated, one id per line. Only these tile back on
# undocking, and none is floated twice, so tiling one by hand (Mod+P) sticks.
floated=${XDG_RUNTIME_DIR:?}/niri-dock/slack
mkdir -p "${floated%/*}"
: >| "$floated"

# Float Slack window $1 into the left strip of output $2, unless already done.
float_slack() {
    grep -qx "$1" "$floated" && return
    niri msg action move-window-to-monitor --id "$1" "$2" &&
        float_at "$1" "$strip_max" 0 &&
        echo "$1" >> "$floated"
}

# Tile the floated Slack windows back into the focused task. Undocked there's
# one output, so the focused workspace's index is unambiguous.
tile_slack() {
    _task=$(niri msg -j workspaces | jq '.[] | select(.is_focused) | .idx')
    while read -r _win; do
        niri msg action move-window-to-workspace --window-id "$_win" --focus false "$_task" &&
            niri msg action move-window-to-tiling --id "$_win" || true
    done < "$floated"
    : >| "$floated"
}

# jq: is this window a tiled Slack window?
tiled_slack='(.app_id // "" | ascii_downcase) == "slack" and (.is_floating | not)'

docked=
niri msg -j event-stream |
    jq --unbuffered -r '
        if .WorkspacesChanged then "outputs"
        elif .WindowOpenedOrChanged then
            .WindowOpenedOrChanged.window
            | select('"$tiled_slack"')
            | "slack \(.id)"
        else empty end' |
    while read -r event id; do
        case $event in
            outputs)
                now=$(ultrawide_output) || continue
                [ "$now" = "$docked" ] && continue
                docked=$now
                if [ -n "$docked" ]; then
                    niri msg -j windows |
                        jq ".[] | select($tiled_slack) | .id" |
                        while read -r win; do
                            float_slack "$win" "$docked" || true
                        done
                else
                    tile_slack
                fi
                "$niri/pin.sh" refresh || true
                ;;
            slack)
                if [ -n "$docked" ]; then
                    float_slack "$id" "$docked" || true
                fi
                ;;
        esac
    done
