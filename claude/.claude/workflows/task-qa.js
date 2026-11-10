export const meta = {
  name: 'task-qa',
  description: 'Run qa on a finished task, fix failures and re-run until green',
  whenToUse: 'After building a task. Args: {task: string, files: string[]}.',
  phases: [{ title: 'QA' }, { title: 'Fix' }],
}

const { task, files = [] } = args ?? {}
const MAX_ROUNDS = 3

const QA_SCHEMA = {
  type: 'object',
  properties: {
    green: { type: 'boolean' },
    failures: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          check: { type: 'string', description: 'lint, typecheck, tests or scope' },
          detail: { type: 'string' },
        },
        required: ['check', 'detail'],
      },
    },
  },
  required: ['green', 'failures'],
}

const rules = 'Run every command on its own, without `;`, `&&`, `cd` or pipes. Use `pnpm -C <path>` for monorepo packages. Never run tests in watch mode.'

let result = null
for (let round = 1; round <= MAX_ROUNDS; round++) {
  phase('QA')
  result = await agent(
    `Run lint, typecheck, the existing tests and the file scope check for this task. ${rules}\n\nTask: ${task}\nAllowed files: ${files.join(', ') || 'unknown'}`,
    { label: `qa:round-${round}`, phase: 'QA', agentType: 'qa', schema: QA_SCHEMA },
  )

  if (!result) return { green: false, rounds: round, failures: [{ check: 'qa', detail: 'qa agent did not return' }] }
  if (result.green) return { green: true, rounds: round, failures: [] }
  if (round === MAX_ROUNDS) break

  phase('Fix')
  log(`round ${round}: ${result.failures.length} failure(s), fixing`)
  await agent(
    `Fix these failures with the smallest change. Only touch the allowed files. Do not commit. ${rules}\n\nTask: ${task}\nAllowed files: ${files.join(', ') || 'unknown'}\nFailures:\n${result.failures.map(f => `- ${f.check}: ${f.detail}`).join('\n')}`,
    { label: `fix:round-${round}`, phase: 'Fix' },
  )
}

log(`still red after ${MAX_ROUNDS} rounds`)
return { green: false, rounds: MAX_ROUNDS, failures: result.failures }
