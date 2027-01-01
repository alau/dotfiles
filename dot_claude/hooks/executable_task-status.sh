#!/bin/sh
# Claude Code hook, for every event settings.json sends it: records what this
# session is doing, so niri can mark its task (see ~/.config/niri/lib.sh).
#
#   needs    Stop, or a Notification asking for permission or an answer
#   working  UserPromptSubmit, PreToolUse, PostToolUse
#   (gone)   SessionEnd
#
# On the host (NIRI_SOCKET) the state goes to $XDG_RUNTIME_DIR/tasks and the
# task is rendered at once. In a sandbox VM, sandbox.zsh sets TASK_SPOOL to a
# folder shared with the host, and the host's `task.sh watch` renders from
# there. Outside a task it does nothing. It always exits 0: a broken hook
# must never get in Claude's way.

case "${TASK_ID:-}" in '' | *[!0-9]*) exit 0 ;; esac
command -v jq >/dev/null 2>&1 || exit 0
if [ -n "${NIRI_SOCKET:-}" ]; then
    dir="${XDG_RUNTIME_DIR:-/tmp}/tasks"
elif [ -n "${TASK_SPOOL:-}" ]; then
    dir=$TASK_SPOOL
else
    exit 0
fi

input=$(cat)
field() { printf '%s' "$input" | jq -r "$1 // empty" 2>/dev/null; }
session=$(field .session_id | tr -cd 'A-Za-z0-9-')
[ -n "$session" ] || exit 0
file="$dir/$TASK_ID.$session"

render() {
    [ -n "${NIRI_SOCKET:-}" ] || return 0
    "$HOME/.config/niri/task.sh" render "$TASK_ID" </dev/null >/dev/null 2>&1
}

reason= message=
case "$(field .hook_event_name)" in
    UserPromptSubmit | PreToolUse | PostToolUse)
        state=working
        # Every tool call lands here; only a change is worth a write.
        [ "$(jq -r .state "$file" 2>/dev/null)" != working ] || exit 0 ;;
    Stop)
        state=needs reason=done message=$(field .last_assistant_message) ;;
    Notification)
        state=needs message=$(field .message)
        case "$(field .notification_type)" in
            permission_prompt) reason=permission ;;
            elicitation_dialog) reason=question ;;
            *) exit 0 ;;
        esac ;;
    SessionEnd)
        rm -f "$file"
        render
        exit 0 ;;
    *) exit 0 ;;
esac

# On the host, the claude process this session lives in, so render can drop
# the state once it's gone without a SessionEnd. Hooks run through a shell,
# so look a few parents up.
pid=
if [ -n "${NIRI_SOCKET:-}" ]; then
    p=$PPID
    for _ in 1 2 3 4; do
        if [ "$(cat "/proc/$p/comm" 2>/dev/null)" = claude ]; then
            pid=$p
            break
        fi
        p=$(ps -o ppid= -p "$p" 2>/dev/null | tr -d ' ')
        [ -n "$p" ] || break
    done
fi

mkdir -p "$dir" 2>/dev/null || exit 0
# Written aside and moved in, so readers never see half a file.
tmp="$dir/.$TASK_ID.$session.tmp"
jq -n --arg state "$state" --arg reason "$reason" --arg message "$message" \
    --arg pid "$pid" '{state: $state, reason: $reason, message: ($message | .[0:500]),
        time: now, pid: ($pid | tonumber? // null)}' >"$tmp" 2>/dev/null &&
    mv -f "$tmp" "$file" 2>/dev/null
render
exit 0
