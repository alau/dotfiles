#!/bin/sh
# Tasks: one workspace each, ordered by priority. A task's id is its niri
# workspace id, which holds for the whole session through renames and
# reordering. Terminals started here get it as TASK_ID.
#
# Usage: task.sh new|finish|rename|terminal
#   new       Prompt for a label and start a task at the bottom, with a
#             terminal and a Firefox window. An empty label leaves the
#             workspace unnamed. A label already in use focuses that task.
#   finish    Close the task's tiled windows and drop its name, so niri
#             removes it, then focus the task above. Floating windows (the
#             pin, Slack) belong to every task and stay open. Worktrees and
#             sandbox VMs are left alone.
#   rename    Prompt for a new label, pre-filled with the current one. An
#             empty label removes the name.
#   terminal  Open a terminal on the focused task.
set -eu

. "${0%/*}/lib.sh"

# True if a workspace is named $1.
named() {
    [ "$(niri msg -j workspaces | jq --arg name "$1" 'any(.[]; .name == $name)')" = true ]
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

case "${1:-}" in
    new)
        label=$(prompt 'new task: ') || exit 0
        if [ -n "$label" ] && named "$label"; then
            focus_workspace_id "$(niri msg -j workspaces |
                jq --arg name "$label" '.[] | select(.name == $name) | .id')"
            exit
        fi
        # niri always keeps an empty workspace at the bottom of each output.
        output=$(focused_workspace | jq -r '.output')
        bottom=$(niri msg -j workspaces |
            jq --arg o "$output" '[.[] | select(.output == $o) | .idx] | max')
        niri msg action focus-workspace "$bottom"
        if [ -n "$label" ]; then
            niri msg action set-workspace-name "$label"
        fi
        task=$(focused_workspace | jq '.id')
        spawn_onto_workspace "$task" 2 'kitty|firefox' open_task_windows "$task"
        ;;
    finish)
        ws=$(focused_workspace)
        id=$(printf '%s' "$ws" | jq '.id')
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
        current=$(focused_workspace | jq -r '.name // ""')
        label=$(prompt 'rename task: ' "$current") || exit 0
        if [ -z "$label" ]; then
            niri msg action unset-workspace-name
        elif [ "$label" != "$current" ] && ! named "$label"; then
            niri msg action set-workspace-name "$label"
        fi
        ;;
    terminal)
        terminal "$(focused_workspace | jq '.id')"
        ;;
    *)
        echo "usage: $0 new|finish|rename|terminal" >&2
        exit 2
        ;;
esac
