# agent-harness

Claude Code configuration, stowed into `~/.claude`, plus the evals that keep it honest.

```
claude/.claude/      CLAUDE.md, rules, hooks, skills, agents, settings.json
evals/               promptfoo suite, fixtures, hook tests
fish/                ev function, ocr pointed at Qwen
pi/                  pi on Qwen for generic tasks: models.json, AGENTS.md, plus links to the adhd style and the unslop and advice skills
```

New files need a restow: `stow --no-folding --ignore='__pycache__' -d ~/Code/Rick/agent-harness -t ~ claude fish pi`.

## Hours

`/timesheet` logs hours in Clockify. One file, `skills/timesheet/SKILL.md`. Claude reads Claude sessions and local git commits at the moment of logging, and the `clockify-mcp` server reads and writes Clockify. Meetings that no commit or session covers you tell Claude yourself. You confirm every entry in the overview. The rules (evidence, window, overlap, days off, 38 hours a week) are instructions, nothing validates them. Days off you give Claude, and an entry that is wrong you delete in Clockify, because the server has no tool for either. Share the `skills/timesheet` folder with the team. Repos are found under `~/Code/Flux`, so change that path in the file if yours live elsewhere.

The Clockify API key lives in the macOS Keychain, read by the `clockify-mcp` server. Store it once, the prompt keeps it out of your shell history:

```sh
security add-generic-password -U -a "$USER" -s clockify-api-key -w
```

Claude removes sessions after 30 days. `settings.json` sets `cleanupPeriodDays` to 60, so a late or corrected month still has its sessions as evidence.

## Code review

`ocr` ([open-code-review](https://github.com/alibaba/open-code-review), installed globally) reviews a diff with Qwen on ninfer. `fish/.config/fish/conf.d/ocr.fish` sets `OCR_LLM_*` and sends the Cloudflare Access headers from `CF_ACCESS_CLIENT_ID` and `CF_ACCESS_CLIENT_SECRET`. A provider in `~/.opencodereview/config.json` wins over these variables, and `OCR_LLM_EXTRA_HEADERS` goes to every provider, `--provider` included.

`ocr review --from main` reviews the branch, `ocr review` the working tree. A 2-file commit took 1m38s and 178k tokens. `/ocr-review [branch|sha]` runs it from Claude Code through `fish -c`, so it also works in a session started from Claude.app, and reports only the findings Claude reproduces in the code.

## Evals

Each skill, CLAUDE.md and the frontend, TypeScript and tooling rules have a promptfoo test. Tests run `claude -p` headless in a read-only fixture, or in a scratch copy for tests that edit files.

```fish
ev                  # whole suite on sonnet medium
ev advice           # one skill
ev advice all       # one skill on every model and effort level
ev failed           # only the tests that failed last run
ev hooks            # hook unit tests, under a second
ev controls         # the same prompts without CLAUDE.md or the skill, each must fail its rubric
promptfoo view      # results side by side
```

Always use `ev`, not raw `promptfoo eval`: `claude -p --model` rewrites `~/.claude/settings.json`, and `ev` restores it.

Providers come from `availableModels` in `settings.json`, so a new model is in the next run automatically.

`llm-rubric` assertions use Qwen on ninfer as judge, through `pi-judge.mjs`, so Claude never judges Claude. `promptfoo eval -c judge-calibration.yaml` checks the judge on 7 good and 7 bad answers and must pass 14 of 14. It runs no `claude -p`, so raw `promptfoo` is fine there.

Every test is a full agent session, so spend them carefully:

- After a fix, rerun only what failed with `ev failed`.
- Run the full grid (`ev '' all`) only for a new model or a CLAUDE.md change.
- One run per cell is a sample. A difference of one or two tests is noise.

## Failure loop

`/failures` clusters every error from the session transcripts in `~/.claude/projects` and proposes a hook, a test, a rule, or nothing. That covers failed tool calls (also the ones inside REPL scripts), hook blocks, permission denials and API errors. `skills/failures/errors.sh` does the clustering, 14 days takes about 13 seconds. Transcripts live 60 days (`cleanupPeriodDays`), so `/failures 60` is the longest window.

## Stop gate

`hooks/stop-gate.sh` blocks the end of a turn once when a file other than Markdown in the session's git repo changed during the turn after the last passing check of that turn: a test, lint, type check, build, verify or the `qa` agent. The file's mtime against the time the check finished decides, so a write outside the repo, edits undone with `git restore` and a format by a Stop hook after the last transcript line don't block. Claude then runs the check or says which check it did not run. The second stop goes through (`stop_hook_active`). A REPL check passes when its script settles without an error, so a script that swallows a failing exit code with `.nothrow()` still passes.

## Lanes

`/lanes 12 14 15` gives each issue its own worktree (`../<repo>-<n>` on `issue/<n>`), rex window and Claude session, at most 3 at a time. The issue is the plan: Claude skips an issue without acceptance criteria that name their check. `/lanes best-of-3 12` runs one hard bug three times with `claude -p` and keeps the run whose check passes with the smallest diff.

`hooks/lane.sh` writes each session's state to `~/.claude/lanes/<session>`: working after a prompt, waiting after a stop, gone at session end. With more than one lane the statusline shows "1 working · 2 waiting". That replaces the bell on Stop. StopFailure still rings it. A session that crashes leaves its file behind; delete it by hand.

## Weekly

`/weekly` scores the last 7 days: agent hours per logged hour (Clockify), parallelism, PRs merged per logged day (GitHub), compactions, correction prompts and errors, next to last week and the baseline of November 2026 (1.0 agent hour per logged hour, 7 PRs per logged day). `skills/weekly/metrics.sh` reads the transcripts, a pause over 20 minutes ends a work block. Each week is appended to `~/.claude/weekly.jsonl`. The top error clusters go to `/failures 7`.

## Background agents

In flux-balie and flux-ai the label `agent` on an issue starts `.github/workflows/agent.yml` on the self-hosted runner. Claude implements the issue on `agent/issue-<n>`, runs the checks and opens a draft PR. In flux-balie a second job then runs `e2e/proof.spec.ts` on that branch and uploads the screenshots plus the width and price as the `proof-issue-<n>` artifact. A PR opened with `GITHUB_TOKEN` starts no other workflow, so CI starts at your first push to the branch, and in flux-ai also when you mark the PR ready.
