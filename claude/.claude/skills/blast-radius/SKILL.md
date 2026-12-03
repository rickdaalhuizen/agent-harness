---
name: blast-radius
description: Finds what a change could break outside its diff and proves the one fact it is safe because of by running real code. Use for "what could this break" or a small diff you don't trust.
argument-hint: "[change: PR, branch or symbol]"
disable-model-invocation: true
effort: high
allowed-tools: Read Grep Glob Bash(git diff *) Bash(git log *) Bash(git show *) Bash(rg *) Bash(fd *) Bash(pnpm *)
model: opus
---

Change: $ARGUMENTS (empty: the branch diff against `main`).

A write-up that sounds right proves nothing. Listing callers is not the job, grep does that. The job is the breakage grep misses.

1. Read the change: the diff, the symbols it adds, changes and deletes, and what it now does differently, including what the diff does not spell out.
2. Name the one fact the change is safe because of. Most risky-looking changes are safe for a single reason, for example "this call only drops dead cache entries". Spend your time there, not on a list of maybes.
3. Look where grep stops: the source of a library you call, its pinned version and local patches, when things run (microtasks, teardown, unmount), the JSON an API returns, a DB column, a wire format, another language reading the same bytes, a feature flag, code three hops downstream.
4. Prove the fact as far down this list as is cheap, and say where you stopped:
   1. You said so. Worthless on its own.
   2. A real `file:line`, or the library's own source.
   3. You walked the failure step by step and it does not reach.
   4. A script or test that calls the real code and fails when you are wrong. Usually one small script that imports what the app ships.
   5. Reproduced in the running app.
5. Per risk: how it breaks, `file:line`, how likely, how bad. Cite real code, never invent a caller or an API. A search that finds nothing is an answer.

Report:
- What it does, including the part that is not obvious.
- The one fact, the level you reached and the proof. Cannot prove it: write "unproven".
- Risks, with the proof for the ones that matter.
- Cleared: what you checked and why it is fine.
- Before merge: the cheapest test or repro that catches the real bug, including the script you wrote.
