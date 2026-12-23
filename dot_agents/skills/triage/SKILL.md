---
name: triage
description: Triage review comments on a PR, then reply, fix and update the description.
disable-model-invocation: true
allowed-tools: Bash(git -C * branch --show-current), Bash(git -C * remote get-url origin), mcp__sandbox-github__find_pull_requests, mcp__sandbox-github__get_pull_request, mcp__sandbox-github__list_pr_review_comments, mcp__sandbox-github__add_comment, mcp__sandbox-github__resolve_pr_comment, mcp__sandbox-github__update_pull_request
---

## Tools

GitHub is reachable only through the `mcp__sandbox-github__*` tools. They are deferred, so load them first:
`ToolSearch` with `select:mcp__sandbox-github__find_pull_requests,mcp__sandbox-github__get_pull_request,mcp__sandbox-github__list_pr_review_comments,mcp__sandbox-github__add_comment,mcp__sandbox-github__resolve_pr_comment,mcp__sandbox-github__update_pull_request`.

## 1. Find the PR

Sessions usually start in a Home Repo and do their work in a Child Repo worktree, so the session's cwd rarely holds the PR. Take the first source that yields a PR:

1. **Arguments:** a PR URL or `<owner>/<repo>#<number>`.
2. **Conversation:** the PR this session opened, pushed to or discussed.
3. **Worktree:** the Child Repo worktree this session has been editing and committing in. Read its branch with `git -C <worktree> branch --show-current` and its repo with `git -C <worktree> remote get-url origin`. When the session did no work outside its cwd, the cwd is that worktree.
4. **Ask** the user which PR to triage.

For a branch from source 3, call `find_pull_requests` with `mode: "list"`, `state: "all"`, `limit: 100` and `repo: "<owner>/<repo>"` from that remote. List mode is the one that finds the branch, whoever opened the PR. Pick the PR whose `headRefName` equals the branch, and prefer an open one. If none matches, tell the user and stop.

Name the PR you picked, as `<owner>/<repo>#<number>`, before fetching it.

## 2. Fetch the review

- `get_pull_request` returns the body, top-level reviews and `editable`, with `editRefusal` giving the reason when it's false.
- `list_pr_review_comments` returns `review_threads`. Each thread's `id` is what you resolve. Each comment in `comments.nodes` has a `databaseId`, which is what you reply to.

## 3. Triage

Triage the comments by `copilot` (skip its suppressed comments), `abstraction-com` and `alau`, the user.

1. **Categorize** each comment as one of:
   - **Must fix**: Blocking issues, bugs, security concerns
   - **Should fix**: Code quality, style, best practices
   - **Consider**: Non-blocking suggestions, nitpicks
   - **Question**: Clarification requests from reviewers
   - **Resolved**: Already addressed
   - **Incorrect**: Based on an incorrect understanding
2. **Summarize** the overall state of the PR review.
3. **Plan** how to resolve the comments: push fixes to the PR, update the PR description, and reply to each comment. Ask the user, per thread, whether to resolve it after replying. When `editable` is false, include the `editRefusal` so the user can fix it before approving.

Present the triage as a structured list grouped by category, with links to each thread. Then wait for the user to approve the plan.

## 4. Act on the approved plan

**Replies and resolves** run strictly in sequence, one thread at a time:

1. Reply with `add_comment`, `target: "review_comment"` and `comment_id` set to the comment's `databaseId`. The tool prefixes the body with `[claude]` itself, so write the body without a prefix.
2. Once that reply has returned success, and only for threads the user chose to resolve, call `resolve_pr_comment` with `thread_id` set to the thread's `id`.

A thread is resolved only after its reply is confirmed posted, so each `resolve_pr_comment` call goes in a later batch than its `add_comment`.
An HTTP 422 "Validation Failed" from `add_comment` means the comment sits in the user's pending (unsubmitted) review. Stop all replies and resolves, ask the user to submit their review, and resume once they confirm.

**Description:** describe what the branch changes as a whole, for a reader who never saw the review. Leave out how the PR evolved.
Pass the full rewritten body to `update_pull_request`, even when `editable` was false in step 2, since it may have changed. When it refuses, write the body to `/home/alau/repos/handoffs/<repo>/pr-<number>-body.md` instead, and give the user that path and the reason for the refusal.
