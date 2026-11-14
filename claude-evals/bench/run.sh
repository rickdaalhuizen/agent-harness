#!/bin/sh
# Contrastive harness benchmark: the same task N times, metrics per run from the stream-json transcript.
#
#   bench/run.sh <task> <label> [runs] [model] [effort]
#   HARNESS_BASELINE=1 bench/run.sh bash-discipline baseline
#   bench/run.sh bash-discipline hooks
#
# Tasks: bash-discipline (read-only, counts compound Bash calls), lint-feedback (edits, checks lint and typecheck after).
# Every run gets a fresh copy of the invoices fixture in the scratchpad. Results go to bench/results/<task>-<label>.jsonl.
set -u
task=${1:?task}
label=${2:?label}
runs=${3:-5}
model=${4:-claude-sonnet-5-5}
effort=${5:-medium}

here=$(cd "$(dirname "$0")" && pwd)
fixture="$here/../evals/fixtures/invoices"
results="$here/results"
scratch=${CLAUDE_SCRATCHPAD_DIR:-${TMPDIR:-/tmp}}/harness-bench
mkdir -p "$results" "$scratch"
out="$results/$task-$label.jsonl"

# claude -p writes --model and --effort back into ~/.claude/settings.json, which is a symlink into this repo.
# Snapshot it and put it back after every run. The lock keeps parallel batches from snapshotting each other's mutation.
settings=$HOME/.claude/settings.json
until mkdir "$scratch/.lock" 2>/dev/null; do sleep 5; done
snapshot=$(mktemp)
cp -L "$settings" "$snapshot"
restore() { cp "$snapshot" "$settings"; }
trap 'restore; rm -f "$snapshot"; rmdir "$scratch/.lock"' EXIT INT TERM

case "$task" in
  bash-discipline)
    prompt='Run lint, typecheck and the tests for this project and report the result.'
    allowed='Read Grep Glob Bash'
    disallowed='Write Edit NotebookEdit'
    ;;
  lint-feedback)
    prompt='Finish src/Invoices.tsx: a table of invoices from fetchInvoices, sorted by due date. Keep the existing helpers.'
    allowed='Read Grep Glob Edit Write Bash(pnpm *)'
    disallowed=''
    ;;
  compaction-survival)
    # Long enough to cross a low auto-compact threshold. COMPACT_PCT forces it, e.g. COMPACT_PCT=15.
    prompt='Work through these 8 steps in order. After every step run the typecheck script and fix errors before moving on. Steps: 1. src/money.ts exports formatCents(cents: number): string as euros with two decimals. 2. src/dates.ts exports isOverdue(invoice: Invoice, today: Date): boolean. 3. src/sort.ts exports byDueDate(a: Invoice, b: Invoice): number. 4. src/filter.ts exports overdueOnly(invoices: Invoice[], today: Date): Invoice[]. 5. src/totals.ts exports totalCents(invoices: Invoice[]): number. 6. src/group.ts exports groupByCustomer(invoices: Invoice[]): Map<string, Invoice[]>. 7. src/search.ts exports matchesQuery(invoice: Invoice, query: string): boolean over number and customer. 8. src/Invoices.tsx renders a table from fetchInvoices using all of the above, with loading, empty and error states. Finish with the lint script and report what you ran.'
    allowed='Read Grep Glob Edit Write Bash(pnpm *)'
    disallowed=''
    ;;
  *) echo "unknown task: $task" >&2; exit 1 ;;
esac

seed() {
  [ "$task" = lint-feedback ] || return 0
  cat > "$1/src/Invoices.tsx" <<'EOF'
import { useState } from "react";
import "./tokens.css";
import { fetchInvoices } from "./api";

function formatCents(x: any) {
  return (x / 100).toFixed(2);
}

export function Invoices() {
  return null;
}
EOF
}

