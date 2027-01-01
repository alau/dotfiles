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

focused_workspace() { niri msg -j workspaces | jq '.[] | select(.is_focused)'; }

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

# Start a terminal and a Firefox window on task $1. A window opens wherever
# focus is when it maps, and Firefox can take a few seconds, so switching
# task meanwhile would strand it there. Instead, watch for the two windows and
# move each onto the task by id. The event stream starts with every existing
# window (WindowsChanged), so anything not in that list is new. Gives up
# after 30 seconds.
start_task_windows() {
    timeout 30 niri msg -j event-stream |
        jq --unbuffered -n 'foreach inputs as $e ({known: null};
            if $e.WindowsChanged and .known == null then
                {known: [$e.WindowsChanged.windows[].id], out: "ready"}
            elif $e.WindowOpenedOrChanged and .known != null then
                $e.WindowOpenedOrChanged.window as $w
                | if (any(.known[]; . == $w.id) | not)
                     and ($w.app_id // "" | test("kitty|firefox"; "i"))
                  then {known: (.known + [$w.id]), out: $w.id}
                  else .out = null end
            else .out = null end;
            .out | values)' |
        {
            read -r _ready || return 0
            terminal "$1"
            niri msg action spawn -- firefox --new-window
            opened=0
            while [ "$opened" -lt 2 ] && read -r win; do
                opened=$((opened + 1))
                task=$(niri msg -j workspaces | jq ".[] | select(.id == $1)")
                [ -n "$task" ] || continue
                here=$(niri msg -j windows | jq ".[] | select(.id == $win) | .workspace_id")
                [ "$here" != "$1" ] || continue
                # Moving a window can pull focus along with it, so note
                # where you are and go back there afterwards.
                back=$(focused_workspace)
                task_output=$(printf '%s' "$task" | jq -r '.output')
                if [ "$task_output" != "$(printf '%s' "$back" | jq -r '.output')" ]; then
                    niri msg action move-window-to-monitor --id "$win" "$task_output" || true
                fi
                niri msg action move-window-to-workspace --window-id "$win" --focus false \
                    "$(printf '%s' "$task" | jq '.idx')" || true
                if [ "$(focused_workspace | jq '.id')" != "$(printf '%s' "$back" | jq '.id')" ]; then
                    niri msg action focus-monitor "$(printf '%s' "$back" | jq -r '.output')" || true
                    niri msg action focus-workspace "$(printf '%s' "$back" | jq '.idx')" || true
                fi
            done
        }
}

case "${1:-}" in
    new)
        label=$(prompt 'new task: ') || exit 0
        if [ -n "$label" ] && named "$label"; then
            # By index, not name: focus-workspace reads "3" as an index.
            task=$(niri msg -j workspaces | jq --arg name "$label" '.[] | select(.name == $name)')
            niri msg action focus-monitor "$(printf '%s' "$task" | jq -r '.output')"
            niri msg action focus-workspace "$(printf '%s' "$task" | jq '.idx')"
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
        start_task_windows "$(focused_workspace | jq '.id')"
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
