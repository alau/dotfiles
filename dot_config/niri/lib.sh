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
    _output=$(workspace_by_id "$_ws" | jq -r '.output')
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

focused_workspace() { niri msg -j workspaces | jq '.[] | select(.is_focused)'; }

# Print workspace $1 (an id) as JSON, or nothing if there's no such
# workspace. $1 can be anything, such as a stale or garbled TASK_ID.
workspace_by_id() {
    niri msg -j workspaces | jq --arg id "$1" '.[] | select((.id | tostring) == $id)'
}

# Focus workspace $1 (an id), on whichever output it's on. By index, not
# name: focus-workspace reads a name like "3" as an index.
focus_workspace_id() {
    _fws=$(workspace_by_id "$1")
    [ -n "$_fws" ] || return 1
    niri msg action focus-monitor "$(printf '%s' "$_fws" | jq -r '.output')" &&
        niri msg action focus-workspace "$(printf '%s' "$_fws" | jq '.idx')"
}

# Run "$@" and move the $2 new windows it opens, matched by app id against
# the regex $3, onto workspace $1. A window opens wherever focus is when it
# maps, which can be seconds later, and you may have moved on by then, so
# each is moved by id without taking you along. The event stream starts
# with every existing window (WindowsChanged), so anything not in that list
# is new. Gives up after 30 seconds.
spawn_onto_workspace() {
    _target=$1 _count=$2 _apps=$3
    shift 3
    timeout 30 niri msg -j event-stream |
        jq --unbuffered -n --arg apps "$_apps" 'foreach inputs as $e ({known: null};
            if $e.WindowsChanged and .known == null then
                {known: [$e.WindowsChanged.windows[].id], out: "ready"}
            elif $e.WindowOpenedOrChanged and .known != null then
                $e.WindowOpenedOrChanged.window as $w
                | if (any(.known[]; . == $w.id) | not)
                     and ($w.app_id // "" | test($apps; "i"))
                  then {known: (.known + [$w.id]), out: $w.id}
                  else .out = null end
            else .out = null end;
            .out | values)' |
        {
            read -r _ready || return 0
            "$@"
            _opened=0
            while [ "$_opened" -lt "$_count" ] && read -r _win; do
                _opened=$((_opened + 1))
                move_onto_workspace "$_win" "$_target"
            done
        }
}

# Move window $1 onto workspace $2, then put focus back where it was:
# moving a window can pull focus along with it. Does nothing if the window
# is already there or the workspace is gone.
move_onto_workspace() {
    _mws=$(workspace_by_id "$2")
    [ -n "$_mws" ] || return 0
    [ "$(niri msg -j windows | jq ".[] | select(.id == $1) | .workspace_id")" != "$2" ] || return 0
    _back_id=$(focused_workspace | jq '.id')
    _back_output=$(focused_workspace | jq -r '.output')
    _mws_output=$(printf '%s' "$_mws" | jq -r '.output')
    if [ "$_mws_output" != "$_back_output" ]; then
        niri msg action move-window-to-monitor --id "$1" "$_mws_output" || true
    fi
    niri msg action move-window-to-workspace --window-id "$1" --focus false \
        "$(printf '%s' "$_mws" | jq '.idx')" || true
    if [ "$(focused_workspace | jq '.id')" != "$_back_id" ]; then
        focus_workspace_id "$_back_id" || true
    fi
}

# Agent marks. ~/.claude/hooks/task-status.sh records what each Claude
# session in a task is doing, and `task.sh render` shows it in the task's
# name as "<mark> <label>": ● when an agent needs you, ◌ while one works.
# An unnamed task shows its id as the label ("● 7").
mark_needs='●'
mark_working='◌'
# One JSON file per session, named <task id>.<session id>. Host sessions
# write here; sandbox VMs write into run folders under the spool, which is
# inside the VM's mount. sandbox.zsh puts the spool in
# $SANDBOX_WORKSPACE/.tasks, so keep the two the same.
task_state_dir="${XDG_RUNTIME_DIR:-/tmp}/tasks"
task_spool="$HOME/repos/.tasks"

# Print the state a workspace name shows: needs, working or none.
name_mark() {
    case "$1" in
        "$mark_needs "*) echo needs ;;
        "$mark_working "*) echo working ;;
        *) echo none ;;
    esac
}

# Print the label in name $1 of task $2: the name without its mark, and
# empty when the mark stands alone in front of the id.
name_label() {
    case "$1" in
        "$mark_needs "* | "$mark_working "*)
            _label=${1#* }
            [ "$_label" = "$2" ] || printf '%s' "$_label" ;;
        *) printf '%s' "$1" ;;
    esac
}

# Print the name for task $3 with state $1 and label $2 (empty = unnamed).
task_name() {
    case "$1" in
        needs) printf '%s %s' "$mark_needs" "${2:-$3}" ;;
        working) printf '%s %s' "$mark_working" "${2:-$3}" ;;
        *) printf '%s' "$2" ;;
    esac
}
