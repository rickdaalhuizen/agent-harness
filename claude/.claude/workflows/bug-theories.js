export const meta = {
  name: 'bug-theories',
  description: 'Investigate a bug with one agent per theory, try to refute each, then rank the survivors',
  whenToUse: 'Complex bug with several plausible causes. Args: {symptom: string, theories?: string[]} (theories are generated when omitted).',
  phases: [{ title: 'Theorize' }, { title: 'Investigate' }, { title: 'Verdict' }],
}

const { symptom, theories: given } = args ?? {}
const MAX_THEORIES = 3

const THEORIES_SCHEMA = {
  type: 'object',
  properties: { theories: { type: 'array', items: { type: 'string' } } },
  required: ['theories'],
}

const EVIDENCE_SCHEMA = {
  type: 'object',
  properties: {
    supported: { type: 'boolean' },
    evidence: { type: 'string', description: 'file:line references and what they show' },
    fix: { type: 'string', description: 'smallest fix, empty if not supported' },
  },
  required: ['supported', 'evidence', 'fix'],
}

const REFUTE_SCHEMA = {
  type: 'object',
  properties: { refuted: { type: 'boolean' }, reason: { type: 'string' } },
  required: ['refuted', 'reason'],
}

const RANK_SCHEMA = {
  type: 'object',
  properties: {
    cause: { type: 'string' },
    fix: { type: 'string' },
    confidence: { type: 'string', enum: ['high', 'medium', 'low'] },
    next: { type: 'string', description: 'what to check if confidence is not high, else empty' },
  },
  required: ['cause', 'fix', 'confidence', 'next'],
}

const rules = 'Read-only: do not edit files. Run every command on its own, without `;`, `&&`, `cd` or pipes. Prefer Grep and Read.'

phase('Theorize')
let theories = given
if (!theories || theories.length === 0) {
  const out = await agent(
    `Symptom: ${symptom}\n\nList up to ${MAX_THEORIES} distinct, testable root-cause theories for this bug. Look at the code first. ${rules}`,
    { label: 'theorize', phase: 'Theorize', schema: THEORIES_SCHEMA },
  )
  theories = (out?.theories ?? []).slice(0, MAX_THEORIES)
}
if (theories.length === 0) return { cause: null, reason: 'no theories' }

const results = await pipeline(
  theories,
  theory =>
    agent(
      `Symptom: ${symptom}\nTheory: ${theory}\n\nFind evidence for or against this theory in the code. Set supported=true only with concrete file:line evidence. ${rules}`,
      { label: `investigate:${theory.slice(0, 40)}`, phase: 'Investigate', schema: EVIDENCE_SCHEMA },
    ),
  (found, theory) =>
    found && found.supported
      ? agent(
          `Symptom: ${symptom}\nTheory: ${theory}\nEvidence: ${found.evidence}\n\nTry to refute this. Check whether the evidence really explains the symptom. When unsure, refuted=true. ${rules}`,
          { label: `refute:${theory.slice(0, 40)}`, phase: 'Investigate', schema: REFUTE_SCHEMA, effort: 'low' },
        ).then(v => (v && !v.refuted ? { theory, ...found } : null))
      : null,
)

const survivors = results.filter(Boolean)
log(`${survivors.length}/${theories.length} theories survived`)
if (survivors.length === 0) return { cause: null, reason: 'all theories refuted', theories }

phase('Verdict')
const verdict = await agent(
  `Symptom: ${symptom}\n\nSurviving theories with evidence:\n${survivors.map((s, i) => `${i + 1}. ${s.theory}\n   Evidence: ${s.evidence}\n   Fix: ${s.fix}`).join('\n')}\n\nPick the most likely root cause and its smallest fix. If several apply, say so in cause. ${rules}`,
  { label: 'verdict', phase: 'Verdict', schema: RANK_SCHEMA },
)

return { ...verdict, survivors: survivors.map(s => s.theory) }
