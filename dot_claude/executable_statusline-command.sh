#!/usr/bin/env bash
# Status line: claude-powerline, but with the directory segment showing the
# Current Worktree instead of the session's cwd.
#
# Current Worktree: the Child Repo worktree (~/repos/<repo>/<branch>) that the
# session most recently changed, through an Edit/Write/NotebookEdit path or a
# Bash command that works in it (cd, pushd, -C, --directory, --prefix). Merely
# mentioning a path (ls, grep, heredocs) doesn't count. Default-branch
# worktrees (main, master) are only read from, so they don't count. It is
# shown as <repo>/<branch>. Sessions that haven't changed one show the cwd as
# before.

# No -e: the status line should always render, falling back to the cwd.
set -uo pipefail

input=$(cat)
transcript=$(jq -r '.transcript_path // empty' <<<"$input")

TOOLS='Edit|Write|NotebookEdit|Bash'

# Candidates come out newest first, as <repo>/<branch>. Any "/repos/<a>/<b>"
# in an edited path matches, but in a Bash command only one that follows a
# directory-changing word or flag. The .git check below keeps only real
# worktrees under ~/repos.
# Lines are parsed with fromjson? so one malformed or half-written line
# doesn't end the search.
CANDIDATES='
  fromjson? // empty
  | select(.type == "assistant")
  | [.message.content[]?
     | select(.type == "tool_use" and (.name | test("^(" + $tools + ")$")))]
  | reverse[]
  | "/repos/([^/\\s\"'\''`;|&()]+)/([^/\\s\"'\''`;|&()]+)" as $worktree
  | if .name == "Bash" then
      .input.command // ""
      | [scan("(?:\\b(?:cd|pushd)|(?:^|\\s)-C|--directory|--prefix)[=\\s]+[\"'\'']?[^\\s\"'\'']*" + $worktree)]
    else
      .input.file_path // .input.notebook_path // ""
      | [scan($worktree)]
    end
  | reverse[]
  | select(.[1] | test("^(main|master)$") | not)
  | "\(.[0])/\(.[1])"'

current_worktree() {
  [ -r "$transcript" ] || return
  # Newest first; stop at the first candidate that is a real worktree.
  tac "$transcript" \
    | grep -E "\"name\":\"($TOOLS)\"" \
    | grep -F '/repos/' \
    | jq -rR --arg tools "$TOOLS" "$CANDIDATES" \
    | while read -r candidate; do
        if [ -f "$HOME/repos/$candidate/.git" ]; then
          echo "$candidate"
          break
        fi
      done
}

worktree=$(current_worktree)

if [ -n "$worktree" ]; then
  input=$(jq --arg wt "$worktree" '
    .cwd = $wt
    | .workspace.current_dir = $wt
    | del(.workspace.project_dir, .worktree)' <<<"$input")
fi

exec claude-powerline <<<"$input"
