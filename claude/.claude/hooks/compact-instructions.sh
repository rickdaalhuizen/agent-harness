#!/bin/sh
# PreCompact. Stdout becomes instructions for the summary.
# Summaries drop process rules and progress far more often than the spec, so those are listed first.
# HARNESS_BASELINE=1 turns the hook off, so evals can compare against a run without it.
[ -z "${HARNESS_BASELINE:-}" ] || exit 0
cat <<'EOF'
Keep verbatim, in this order:
1. The task in the user's words, and what "done" means.
2. Every rule or constraint the user gave in this session: how to work, what not to do, what to ask before doing.
3. Files changed so far, one line each with what changed. Files still to change.
4. The last failing check with its exact command and first error line.
5. Decisions made and the alternatives rejected, with the reason.
6. Open questions for the user.
Drop: tool output, file contents, exploration that reached a conclusion, pleasantries.
EOF
