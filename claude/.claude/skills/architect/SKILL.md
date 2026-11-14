---
name: architect
description: The simplest architecture that works, with its trade-off, an ADR, a task breakdown and the build.
argument-hint: "[what to design]"
disable-model-invocation: true
effort: high
---

Design: $ARGUMENTS (empty: the topic of this conversation)

- Problem still vague: stop and suggest `/advice`.
- Follow how the codebase already solves similar parts. A new pattern only when you name what the existing one can't do here.
- Show the constraint that drives the choice, the choice in one sentence, the existing pattern with file:line, the strongest alternative and why it loses, and the trade-off. Wait for my OK.
- After OK, if it touches the data model, a public API, a new dependency or infra: write or update an ADR following the repo's existing ADRs. None yet: `docs/adr/NNNN-<topic>.md` with only status, date, decision and rejected alternatives.
- Too big for one go: break it into tasks with `TaskCreate`. The first task fixes the contracts (types, schemas), then one task per vertical slice, each with its files and a check that proves it works.
- Add a checkpoint task every 2 to 3 tasks.
- Build the tasks in order. At each checkpoint, run lint, typecheck and tests. Stop and report when one fails.