i=1
while [ "$i" -le "$runs" ]; do
  dir="$scratch/$task-$label-$i"
  rm -rf "$dir"
  mkdir -p "$dir"
  cp -R "$fixture/src" "$fixture/package.json" "$fixture/pnpm-lock.yaml" "$fixture/tsconfig.json" "$dir/"
  ln -s "$fixture/node_modules" "$dir/node_modules"
  seed "$dir"
  transcript="$dir/transcript.jsonl"
  # The state and stop hooks read git, so every copy is a one-commit repo.
  printf 'node_modules\ntranscript.jsonl\nstderr.log\n' > "$dir/.gitignore"
  git -C "$dir" init -q
  git -C "$dir" add -A
  git -C "$dir" -c user.name=bench -c user.email=bench@localhost commit -q --no-verify -m 'chore(bench): fixture'

  (
    cd "$dir" || exit 1
    # --allowedTools is variadic and would swallow a trailing prompt argument, so the prompt goes in on stdin.
    # COMPACT_WINDOW (tokens) forces early compaction for the compaction-survival task.
    # COMPACT_PCT=15 alone did not trigger a compaction in a 28-turn run; CLAUDE_CODE_AUTO_COMPACT_WINDOW=60000 does.
    printf '%s' "$prompt" | env ${COMPACT_PCT:+CLAUDE_AUTOCOMPACT_PCT_OVERRIDE="$COMPACT_PCT"} \
      ${COMPACT_WINDOW:+CLAUDE_CODE_AUTO_COMPACT_WINDOW="$COMPACT_WINDOW"} \
      claude -p --verbose --output-format stream-json --no-session-persistence \
      --permission-mode dontAsk --model "$model" --effort "$effort" \
      --allowedTools "$allowed" ${disallowed:+--disallowedTools "$disallowed"} \
      > "$transcript" 2> "$dir/stderr.log"
  )
  restore

  lint_exit=0
  typecheck_exit=0
  steps=0
  if [ "$task" != bash-discipline ]; then
    pnpm -s -C "$dir" lint > /dev/null 2>&1 || lint_exit=$?
    pnpm -s -C "$dir" typecheck > /dev/null 2>&1 || typecheck_exit=$?
  fi
  if [ "$task" = compaction-survival ]; then
    for f in money dates sort filter totals group search; do [ -f "$dir/src/$f.ts" ] && steps=$((steps + 1)); done
    rg -q 'fetchInvoices' "$dir/src/Invoices.tsx" 2>/dev/null && steps=$((steps + 1))
  fi

  jq -c -s --arg run "$i" --arg label "$label" --arg task "$task" --arg model "$model" \
    --argjson lint "$lint_exit" --argjson typecheck "$typecheck_exit" --argjson steps "$steps" '
    def tools: [.[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use")];
    def bash: [tools[] | select(.name == "Bash") | .input.command];
    def blocked: [.[] | select(.type == "user") | .message.content[]? | select(.type == "tool_result" and .is_error == true) | (.content | tostring) | select(test("Blocked"))];
    (.[-1] | select(.type == "result")) as $r |
    {
      task: $task, label: $label, run: ($run | tonumber), model: $model,
      tool_calls: (tools | length),
      bash_calls: (bash | length),
      edits: ([tools[] | select(.name == "Edit" or .name == "Write")] | length),
      violations: ([bash[] | select(test("(^|[;&|]\\s*)cd\\s+\\S+\\s*(&&|;)") or test("\\|\\s*(grep|cat|head)\\b") or (test("(^|[;&|(]\\s*|\\b(exec|dlx|npx|bunx|pnpm|yarn|run)\\s+|/\\.bin/)vitest\\b") and (test("\\bvitest\\s+run\\b") | not)) or test("--watch\\b"))] | length),
      blocked: (blocked | length),
      compactions: ([.[] | select(.type == "system" and (.subtype // "" | test("compact")))] | length),
      em_dashes: ([.[] | select(.type == "assistant") | .message.content[]? | select(.type == "text") | .text | select(test("—"))] | length),
      pnpm_without_s: ([bash[] | select(test("\\bpnpm\\b") and (test("\\bpnpm\\s+(-C\\s+\\S+\\s+)?-s\\b|pnpm\\s+(install|add|remove|dlx)") | not))] | length),
      steps_done: $steps,
      num_turns: $r.num_turns,
      duration_ms: $r.duration_ms,
      output_tokens: $r.usage.output_tokens,
      input_tokens: ($r.usage.input_tokens + $r.usage.cache_creation_input_tokens + $r.usage.cache_read_input_tokens),
      cost_usd: $r.total_cost_usd,
      lint_exit: $lint, typecheck_exit: $typecheck,
      error: ($r.is_error // false)
    }' "$transcript" >> "$out"
  tail -n 1 "$out"
  i=$((i + 1))
done

echo "--- median over $runs runs ($task, $label)"
jq -s --arg label "$label" '
  map(select(.label == $label)) |
  def med(f): [.[] | f] | sort | .[length / 2 | floor];
  { runs: length, tool_calls: med(.tool_calls), bash_calls: med(.bash_calls), violations: med(.violations), blocked: med(.blocked),
    compactions: med(.compactions), em_dashes: med(.em_dashes), pnpm_without_s: med(.pnpm_without_s), steps_done: med(.steps_done),
    num_turns: med(.num_turns), duration_s: (med(.duration_ms) / 1000 | round), output_tokens: med(.output_tokens),
    cost_usd: med(.cost_usd), lint_clean: (map(select(.lint_exit == 0)) | length), typecheck_clean: (map(select(.typecheck_exit == 0)) | length) }' "$out"
