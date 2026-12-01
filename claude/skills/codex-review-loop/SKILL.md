---
name: codex-review-loop
description: Have OpenAI's codex CLI review the current branch against its base, then verify every finding, fix the well-scoped ones, push back on nits, record design changes as tech debt, and have codex re-verify the fixes in the same codex session. Repeat until it finds nothing new, stopping after about 6 rounds. Use when the user asks for a codex review, a "second opinion from codex", or to "run the codex review loop" on a branch or PR.
argument-hint: "[model=gpt-6.2-sol] [effort=high] [base=origin/main] [rounds=6] [extra context]"
---

# Codex review loop

Codex reviews the branch read-only. You check every finding yourself and fix the real ones. Codex then verifies those fixes in the same session, so it keeps its numbering and context. Codex is a reviewer, not an authority. A finding is real only after you have checked it against the code.

## Defaults (override from `$ARGUMENTS`)

| Setting | Default | Notes |
|---|---|---|
| model | `gpt-6.2-sol` | "Sol 6.2" means this model |
| effort | `high` | passed as `-c model_reasoning_effort='"high"'` |
| base | the PR's base branch, else `origin/main` | run `git fetch origin` first so the base is current |
| rounds | 6 verify rounds after the first review | then stop and ask the user |

## Before the first round

1. **Check codex.** Run `codex --version` and `codex exec --help` to confirm the flags. Never print, cat or quote `~/.codex/config.toml`, which can hold an API key.
2. **Make the branch reviewable.** Commit all work (codex reviews `git diff <base>...HEAD`), then confirm that the project's checks and test suite pass. Codex is told not to run them, so their results have to be true. If they haven't been run, run them first.
3. **Pick a scratch directory** for prompts and output: the session's scratchpad if it has one, otherwise `mktemp -d`. Call it `$SP` below and give it as an absolute path.

## Round 1: the review prompt

Write `$SP/review-prompt.md`. The reviews were good because codex knew the intent and the settled decisions. Without them, it spends its findings on choices that were deliberate. Fill in every section:

```markdown
Review the changes on this branch against `<base>` (`git diff <base>...HEAD`): <one line: what the change is, which package>. Read `<AGENTS.md / CLAUDE.md>` first for repo conventions.

Do NOT run the test suite, the type/lint check, or other long commands: they already pass (<exact results, e.g. "full suite 10053 pass / 0 fail, check clean, migration drift clean">). Read code; run small targeted commands only if you need to confirm a behaviour.

## What the change is meant to do
<The behaviour and its guarantees, as bullets, with the concrete numbers: limits, timeouts, retry schedule, ordering and delivery promises.>

Key files: <paths, with the functions that matter>. Tests: <paths>. Docs/contracts: <paths, saying which must match the code exactly>.

## Decisions already made (challenge them only if they cause a real bug or a contract a consumer cannot rely on)
- <Owner decisions: say "not up for review".>
- <Design choices, each with its one-line reason.>
- Out of scope: <the later work, known debt>.

## What I want from you
Correctness bugs, concurrency/ordering/durability holes (<platform-specific: e.g. alarm semantics, eviction, crash between steps, races>), broken guarantees, places where <the contract doc> promises something the code does not do, and test gaps that hide a real bug. Skip style nits.

Output: a numbered list of findings, each with severity (P1 = real bug / broken promise, P2 = likely bug or misleading contract, P3 = minor), `file:line`, the concrete scenario that breaks, and a suggested fix. If you find nothing at a severity, say so. End with a one-line verdict.
```

Run it **in the background** (`run_in_background: true`). A high-effort review takes about 4–10 minutes. Wait for the completion notification; do not poll.

```bash
codex exec -m <model> -c model_reasoning_effort='"<effort>"' -s read-only -C "<repo dir>" -o "$SP/review-1.md" - < "$SP/review-prompt.md" > "$SP/review-1.log" 2>&1; echo "exit=$?"
```

- `-o` writes only codex's final answer. Read that file, not the log: the log runs to thousands of lines.
- Get the session id from the log to resume it later: `rg -m1 'session id:' "$SP/review-1.log"`.

## Triage every finding

Open the cited code and trace the scenario yourself before you accept it. Sort each finding into one of these:

