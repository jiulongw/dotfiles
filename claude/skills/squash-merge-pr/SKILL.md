---
name: squash-merge-pr
description: Squash-merge a GitHub pull request under a commit message written for it instead of GitHub's default. A PR with one commit keeps that commit's own message. A PR with several gets one combined message describing the net change, in the repo's commit style. Handles stacked PRs, which need GitHub's async merge API. Use when the user asks to squash-merge a PR, or asks for a squash commit message for one.
argument-hint: "[PR number or URL]"
---

# Squash-merge a PR with a proper commit message

When a PR has several commits, GitHub's default squash message lists every commit, review fixups included. This skill writes the message instead, then merges under it.

When the user asks for this, that is their approval to merge **that** PR, once. If they only asked for the message, write it and stop. Never enable auto-merge.

## 1. Read the PR and check it can merge

```bash
gh pr view <n> --json number,title,body,state,isDraft,baseRefName,headRefOid,mergeable,mergeStateStatus,statusCheckRollup,commits
```

With no number given, use the PR for the current branch (`gh pr view` with no argument).

Stop and report instead of merging if any of these hold:
- The PR is not `OPEN`, or it is a draft.
- `mergeable` is not `MERGEABLE`.
- A required check is failing or still pending.
- `mergeStateStatus` is `BLOCKED`, `BEHIND` or `DIRTY`.

## 2. Learn the repo's commit style

Read the last few squash commits on the base branch: `git fetch origin` and then `git log -5 --format='%B%n=====' origin/<base>`. Match what you see:
- the subject's form, such as Conventional Commits `type(scope): …`;
- whether the subject ends with ` (#<n>)`;
- how long the body runs, and where its lines wrap.

The user's own preferences (memory, CLAUDE.md) on commit messages override what the history shows.

## 3. Write the message

**One commit: use it as it is.** The subject is the commit's `messageHeadline`, plus ` (#<n>)` if the repo uses that suffix and the headline lacks it. The body is the commit's `messageBody`, unchanged, trailers included. Don't rewrite it. If it is plainly a placeholder (`wip`, `fix`, `.`), ask the user instead of guessing.

**Several commits: write one combined message for the change as merged.**
- **Subject:** the PR title, in the repo's subject form, plus ` (#<n>)` if the repo uses it. Change the title only to fit that form.
- **Body:** a short summary of what the final diff does, in the voice of the repo's other squash commits. Base it on the PR description and the commits, and check it against `gh pr diff <n>` when the two disagree.
  - Leave out the history of how the change was made: review rounds, "address comments", fixups, reverts within the PR.
  - Leave out rationale, caveats, and lists of what was not changed. Those belong in the PR or an ADR.
  - Name a migration or a manual step the change needs, if any.
- **Trailers:** keep every distinct `Co-authored-by:` trailer from the commits, once each, after a blank line at the end. Don't add trailers no commit had.

Write the subject and the body to two files in the scratchpad, then check them:
- The subject is one line.
- No body line is longer than the repo's usual wrap width.

## 4. Merge

Pass the head SHA you read in step 1, so that a commit pushed after you read the PR is never merged in unreviewed.

Pass the subject and body as **command substitutions**, never as `@file` or `--body-file`. `$(cat …)` strips the trailing newline. A file passed as-is keeps it, and GitHub then writes an extra blank line between the subject and the body.

**A normal PR:**

```bash
gh pr merge <n> --squash --match-head-commit <head-sha> --subject "$(cat "$SP/subject.txt")" --body "$(cat "$SP/body.txt")"
```

Don't pass `--delete-branch`. It also deletes the local branch, and in a worktree it fails. The repo's own settings decide whether the remote branch is deleted.

**A stacked PR:** `gh pr merge` refuses it, saying it "must be merged using the asynchronous merge REST API". Use the async merge API with the same fields:

```bash
gh api -X PUT repos/<owner>/<repo>/pulls/<n>/merge-async -f merge_method=squash -f sha=<head-sha> -f commit_title="$(cat "$SP/subject.txt")" -f commit_message="$(cat "$SP/body.txt")"
```

That returns `"status":"pending"` with a `uuid`. Read the outcome from `repos/<owner>/<repo>/pulls/<n>/merge-async/<uuid>`, checking a few times a few seconds apart until it reports `merged` or a failure.

Merging a stacked PR also merges every open PR below it in the stack. When the user asks to merge one in the middle of a stack, say so first and confirm.

## 5. Check and report

1. `git fetch origin` and `git log -1 --format='%H%n%B' origin/<base>`. Confirm the commit carries your subject and body exactly, with one blank line between them.
2. If other PRs were based on this one, check each with `gh pr view <child> --json baseRefName,headRefOid`. GitHub retargets them to the base branch, but it may not rebase them: the child's branch can still carry the original, unsquashed commits, so its diff repeats this PR's changes. Tell the user which children need a rebase onto the new base. If a session you can reach owns a child PR, tell that session. Don't rebase or force-push someone else's branch yourself.
3. Report:
   - the merge commit's SHA;
   - the message, in a code block;
   - which children were retargeted or need a rebase.
