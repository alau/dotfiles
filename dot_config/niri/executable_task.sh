#!/bin/sh
# Tasks: one workspace each, ordered by priority. A task's id is its niri
# workspace id, which holds for the whole session through renames and
# reordering. Terminals started here get it as TASK_ID.
#
# Usage: task.sh new|finish|rename|terminal|attention|render ID|watch
#   new       Prompt for a label and start a task at the bottom, with a
#             terminal and a Firefox window. An empty label leaves the
#             workspace unnamed. A label already in use focuses that task.
#   finish    Close the task's tiled windows and drop its name, so niri
#             removes it, then focus the task above. Floating windows (the
#             pin, Slack) belong to every task and stay open. Worktrees and
#             sandbox VMs are left alone.
#   rename    Prompt for a new label, pre-filled with the current one. An
#             empty label removes it. The agent mark stays.
#   terminal  Open a terminal on the focused task.
#   attention Focus the top task on the focused output whose agent needs
#             you. Nothing happens if that's the current task, or none does.
#   render    Show task ID's agent state in its name (see lib.sh), and
#             notify when it changes to needing you while you're elsewhere.
#   watch     Render tasks as sandbox VMs write their state into the spool,
#             and all of them every 30s, to clear agents that died silently.
#             Unnamed tasks on another screen take a brief trip of focus to
#             get their mark, because niri can't name them from afar.
set -eu

. "${0%/*}/lib.sh"

# Print the workspaces (JSON, one per line) whose label is $1.
labelled() {
    niri msg -j workspaces | jq -c --arg label "$1" --arg n "$mark_needs" --arg w "$mark_working" '
        .[] | select(
            ((.name // "") as $name
             | ($name | ltrimstr("\($n) ") | ltrimstr("\($w) ")) as $rest
             | if $rest != $name and $rest == (.id | tostring) then "" else $rest end)
            == $label)'
}

# Prompt for a label with fuzzel, pre-filled with $2. Fails on Escape.
# fuzzel ignores Enter on an empty prompt when there are no entries, so give
# it one empty, hidden entry: Enter with nothing typed picks it and prints an
# empty label. Typed text matches no entry and is printed as it is.
prompt() {
    printf '\n' | fuzzel --dmenu --prompt "$1" --lines 0 --search "${2:-}"
}

terminal() { niri msg action spawn -- env TASK_ID="$1" kitty --directory "$HOME"; }

# Start a terminal and a Firefox window on task $1.
open_task_windows() {
    terminal "$1"
    niri msg action spawn -- firefox --new-window
}

# Print the recorded states of task $1's agents, one JSON object per line.
# A host session whose claude has exited is deleted on the way.
task_states() {
    for _f in "$task_state_dir/$1".* "$task_spool"/*/"$1".*; do
        [ -f "$_f" ] || continue
        case "$_f" in
            "$task_state_dir"/*)
                _pid=$(jq -r '.pid // empty' "$_f" 2>/dev/null) || _pid=
                if [ -n "$_pid" ] && ! kill -0 "$_pid" 2>/dev/null; then
                    rm -f "$_f"
                    continue
                fi ;;
        esac
        jq -c . "$_f" 2>/dev/null || true
    done
}

# Delete every recorded state of task $1.
forget() {
    rm -f "$task_state_dir/$1".* "$task_spool"/*/"$1".* 2>/dev/null || true
}

# Run a command with workspace $1's (JSON) output focused, then focus back.
on_output_of() {
    _to=$(printf '%s' "$1" | jq -r '.output'); shift
    _from=$(focused_workspace | jq -r '.output')
    [ "$_to" = "$_from" ] || niri msg action focus-monitor "$_to" || true
    "$@" || true
    [ "$_to" = "$_from" ] || niri msg action focus-monitor "$_from" || true
}

# Rename workspace $1 (JSON) to $2; empty unnames it. niri refers to a
# workspace by name, or by index on the focused output only, so an unnamed
# workspace elsewhere takes a brief trip of focus to its output. A name of
# only digits would read as an index, so it goes by index too.
set_name() {
    _old=$(printf '%s' "$1" | jq -r '.name // ""')
    case "$_old" in
        *[!0-9]*) ;;
        *) _old= ;;
    esac
    if [ -n "$_old" ] && [ -n "$2" ]; then
        niri msg action set-workspace-name --workspace "$_old" "$2"
    elif [ -n "$_old" ]; then
        niri msg action unset-workspace-name "$_old"
    elif [ -n "$2" ]; then
        on_output_of "$1" niri msg action set-workspace-name \
            --workspace "$(printf '%s' "$1" | jq '.idx')" "$2"
    else
        on_output_of "$1" niri msg action unset-workspace-name "$(printf '%s' "$1" | jq '.idx')"
    fi
}