- **Real and well-scoped.** Fix it. Add a test that reproduces the scenario. Revert the fix once and check that the test fails, then restore the fix. Mention that mutation check to codex: it is evidence codex cannot produce itself.
- **Real, but it needs a design or architecture change.** Do not fix it now. Record it as tech debt where the project keeps such notes: the PR description, an ADR's "not built" section, or a TODO the repo's conventions allow. Say where you recorded it. Ask the user if there is no obvious place.
- **Real, but only the docs or contract overstate it.** Fix the words so they promise exactly what the code does. Codex often found that a contract was too strong rather than that the code was wrong.
- **Not real, or a nit.** Push back with the concrete reason: the invariant that rules it out, the decision it contradicts, or why it doesn't matter. Don't change code to placate a reviewer.

When codex declines a push-back and gives a concrete scenario, re-check honestly. In past runs it was sometimes right, for example about a narrow window that a one-line guard closed.

Then put the round's fixes in **one commit** (`fix: review round N`, following the repo's commit style). Re-run the project's checks and the affected tests. Run the full suite again only if the fixes touched shared behaviour. **Do not push the commit.** Every push to a PR runs the full CI suite, and codex reviews the local branch, so it doesn't need the push. Keep each round's commit local and push them all once, after the loop ends (see "After the loop").

## Rounds 2+: the verify prompt

Resume the **same** codex session from the **same directory**. `resume` filters sessions by cwd and takes neither `-s` nor `-C`, so set the sandbox with `-c` and `cd` first:

```bash
cd "<repo dir>" && codex exec resume <session-id> -m <model> -c model_reasoning_effort='"<effort>"' -c sandbox_mode='"read-only"' -o "$SP/review-<n>.md" - < "$SP/verify-<n-1>.md" > "$SP/review-<n>.log" 2>&1; echo "exit=$?"
```

Write `$SP/verify-<n-1>.md` with one line per finding, using codex's own numbering:

```markdown
Round <n-1> is one commit, `<sha>` (`git show <sha>`), on top of `<previous sha>`. Verify each fix and look for anything the fixes broke. Do not run the suite or the check: both pass (<results; "each new test fails with its fix reverted">).

1. <P1 short name> — fixed: <what changed, in which function; the test's name>.
2. <P2 short name> — not changed, pushing back: <reason>.
3. <P2 short name> — recorded as tech debt in <where>: <why it is a design change>.
4. <P2 short name> — contract fixed: <the new wording, in a sentence>.

Answer per item VERIFIED / NOT FIXED (with why), whether you accept the push-backs on <items>, then any NEW findings in the same format (severity, file:line, scenario, fix). Keep to real bugs or broken promises; skip nits. End with a one-line verdict.
```

- **Always ask for "anything the fixes broke".** Fixes caused new findings in past runs. For example, a retry fix kept an instance alive and so blocked the cold-start recovery path.
- **Narrow the ask as rounds go on.** From round 3, ask for "only NEW P1/P2 findings in this branch's code, not pre-existing behaviour elsewhere, or 'none'". Otherwise each round turns up fresh P3s.
- Then triage, fix and commit as above, and loop.

## When to stop

Stop when any of these happens:

- **Codex verifies every fix and reports no new P1/P2** (for example, "Ready to ship"). You're done.
- **Only nits are left, or findings swing back and forth** between rounds. Stop and give your reasons.
- **The round limit is reached** (default: 6 verify rounds). Stop and ask the user whether to continue. List what is still open and how serious each item is.
- **A finding needs a decision only the user can make**, such as changing an owner's decision or the scope. Ask the user. If the rest of the loop doesn't depend on that finding, keep going.

## After the loop: push once

Push only when the loop is over: codex has signed off, or you stopped and the user doesn't want more rounds. Then push all the rounds' commits in one push, so CI runs once instead of once per round. Push only if the branch already tracks a remote or the user said to.

While you wait for the user's answer at the round limit or on a decision only they can make, don't push: the loop isn't over. Push mid-loop only if the user asks for it.

## Report

Give the user, and the PR description if one exists:

- **Rounds:** how many, with findings per round, and codex's final verdict quoted.
- **Fixed:** each item, plus the commit sha for each round.
- **Push:** whether the commits were pushed, and to which branch. If not, say why.
- **Pushed back on:** each item, and whether codex accepted.
- **Recorded as tech debt:** each item, and where it is recorded.
- **Not verified:** behaviour no local test can show, such as a runtime's real semantics or an external service. Codex often cites documentation for those, so say it was cited, not tested.

Never merge, deploy, or enable auto-merge as part of this loop.
