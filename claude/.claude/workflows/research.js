export const meta = {
  name: 'research',
  description: 'Research a complex integration question in parallel, write a decision document, check it against the sources',
  whenToUse: 'Hard integration or design question. Args: {question: string, context?: string}. Returns the document as markdown.',
  phases: [
    { title: 'Plan', detail: 'split into sub-questions' },
    { title: 'Research', detail: 'one agent per sub-question' },
    { title: 'Write', detail: 'decision document, then a citation check against the sources' },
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

const rules = 'Read-only: do not edit files. Use context7 for library docs, web search for the rest. For arXiv, search with allowed_domains arxiv.org and read the abstract page, and prefer papers with code or a production report over benchmark-only results. Also search our Obsidian vaults with `obsidian vault=<Rick|Flux> search query=<text>` and `obsidian read path=<path>`.'

phase('Plan')
const plan = await agent(
  `Question: ${question}\nContext: ${context}\n\nSplit this into at most ${MAX_SUBQUESTIONS} independent sub-questions that together answer it. Skim our codebase first so the sub-questions fit what exists. ${rules}`,
  { label: 'plan', phase: 'Plan', schema: PLAN_SCHEMA, effort: 'medium' },
)
const subs = (plan?.subquestions ?? []).slice(0, MAX_SUBQUESTIONS)
if (subs.length === 0) return { doc: null, reason: 'no sub-questions' }

phase('Research')
const findings = await parallel(
  subs.map(sub => () =>
    agent(
      `Overall question: ${question}\nSub-question: ${sub.q}\nLook in: ${sub.sources}\n\nAnswer with concrete claims, each with a source (URL, doc section or file:line). Never state a claim you cannot source. List what you could not find as unknowns. ${rules}`,
      { label: `research:${sub.q.slice(0, 40)}`, phase: 'Research', schema: CLAIMS_SCHEMA, effort: 'medium' },
    ).then(found => ({ q: sub.q, claims: found?.claims ?? [], unknowns: found?.unknowns ?? ['no result'] })),
  ),
)

phase('Write')
const doc = await agent(
  `Write a decision document for this question: ${question}\nContext: ${context}\n\nFindings:\n${JSON.stringify(findings, null, 1)}\n\nStructure: Question, Options (with what each costs us), Recommendation (one option, why), Risks, Unverified (the unknowns, so nothing is silently assumed), Open questions for the author (only things the sources cannot answer, sharp and specific). Cite sources inline. No intro, no filler, no summary at the end. Write in the language of the question. Return only the markdown.`,
  { label: 'write', phase: 'Write', effort: 'high' },
)
if (!doc) return { doc: null, reason: 'writer did not return' }

// one citation pass over the finished document catches both a wrong source and a claim the writer added
const audit = await agent(
  `Document:\n${doc}\n\nFindings with sources:\n${JSON.stringify(findings, null, 1)}\n\nCheck every factual statement in the document. It needs a finding behind it, and that finding's source must say what the statement says: open the source when unsure. Recommendations and open questions are not factual statements. List each statement that fails, quoted exactly, with the reason. When unsure, list it. ${rules}`,
  {
    label: 'cite-check',
    phase: 'Write',
    effort: 'medium',
    schema: {
      type: 'object',
      properties: { unbacked: { type: 'array', items: { type: 'object', properties: { statement: { type: 'string' }, reason: { type: 'string' } }, required: ['statement', 'reason'] } } },
      required: ['unbacked'],
    },
  },
)
if (!audit) return { doc: `${doc}\n\n## Not checked\n\nThe citation check did not return, so nothing in this document was checked against its sources.\n` }
if (audit.unbacked.length === 0) return { doc }
return { doc: `${doc}\n\n## Not backed by the sources\n\n${audit.unbacked.map(u => `- "${u.statement}": ${u.reason}`).join('\n')}\n` }
