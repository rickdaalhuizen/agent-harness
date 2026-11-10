export const meta = {
  name: 'research',
  description: 'Research a complex integration question in parallel, verify every claim, write a decision document',
  whenToUse: 'Hard integration or design question. Args: {question: string, context?: string, out?: string, vault?: string, note?: string} (out = file path, vault + note = Obsidian note path).',
  phases: [
    { title: 'Plan', detail: 'split into sub-questions' },
    { title: 'Research', detail: 'one agent per sub-question, then a refute pass' },
    { title: 'Write', detail: 'decision document' },
  ],
}

const { question, context = '', out, vault, note } = args ?? {}
const MAX_SUBQUESTIONS = 4

const PLAN_SCHEMA = {
  type: 'object',
  properties: {
    subquestions: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          q: { type: 'string' },
          sources: { type: 'string', description: 'where to look: library docs, our codebase, web, dependency source' },
        },
        required: ['q', 'sources'],
      },
    },
  },
  required: ['subquestions'],
}

const CLAIMS_SCHEMA = {
  type: 'object',
  properties: {
    claims: {
      type: 'array',
      items: {
        type: 'object',
        properties: {
          claim: { type: 'string' },
          source: { type: 'string', description: 'URL, doc section or file:line' },
        },
        required: ['claim', 'source'],
      },
    },
    unknowns: { type: 'array', items: { type: 'string' } },
  },
  required: ['claims', 'unknowns'],
}

const CHECK_SCHEMA = {
  type: 'object',
  properties: {
    unsupported: {
      type: 'array',
      items: { type: 'object', properties: { claim: { type: 'string' }, reason: { type: 'string' } }, required: ['claim', 'reason'] },
    },
  },
  required: ['unsupported'],
}

const rules = 'Run every command on its own, without `;`, `&&`, `cd` or pipes. Prefer Grep and Read for code, context7 for library docs, web search for the rest. Read-only: do not edit files. Also search our Obsidian vaults with `obsidian vault=<Rick|Flux> search query=<text>` and `obsidian read path=<path>`.'

phase('Plan')
const plan = await agent(
  `Question: ${question}\nContext: ${context}\n\nSplit this into at most ${MAX_SUBQUESTIONS} independent sub-questions that together answer it. Skim our codebase first so the sub-questions fit what exists. ${rules}`,
  { label: 'plan', phase: 'Plan', schema: PLAN_SCHEMA },
)
const subs = (plan?.subquestions ?? []).slice(0, MAX_SUBQUESTIONS)
if (subs.length === 0) return { doc: null, reason: 'no sub-questions' }

const findings = await pipeline(
  subs,
  sub =>
    agent(
      `Overall question: ${question}\nSub-question: ${sub.q}\nLook in: ${sub.sources}\n\nAnswer with concrete claims, each with a source (URL, doc section or file:line). Never state a claim you cannot source. List what you could not find as unknowns. ${rules}`,
      { label: `research:${sub.q.slice(0, 40)}`, phase: 'Research', schema: CLAIMS_SCHEMA },
    ),
  (found, sub) =>
    found && found.claims.length > 0
      ? agent(
          `Sub-question: ${sub.q}\nClaims:\n${found.claims.map(c => `- ${c.claim} (${c.source})`).join('\n')}\n\nCheck each claim against its source. Report the ones that are wrong, outdated or not backed by the source. When unsure, report it as unsupported. ${rules}`,
          { label: `check:${sub.q.slice(0, 40)}`, phase: 'Research', schema: CHECK_SCHEMA, effort: 'low' },
        ).then(check => {
          const bad = new Set((check?.unsupported ?? []).map(u => u.claim))
          return { q: sub.q, claims: found.claims.filter(c => !bad.has(c.claim)), dropped: check?.unsupported ?? [], unknowns: found.unknowns }
        })
      : { q: sub.q, claims: [], dropped: [], unknowns: found?.unknowns ?? ['no result'] },
)

const done = findings.filter(Boolean)
log(`${done.reduce((n, f) => n + f.dropped.length, 0)} unsupported claim(s) dropped`)

phase('Write')
const doc = await agent(
  `Write a decision document for this question: ${question}\nContext: ${context}\n\nVerified findings:\n${JSON.stringify(done, null, 1)}\n\nStructure: Question, Options (with what each costs us), Recommendation (one option, why), Risks, Unverified (unknowns and dropped claims, so nothing is silently assumed), Open questions for the author (only things the sources cannot answer, sharp and specific). Cite sources inline. No intro, no filler, no summary at the end. Write in the language of the question.${vault && note ? ` Save it with \`obsidian vault=${vault} create path="${note}" content=...\`.` : out ? ` Save it to ${out}.` : ' Return the markdown.'}`,
  { label: 'write', phase: 'Write' },
)

return { doc: vault && note ? `saved to ${vault}:${note}` : out ? `saved to ${out}` : doc }
