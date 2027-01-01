#!/bin/sh
# The default browser: opens links in the Firefox window of the task they
# came from. The task is $TASK_ID when the link comes from a task's
# terminal (Claude Code, gh, a click in kitty), otherwise the focused task
# (Slack, the pin). Floating windows sit on every task, so a floating
# Firefox is nobody's and isn't used. Firefox puts a link in its most recently used window,
# so focus the task's Firefox window first: the one used last, or the
# oldest if niri doesn't say. A task without one gets a new window.
# Outside niri, links go straight to Firefox.
#
# Usage: link.sh URL...
set -eu

[ -n "${NIRI_SOCKET:-}" ] || exec firefox "$@"

. "${0%/*}/lib.sh"

task=$(workspace_by_id "${TASK_ID:-}" | jq '.id')
[ -n "$task" ] || task=$(focused_workspace | jq '.id')
# No task to go by (no workspace is focused): just open the link.
[ -n "$task" ] || exec firefox "$@"

win=$(niri msg -j windows | jq --argjson ws "$task" '
    [.[] | select(.workspace_id == $ws and (.is_floating | not)
        and (.app_id // "" | test("firefox"; "i")))]
    | sort_by([.focus_timestamp.secs // -1, .focus_timestamp.nanos // 0, -.id])
    | last | .id // empty')

if [ -z "$win" ]; then
    # Go to the task so the window opens there; if you move on before it
    # maps, it's moved back onto the task.
    focus_workspace_id "$task" || true
    spawn_onto_workspace "$task" 1 firefox \
        niri msg action spawn -- firefox --new-window "$@" >/dev/null 2>&1 &
    exit
fi

niri msg action focus-window --id "$win"
# Firefox only learns that the window is now the most recent once the focus
# reaches it, so wait for niri to report it focused, then a moment more.
tries=0
while [ "$(niri msg -j focused-window | jq '.id')" != "$win" ] && [ "$tries" -lt 20 ]; do
    sleep 0.05
    tries=$((tries + 1))
done
sleep 0.1
exec firefox "$@"