# Notify that task $1 with label $2 needs you, because of state $3 (JSON).
# A click focuses the task. notify-send waits for the click, so it runs in
# the background, letting go of the render lock and the caller's output.
notify() {
    _title=${2:-task $1}
    _body=$(printf '%s' "$3" | jq -r '
        ({done: "Done", permission: "Needs permission", question: "Has a question"}[.reason // ""] // "Needs you")
        + (if (.message // "") != "" then ": " + (.message | .[0:200]) else "" end)')
    (
        _action=$(notify-send --app-name=Tasks --action=default=Open "$_title" "$_body") &&
            [ "$_action" = default ] && focus_workspace_id "$1"
    ) 9>&- </dev/null >/dev/null 2>&1 &
}

render() {
    ws=$(workspace_by_id "$1")
    if [ -z "$ws" ]; then
        forget "$1"
        return 0
    fi
    states=$(task_states "$1" | jq -s '.')
    want=$(printf '%s' "$states" | jq -r '
        if any(.[]; .state == "needs") then "needs"
        elif any(.[]; .state == "working") then "working"
        else "none" end')
    name=$(printf '%s' "$ws" | jq -r '.name // ""')
    [ "$want" != "$(name_mark "$name")" ] || return 0
    label=$(name_label "$name" "$1")
    set_name "$ws" "$(task_name "$want" "$label" "$1")"
    if [ "$want" = needs ] && [ "$(printf '%s' "$ws" | jq '.is_focused')" != true ]; then
        notify "$1" "$label" "$(printf '%s' "$states" |
            jq -c '[.[] | select(.state == "needs")] | max_by(.time // 0)')"
    fi
}

# Render every task that has recorded states or shows a mark, after
# sweeping the run folders of sandbox.zsh shells that died before removing
# their own (run-<shell pid>-<random>).
render_all() {
    for _run in "$task_spool"/run-*; do
        [ -d "$_run" ] || continue
        _pid=${_run##*/run-}
        _pid=${_pid%%-*}
        kill -0 "$_pid" 2>/dev/null || rm -rf -- "$_run"
    done
    {
        for _f in "$task_state_dir"/* "$task_spool"/*/*; do
            _f=${_f##*/}
            case "$_f" in [0-9]*.*) echo "${_f%%.*}" ;; esac
        done
        niri msg -j workspaces | jq --arg n "$mark_needs" --arg w "$mark_working" '
            .[] | select((.name // "") | startswith("\($n) ") or startswith("\($w) ")) | .id'
    } | sort -u | while read -r _id; do
        "$0" render "$_id" || true
    done
}

# Take the render lock for the rest of the script, so a hook and the
# watcher can't both see a mark change and notify twice, and a rename can't
# write back a mark that changed while its prompt was open.
lock() {
    mkdir -p "$task_state_dir"
    exec 9>"$task_state_dir/.lock"
    flock 9
}

case "${1:-}" in
    new)
        label=$(prompt 'new task: ') || exit 0
        if [ -n "$label" ]; then
            task=$(labelled "$label" | jq -s '.[0].id // empty')
            if [ -n "$task" ]; then
                focus_workspace_id "$task"
                exit
            fi
        fi
        # niri always keeps an empty workspace at the bottom of each output.
        output=$(focused_workspace | jq -r '.output')
        bottom=$(niri msg -j workspaces |
            jq --arg o "$output" '[.[] | select(.output == $o) | .idx] | max')
        niri msg action focus-workspace "$bottom"
        task=$(focused_workspace | jq '.id')
        # Nothing left over from an old workspace with this id may mark it.
        forget "$task"
        if [ -n "$label" ]; then
            niri msg action set-workspace-name "$label"
        fi
        spawn_onto_workspace "$task" 2 'kitty|firefox' open_task_windows "$task"
        ;;
    finish)
        ws=$(focused_workspace)
        id=$(printf '%s' "$ws" | jq '.id')
        forget "$id"
        niri msg -j windows |
            jq ".[] | select(.workspace_id == $id and (.is_floating | not)) | .id" |
            while read -r win; do
                niri msg action close-window --id "$win"
            done
        niri msg action unset-workspace-name
        # The top task has none above it, so go to the one below instead.
        if [ "$(printf '%s' "$ws" | jq '.idx')" = 1 ]; then
            niri msg action focus-workspace-down
        else
            niri msg action focus-workspace-up
        fi
        ;;
    rename)
        ws=$(focused_workspace)
        id=$(printf '%s' "$ws" | jq '.id')
        current=$(name_label "$(printf '%s' "$ws" | jq -r '.name // ""')" "$id")
        label=$(prompt 'rename task: ' "$current") || exit 0
        [ "$label" != "$current" ] || exit 0
        lock
        # The mark may have changed while the prompt was open.
        name=$(workspace_by_id "$id" | jq -r '.name // ""')
        if [ -n "$label" ] && [ -n "$(labelled "$label")" ]; then
            exit 0
        fi
        new=$(task_name "$(name_mark "$name")" "$label" "$id")
        if [ -n "$new" ]; then
            niri msg action set-workspace-name "$new"
        else
            niri msg action unset-workspace-name
        fi
        ;;
    terminal)
        terminal "$(focused_workspace | jq '.id')"
        ;;
    attention)
        ws=$(focused_workspace)
        idx=$(niri msg -j workspaces | jq --arg o "$(printf '%s' "$ws" | jq -r '.output')" \
            --arg n "$mark_needs" '
            [.[] | select(.output == $o and ((.name // "") | startswith("\($n) ")))]
            | min_by(.idx) | .idx // empty')
        if [ -n "$idx" ] && [ "$idx" != "$(printf '%s' "$ws" | jq '.idx')" ]; then
            niri msg action focus-workspace "$idx"
        fi
        ;;
    render)
        case "${2:-}" in
            '' | *[!0-9]*) echo "usage: $0 render ID" >&2; exit 2 ;;
        esac
        lock
        render "$2"
        ;;
    watch)
        mkdir -p "$task_spool"
        ( while :; do render_all; sleep 30; done ) &
        trap 'kill $! 2>/dev/null' EXIT
        inotifywait -m -r -q -e close_write,moved_to,delete --format '%f' "$task_spool" |
            while read -r f; do
                case "$f" in
                    [0-9]*.*) "$0" render "${f%%.*}" || true ;;
                esac
            done
        ;;
    *)
        echo "usage: $0 new|finish|rename|terminal|attention|render ID|watch" >&2
        exit 2
        ;;
esac
