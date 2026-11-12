---
name: triage
description: Triage review comments on the current branch's PR, then reply, fix and update the description.
disable-model-invocation: true
allowed-tools: Bash(git branch --show-current), Bash(git remote get-url:*), mcp__sandbox-github__find_pull_requests, mcp__sandbox-github__get_pull_request, mcp__sandbox-github__list_pr_review_comments, mcp__sandbox-github__add_comment, mcp__sandbox-github__resolve_pr_comment, mcp__sandbox-github__update_pull_request
---

## Context

- Branch: !`git branch --show-current`
- Remote: !`git remote get-url origin`

## Tools

GitHub is reachable only through the `mcp__sandbox-github__*` tools. They are deferred, so load them first:
`ToolSearch` with `select:mcp__sandbox-github__find_pull_requests,mcp__sandbox-github__get_pull_request,mcp__sandbox-github__list_pr_review_comments,mcp__sandbox-github__add_comment,mcp__sandbox-github__resolve_pr_comment,mcp__sandbox-github__update_pull_request`.

## 1. Find the PR

If the user named a PR number, use it. Otherwise, call `find_pull_requests` with `mode: "list"`, `state: "all"`, `limit: 100` and `repo: "<owner>/<repo>"` taken from the remote. List mode is the one that finds the branch, whoever opened the PR.
Pick the PR whose `headRefName` equals the branch, and prefer an open one. If none matches, tell the user and stop.

## 2. Fetch the review

- `get_pull_request` returns the body, `author.login` and top-level reviews.
- `list_pr_review_comments` returns `review_threads`. Each thread's `id` is what you resolve. Each comment in `comments.nodes` has a `databaseId`, which is what you reply to.

## 3. Triage

Triage the comments by copilot (skip its suppressed comments) and alau, the user.

1. **Categorize** each comment as one of:
   - **Must fix**: Blocking issues, bugs, security concerns
   - **Should fix**: Code quality, style, best practices
   - **Consider**: Non-blocking suggestions, nitpicks
   - **Question**: Clarification requests from reviewers
   - **Resolved**: Already addressed
   - **Incorrect**: Based on an incorrect understanding
2. **Summarize** the overall state of the PR review.
3. **Plan** how to resolve the comments: push fixes to the PR, update the PR description, and reply to each comment. Ask the user, per thread, whether to resolve it after replying.

Present the triage as a structured list grouped by category, with links to each thread. Then wait for the user to approve the plan.

## 4. Act on the approved plan

**Replies:** `add_comment` with `target: "review_comment"` and `comment_id` set to the comment's `databaseId`. The tool prefixes the body with `[claude]` itself, so write the body without a prefix.
An HTTP 422 "Validation Failed" here means the comment sits in the user's pending (unsubmitted) review. Stop, ask the user to submit their review, and post once they confirm.

**Resolving:** `resolve_pr_comment` with `thread_id` set to the thread's `id`, only for threads the user chose to resolve.

**Description:** describe what the branch changes as a whole, for a reader who never saw the review. Leave out how the PR evolved.
`update_pull_request` edits only PRs the user opened. When `author.login` isn't `alau`, write the full body to `/home/alau/repos/handoffs/<repo>/pr-<number>-body.md` instead, and give the user that path.
