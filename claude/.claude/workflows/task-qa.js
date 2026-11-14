export const meta = {
  name: 'task-qa',
  description: 'Run qa on a finished task, fix failures and re-run until green',
  whenToUse: 'After building a task. Args: {task: string, files: string[]}.',
  phases: [{ title: 'QA' }, { title: 'Fix' }],
}

const { task, files = [] } = args ?? {}
if (!task) return { green: false, report: 'no task given' }
const MAX_ROUNDS = 3
const scope = `Task: ${task}\nAllowed files: ${files.join(', ') || 'unknown'}`

// no schema: the qa agent answers with a Green/Red report, and a forced schema on top of that fails on haiku
let report = ''
for (let round = 1; round <= MAX_ROUNDS; round++) {
  phase('QA')
  report = await agent(`Run lint, typecheck, the existing tests and the file scope check for this task.\n\n${scope}`, {
    label: `qa:round-${round}`,
    phase: 'QA',
    agentType: 'qa',
  })

  if (!report) return { green: false, rounds: round, report: 'qa agent did not return' }
  if (/^\W*green\b/i.test(report)) return { green: true, rounds: round, report }
  if (round === MAX_ROUNDS) break

  phase('Fix')
  log(`round ${round}: red, fixing`)
  await agent(`Fix the failures in this qa report with the smallest change. Only touch the allowed files. Do not commit.\n\n${scope}\n\nQA report:\n${report}`, {
    label: `fix:round-${round}`,
    phase: 'Fix',
  })
}

log(`still red after ${MAX_ROUNDS} rounds`)
return { green: false, rounds: MAX_ROUNDS, report }
