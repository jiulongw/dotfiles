---
name: codex-review-loop
description: Have OpenAI's codex CLI review the current branch against its base, then verify every finding, fix the ones worth fixing, push back on nits, record rare cases and design changes as debt, and have codex verify the fixes in the same codex session. The loop ends when no serious finding is new, usually after two or three verify rounds, with a hard stop at 6. Use when the user asks for a codex review, a "second opinion from codex", or to "run the codex review loop" on a branch or PR.
argument-hint: "[model=gpt-6.2-astra] [effort=medium] [base=origin/main] [rounds=6] [extra context]"
---

# Codex review loop

Codex reviews the branch read-only. You check every finding yourself and fix the ones worth fixing. Codex then verifies those fixes in the same session, so it keeps its numbering and context. Codex is a reviewer, not an authority. A finding is real only after you have checked it against the code, and a real finding is not always worth a fix.

## How the loop converges

The first review finds most of what matters. In past runs it produced more findings than all later rounds together, and nearly every P1. Later rounds found rarer and rarer cases, and the fixes for those created new findings, so loops ran to the limit without codex ever signing off.

So the rounds are not equal:

- **Round 1 is the review.** Broad, the whole branch.
- **Verify rounds check the fixes.** They read the fix commits, not the branch again, and may raise only a new P1 or something a fix broke.
- **The loop ends on seriousness, not on silence.** A reviewer asked "anything else?" always has something. Stop when a round raises no new P1 and leaves no P1 unfixed (see "When to stop").
- **Rare and low-impact is recorded, not fixed.** Each fix adds code for the next round to find fault with.

## Defaults (override from `$ARGUMENTS`)

| Setting | Default | Notes |
|---|---|---|
| model | `gpt-6.2-astra` | "Astra 6.2" means this model |
| effort | `medium` | passed as `-c model_reasoning_effort='"medium"'` |
| base | the PR's base branch, else `origin/main` | run `git fetch origin` first so the base is current |
| rounds | at most 6 verify rounds after the first review | a backstop, not a target: most loops should end after 2 or 3 (see "When to stop"). At the limit, stop and ask the user |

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

## Who uses this, and what a failure costs
<Who runs this code today (internal testers, staging only, paying customers), how many, and what the worst outcome of a bug here is. One or two lines. Rate severity against this, not against an ideal system.>

## What I want from you
Correctness bugs, concurrency/ordering/durability holes (<platform-specific: e.g. alarm semantics, eviction, crash between steps, races>), broken guarantees, places where <the contract doc> promises something the code does not do, and test gaps that hide a real bug. Skip style nits. Findings that share a root cause are one finding: name the cause and list the places.

Severity is likelihood and impact together:
- P1: someone hits it in ordinary use, or it loses data, leaks something private or breaks a security rule however rarely it happens.
- P2: real, but it needs an uncommon sequence of steps, or it is a contract that promises more than the code does.
- P3: needs exact timing or a rare coincidence and heals by itself (a reload, the next read), or is minor.

Output: a numbered list of findings, most severe first. For each: severity, `file:line`, the trigger (what a person or the system has to do, step by step), how often that happens, what goes wrong and whether it recovers, and a suggested fix. If you find nothing at a severity, say so. End with a one-line verdict.
```

Run it **in the background** (`run_in_background: true`). A review takes several minutes (about 4–10 at high effort). Wait for the completion notification; do not poll.

```bash
codex exec -m <model> -c model_reasoning_effort='"<effort>"' -s read-only -C "<repo dir>" -o "$SP/review-1.md" - < "$SP/review-prompt.md" > "$SP/review-1.log" 2>&1; echo "exit=$?"
```

- `-o` writes only codex's final answer. Read that file, not the log: the log runs to thousands of lines.
- Get the session id from the log to resume it later: `rg -m1 'session id:' "$SP/review-1.log"`.

## Triage every finding

Open the cited code and trace the scenario yourself before you accept it. Judge the severity yourself too: codex's label is a claim, and you may move a finding down when its trigger is rarer or its outcome milder than codex said. Sort each finding into one of these:

- **Real and worth fixing.** Every P1, and a P2 or P3 whose fix is small: a guard, a predicate, a few lines in the function already there. Fix it. Add a test that reproduces the scenario. Revert the fix once and check that the test fails, then restore the fix. Mention that mutation check to codex: it is evidence codex cannot produce itself.
- **Real, but rare and mild.** A P2 or P3 whose fix would need more than a small change. Do not fix it. Record it as a known limitation where the project keeps such notes, with the trigger and what the person sees, and tell codex it is recorded, not fixed. A narrow race that a reload heals does not earn a new mechanism.
- **Real, but it needs a design or architecture change.** A fix that adds a mechanism (a table, a queue, a lease, a cache watcher, a second code path) is a design change, whatever its size. Do not make it inside the loop. Record it as tech debt where the project keeps such notes: the PR description, an ADR's "not built" section, or a TODO the repo's conventions allow. Say where you recorded it. If it is a P1, stop and ask the user: that is theirs to decide.
- **Real, but only the docs or contract overstate it.** Fix the words so they promise exactly what the code does. Codex often found that a contract was too strong rather than that the code was wrong.
- **Not real, or a nit.** Push back with the concrete reason: the invariant that rules it out, the decision it contradicts, or why it doesn't matter. Don't change code to placate a reviewer.

When codex declines a push-back and gives a concrete scenario, re-check honestly. In past runs it was sometimes right, for example about a narrow window that a one-line guard closed.

**Fix the cause, not the case.** In past runs many of a round's fixes came back as "partly fixed", because the fix closed the path codex named and left its siblings (about half in the worst rounds). Before you commit a fix, say in a sentence what must always be true (the invariant), find every path that could break it, and make it hold in one place: a single statement, one shared function. Then read your own fix as a reviewer would. A fix that needed a second attempt is a sign it should have been smaller or elsewhere.

Then put the round's fixes in **one commit** (`fix: review round N`, following the repo's commit style). Re-run the project's checks and the affected tests. Run the full suite again only if the fixes touched shared behaviour. **Do not push the commit.** Every push to a PR runs the full CI suite, and codex reviews the local branch, so it doesn't need the push. Keep each round's commit local and push them all once, after the loop ends (see "After the loop").

## Rounds 2+: the verify prompt

Resume the **same** codex session from the **same directory**. `resume` filters sessions by cwd and takes neither `-s` nor `-C`, so set the sandbox with `-c` and `cd` first:

```bash
cd "<repo dir>" && codex exec resume <session-id> -m <model> -c model_reasoning_effort='"<effort>"' -c sandbox_mode='"read-only"' -o "$SP/review-<n>.md" - < "$SP/verify-<n-1>.md" > "$SP/review-<n>.log" 2>&1; echo "exit=$?"
```

Write `$SP/verify-<n-1>.md` with one line per finding, using codex's own numbering:

```markdown
Round <n-1> is one commit, `<sha>` (`git show <sha>`), on top of `<previous sha>`. This is a verify round, not a second review: read that commit, check each fix, and look for anything it broke. Do not go over the rest of the branch again. Do not run the suite or the check: both pass (<results; "each new test fails with its fix reverted">).

