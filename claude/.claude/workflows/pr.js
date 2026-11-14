export const meta = {
  name: 'pr',
  description: 'Review the current branch, verify findings, squash into one commit and open a GitHub PR if nothing blocks',
  whenToUse: 'On a finished feature branch with everything committed. Args: [base-branch] (default main).',
  phases: [{ title: 'Review' }, { title: 'Verify' }, { title: 'PR' }],
}

const base = String(args ?? '').trim() || 'main'

const FINDINGS_SCHEMA = {
  type: 'object',
  properties: {
    findings: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          file: { type: 'string' },
          line: { type: 'number' },
          summary: { type: 'string' },
          blocking: { type: 'boolean', description: 'True for bugs that break behavior, false for cleanups' },
        },
        required: ['file', 'line', 'summary', 'blocking'],
      },
    },
  },
  required: ['findings'],
}

const VERDICT_SCHEMA = {
  type: 'object',
  properties: {
    real: { type: 'boolean' },
    reason: { type: 'string' },
  },
  required: ['real', 'reason'],
}

const LENSES = [
  {
    key: 'correctness',
    prompt: 'Look for bugs: wrong logic, missed cases the change itself introduces, broken contracts between frontend and backend, type holes.',
  },
  {
    key: 'simplicity',
    prompt: 'Look for needless complexity: abstractions or dependencies nothing asks for, duplicated code, code that does not match the conventions around it. Mark these non-blocking.',
  },
  {
    key: 'security',
    prompt: 'Look for security issues: injection, leaked secrets, missing auth checks, unsafe input handling.',
  },
]

const reviews = await pipeline(
  LENSES,
  lens =>
    agent(
      `Review \`git diff ${base}...HEAD\` in the current checkout. Only report issues in the changed lines. ${lens.prompt} Return an empty list if you find nothing real.`,
      { label: `review:${lens.key}`, phase: 'Review', schema: FINDINGS_SCHEMA },
    ),
  review =>
    review &&
    parallel(
      review.findings.map(f => () =>
        agent(
          `Try to refute this review finding on \`git diff ${base}...HEAD\`: ${f.file}:${f.line}, "${f.summary}". Read the code. Set real=false if it is wrong, already handled, or outside the diff. When unsure, real=false.`,
          { label: `verify:${f.file}`, phase: 'Verify', schema: VERDICT_SCHEMA, effort: 'low' },
        ).then(v => (v?.real === false ? null : { ...f, reason: v?.reason ?? 'not verified, the verifier did not return' })),
      ),
    ),
)

// a review that did not return looks exactly like a clean one, so it blocks the PR
const missing = LENSES.filter((_, i) => !reviews[i]).map(l => l.key)
if (missing.length > 0) {
  log(`review missing for ${missing.join(', ')}, no PR created`)
  return { pr: null, missing }
}

const confirmed = reviews.flat().filter(Boolean)
const blocking = confirmed.filter(f => f.blocking)

if (blocking.length > 0) {
  log(`${blocking.length} blocking finding(s), no PR created`)
  return { pr: null, blocking, other: confirmed.filter(f => !f.blocking) }
}

phase('PR')
const pr = await agent(
  `Squash the current branch into one commit and open a GitHub PR against ${base}.

1. Stop and report if \`git status --porcelain\` is not empty, or if the branch already has an upstream (\`git rev-parse --abbrev-ref @{u}\` succeeds). Never force push.
2. Get the fork point with \`git merge-base ${base} HEAD\`, then \`git reset --soft <that sha>\`.
3. Commit everything as one commit following the "Commit" rules in ~/.claude/rules/git.md. Base it on \`git diff --cached\`.
4. Push: \`git push -u origin HEAD\`.
5. Write the PR title and body following the "PR" rules in ~/.claude/rules/git.md.
6. Run \`gh pr create --base ${base} --title "..." --body-file - <<'EOF'\` with the body in the heredoc. The quoted 'EOF' keeps the shell from running backticks in the body.

Return only the PR URL.`,
  { label: 'create-pr', phase: 'PR' },
)

return { pr, blocking: [], other: confirmed }
