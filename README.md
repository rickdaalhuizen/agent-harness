# agent-harness

Claude Code configuration, stowed into `~/.claude`, plus the evals that keep it honest.

```
claude/.claude/      CLAUDE.md, rules, hooks, skills, agents, workflows, settings.json
claude-evals/        promptfoo suite, fixtures, hook tests, benchmark results
fish/                ev and claude-usage functions
pi/                  system prompt for pi
```

## Layout of the harness

| Layer | Where | What it does |
| - | - | - |
| Instructions | `CLAUDE.md`, `rules/*.md` | Always-on rules. `frontend.md` and `graphics.md` load only for matching file paths. |
| Hooks | `hooks/*.sh`, wired in `settings.json` | `bash-guard.sh` blocks `cd x &&`, pipes into grep/cat/head and watch mode. `linter.sh` autofixes an edited file and reports what is left. `state.sh` injects git state after compaction. `compact-instructions.sh` steers the compaction summary. `log-failure.sh` logs every failed tool call. |
| Skills | `skills/*/SKILL.md` | Manual-only workflows: `/advice`, `/architect`, `/audit`, `/frontend`, `/issue`, `/performance`, `/skill-improver`, `/failures`. |
| Agents | `agents/qa.md` | Read-only QA on haiku: lint, typecheck, tests, file scope. |
| Workflows | `workflows/*.js` | `pr` runs lint, typecheck and tests before any review, and blocks only on findings with a concrete failure scenario. `bug-theories` prefers theories it can reproduce. `research` checks every claim and then the finished document against its sources. In all of them a missing answer never counts as a pass. `task-qa` repeats qa and fix until green. |

## Evals

Every skill has one promptfoo test whose single prompt touches all of its rules. CLAUDE.md, the frontend rule and the qa agent have their own tests. Tests run `claude -p` headless in a fixture under `claude-evals/evals/fixtures/`, read-only, so the repo itself never leaks into an answer.

```fish
ev                  # whole suite on cc-sonnet-medium
ev advice           # one skill
ev hooks            # hook unit tests, under a second
ev failed           # only the tests that failed last run
```

Every provider's `--model` flag rewrites `~/.claude/settings.json`. `ev` snapshots and restores it, so use `ev` instead of raw `promptfoo eval`.

### Skills across models and effort levels

`evals/providers.sh` reads `availableModels` from `~/.claude/settings.json` and writes `evals/providers.yaml`: one provider per model and effort level (medium, high, xhigh; haiku without effort, fable at medium and high only because it costs the most), labelled `cc-<model>-<effort>`. `ev` runs it before every eval, so a model added to settings is in the next run without touching the config. Every skill test is tagged `providers: ["cc-*"]`, and one filter switches between a single provider and the full grid.

```fish
ev advice all       # one skill on every provider
ev '' all           # the whole suite on every provider
ev advice sonnet-high
promptfoo view      # outputs side by side, with the failing assertion per cell
```

A row is a test, a column is a provider, so a red cell reads "this rule breaks for this model at this effort".

When a new model ships: add it to `availableModels`, run `ev '' <label>` three times next to the current default, and switch the default in `settings.json` only when the new model passes at least as many tests at no higher latency. `ev hooks` needs no rerun, hooks do not depend on the model.

Example: advice broke a different rule on four of seven providers, a second question or a missing closing line. Fixed labels for the closing lines and "the question is the only `?`" took it to 10 of 10. A red cell is a skill to fix with `/skill-improver` when the model missed a clear rule, and a test to fix when the output was right and the regex too narrow.

Every eval session costs tokens, and `ev '' all` runs about 75 sessions. Spend them in this order:

- After a fix, check the new assertion offline first, against the outputs in `.last-eval.json`.
- Rerun only what failed: `ev failed` on the default provider, or `ev failed all` on the grid.
- Run the full grid only for a new model or a change to CLAUDE.md, never after each fix.

Rules for reading a grid:

- One run is a sample, not a rate. `promptfoo eval --repeat 3` gives a rate per cell.
- A difference inside the run-to-run spread is no difference.
- The exec provider sees stdout only, so cells show latency but not tokens. Printing `{"output", "tokenUsage", "cost"}` from `evals/claude.sh` with `--output-format json` would add cost per cell.

### Harness benchmark

`claude-evals/bench/results/` holds a one-off comparison of the same tasks with and without hooks, on Sonnet medium. In short tasks the hooks made no difference. Across several compactions, the guard blocked the violations that slipped through without it. The script that produced it is in git history.

### Failure loop

`log-failure.sh` appends every failed tool call to `~/.claude/logs/tool-failures.jsonl`. `/failures` clusters that log and proposes, in this order, a hook, a test, a rule, or nothing. The failing case goes into `claude-evals/hooks/test.sh` or `promptfooconfig.yaml` before the fix.