1. <P1 short name> — fixed: <the invariant now held, where; the test's name>.
2. <P2 short name> — not changed, pushing back: <reason>.
3. <P2 short name> — recorded as a known limitation in <where>, not fixed: <the trigger, why it is rare and mild>.
4. <P2 short name> — recorded as tech debt in <where>: <why it is a design change>.
5. <P2 short name> — contract fixed: <the new wording, in a sentence>.

Answer per item VERIFIED / NOT FIXED (with why), and whether you accept the push-backs and the recorded items on <items>. Then NEW findings, only of two kinds: something this commit broke, or a P1 by the severity rules above that the first review missed. Give each in the same format (severity, file:line, trigger, how often, outcome, fix). Do not raise a new P2 or P3 that this commit did not cause. If there is none, say "none". End with a one-line verdict.
```

- **Always ask for "anything the fixes broke".** Fixes caused new findings in past runs. For example, a retry fix kept an instance alive and so blocked the cold-start recovery path.
- **Keep every verify round this narrow, from the first one.** A verify round that is free to review the branch again finds fresh P2s and P3s each time and never ends.
- Then triage, fix and commit as above, and decide whether another round is needed.

## When to stop

After each verify round, ask one question: **did it raise a new P1, or leave a P1 not fixed?**

- **No: the loop is over.** Triage what the round did raise one last time: fix what is small, record the rest. Run another verify round only if those last fixes were more than small. Do this even when codex's verdict asks for more: its verdict counts P2s, and yours counts whether anything serious is left.
- **Yes: fix it and run one more round.**

Stop early, whatever the answer, when any of these happens:

- **The same area comes back a third time.** Three rounds on one mechanism (a cache rule, a retry, a race) means the design is the problem, not the fix. Stop fixing, record it as tech debt with the scenarios found, and tell the user.
- **A fix caused the finding it is now fixing.** One round to repair your own regression is normal. If that repair is questioned too, revert to the simpler version and record the original case as a known limitation.
- **Findings swing back and forth** between rounds, or only nits are left. Stop and give your reasons.
- **A finding needs a decision only the user can make**, such as changing an owner's decision, the scope, or a design change for a P1. Ask the user. If the rest of the loop doesn't depend on that finding, keep going.
- **The round limit is reached** (default: 6 verify rounds). It should be rare. Stop and ask the user whether to continue. List what is still open, how serious each item is, and why the loop did not end earlier.

## After the loop: push once

Push only when the loop is over by "When to stop": a round left nothing serious, whether or not codex's own verdict signed off, or you stopped and the user doesn't want more rounds. Then push all the rounds' commits in one push, so CI runs once instead of once per round. Push only if the branch already tracks a remote or the user said to.

While you wait for the user's answer at the round limit or on a decision only they can make, don't push: the loop isn't over. Push mid-loop only if the user asks for it.

## Report

Give the user, and the PR description if one exists:

- **Rounds:** how many, with findings per round by severity (new, and not fixed from the round before), which stop rule ended the loop, and codex's final verdict quoted.
- **Fixed:** each item, plus the commit sha for each round.
- **Push:** whether the commits were pushed, and to which branch. If not, say why.
- **Pushed back on:** each item, and whether codex accepted.
- **Recorded as a known limitation, not fixed:** each rare or mild item, its trigger, and where it is recorded.
- **Recorded as tech debt:** each item, and where it is recorded.
- **Not verified:** behaviour no local test can show, such as a runtime's real semantics or an external service. Codex often cites documentation for those, so say it was cited, not tested.

Never merge, deploy, or enable auto-merge as part of this loop.
