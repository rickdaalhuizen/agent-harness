export const meta = {
  name: 'research',
  description: 'Research a complex integration question in parallel, verify every claim, write a decision document',
  whenToUse: 'Hard integration or design question. Args: {question: string, context?: string}. Returns the document as markdown.',
  phases: [
    { title: 'Plan', detail: 'split into sub-questions' },
    { title: 'Research', detail: 'one agent per sub-question, then a refute pass' },
    { title: 'Write', detail: 'decision document, then a citation check' },
  ],
}

const { question, context = '' } = args ?? {}
if (!question) return { doc: null, reason: 'no question given' }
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
          sources: { type: 'string', description: 'where to look: library docs, our codebase, web, dependency source, arXiv for algorithm, rendering or ML questions' },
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
      items: {
        type: 'object',
        properties: { n: { type: 'number', description: 'number of the claim in the list' }, reason: { type: 'string' } },
        required: ['n', 'reason'],
      },
    },
  },
  required: ['unsupported'],
}

const rules = 'Read-only: do not edit files. Use context7 for library docs, web search for the rest. For arXiv, search with allowed_domains arxiv.org and read the abstract page, and prefer papers with code or a production report over benchmark-only results. Also search our Obsidian vaults with `obsidian vault=<Rick|Flux> search query=<text>` and `obsidian read path=<path>`.'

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
  (found, sub) => {
    if (!found || found.claims.length === 0) return { q: sub.q, claims: [], dropped: [], unknowns: found?.unknowns ?? ['no result'] }
    return agent(
      `Sub-question: ${sub.q}\nClaims:\n${found.claims.map((c, i) => `${i + 1}. ${c.claim} (${c.source})`).join('\n')}\n\nCheck each claim against its source. Report the numbers of the ones that are wrong, outdated or not backed by the source. When unsure, report it as unsupported. ${rules}`,
      { label: `check:${sub.q.slice(0, 40)}`, phase: 'Research', schema: CHECK_SCHEMA, effort: 'low' },
    ).then(check => {
      // a checker that did not return verified nothing, so every claim counts as unverified
      if (!check) return { q: sub.q, claims: [], dropped: found.claims.map(c => ({ ...c, reason: 'checker did not return' })), unknowns: found.unknowns }
      const bad = new Map(check.unsupported.map(u => [u.n, u.reason]))
      return {
        q: sub.q,
        claims: found.claims.filter((_, i) => !bad.has(i + 1)),
        dropped: found.claims.flatMap((c, i) => (bad.has(i + 1) ? [{ ...c, reason: bad.get(i + 1) }] : [])),
        unknowns: found.unknowns,
      }
    })
  },
)

const done = findings.filter(Boolean)
log(`${done.reduce((n, f) => n + f.dropped.length, 0)} unsupported claim(s) dropped`)

phase('Write')
const doc = await agent(
  `Write a decision document for this question: ${question}\nContext: ${context}\n\nVerified findings:\n${JSON.stringify(done, null, 1)}\n\nStructure: Question, Options (with what each costs us), Recommendation (one option, why), Risks, Unverified (unknowns and dropped claims, so nothing is silently assumed), Open questions for the author (only things the sources cannot answer, sharp and specific). Cite sources inline. No intro, no filler, no summary at the end. Write in the language of the question. Return only the markdown.`,
  { label: 'write', phase: 'Write' },
)
if (!doc) return { doc: null, reason: 'writer did not return' }

// the writer can add claims of its own, so the finished document is checked against the verified findings
const audit = await agent(
  `Document:\n${doc}\n\nVerified findings:\n${JSON.stringify(done.map(f => ({ q: f.q, claims: f.claims })), null, 1)}\n\nList every factual statement in the document that none of the verified claims backs. Recommendations and open questions are not factual statements. Quote each statement exactly.`,
  { label: 'cite-check', phase: 'Write', schema: { type: 'object', properties: { unbacked: { type: 'array', items: { type: 'string' } } }, required: ['unbacked'] }, effort: 'low' },
)
const unbacked = audit?.unbacked ?? ['citation check did not return, nothing in this document was checked against the findings']
if (unbacked.length === 0) return { doc }
return { doc: `${doc}\n\n## Not backed by the research\n\n${unbacked.map(s => `- ${s}`).join('\n')}\n` }
