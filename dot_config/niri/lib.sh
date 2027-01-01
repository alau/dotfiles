# Shared by the niri scripts next to this file; source it, don't run it.
# POSIX sh has no local variables, so the functions' variables are prefixed
# with an underscore to keep clear of the callers'.

# Width of the ultrawide's side strips, and the most a pinned window takes.
# The ultrawide's output block in config.kdl.tmpl has its own copy.
strip_max=1280

# Print the ultrawide's connector (DP-1 and so on) while it's connected and
# on, or nothing. niri matches outputs by "make model serial", with missing
# parts as "Unknown"; config.kdl sets NIRI_ULTRAWIDE to that string.
ultrawide_output() {
    niri msg -j outputs | jq -r --arg want "${NIRI_ULTRAWIDE:-}" '
        .[] | select(.current_mode != null)
        | select("\(.make // "Unknown") \(.model // "Unknown") \(.serial // "Unknown")" == $want)
        | .name'
}

# Logical width of the output that window $1 is on.
window_output_width() {
    _ws=$(niri msg -j windows | jq ".[] | select(.id == $1) | .workspace_id")
    [ -n "$_ws" ] || return 1
    _output=$(niri msg -j workspaces | jq -r ".[] | select(.id == $_ws) | .output")
    niri msg -j outputs | jq --arg o "$_output" '.[$o].logical.width'
}

# Float window $1 full height, $2 px wide, with its left edge $3 px from the
# output's left edge. An unsigned y is absolute within the working area, so
# 0 is just below the bar. x can't be done that way, because struts shrink
# the working area and $3 is measured from the output's edge, so move x by
# the difference between where the tile is and where it should be. Fails if
# the window is gone. Chained with && rather than relying on set -e, which
# callers that handle the failure turn off.
float_at() {
    niri msg action move-window-to-floating --id "$1" &&
        niri msg action set-window-width --id "$1" "$2" &&
        niri msg action set-window-height --id "$1" 100% &&
        _x=$(niri msg -j windows |
            jq ".[] | select(.id == $1) | .layout.tile_pos_in_workspace_view[0] | floor") &&
        [ -n "$_x" ] &&
        niri msg action move-floating-window --id "$1" -x "$(printf '%+d' $(($3 - _x)))" -y 0
}
