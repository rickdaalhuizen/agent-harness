---
name: research
description: Researches a hard integration or design question with parallel agents, writes a decision document and checks every claim against its sources. Use when a wrong choice is expensive.
argument-hint: "<question>, optionally followed by context"
disable-model-invocation: true
effort: high
allowed-tools: Read Grep Glob Agent WebSearch Bash(obsidian *) mcp__context7
model: opus
---

Question: $ARGUMENTS (empty: ask for it).

1. Plan. Skim the codebase, then split the question into at most 4 independent sub-questions. Per sub-question, where to look: library docs, our codebase, the web, dependency source, arXiv for algorithm, rendering or ML questions.
2. Research. In one message, start one read-only agent per sub-question with `model: "sonnet"`. Each prompt restates the overall question, its sub-question, where to look, and these rules:
   - At most 8 claims, each with a source: URL, doc section or `file:line`.
   - State only what you can source. List what you could not find as unknowns.
   - Edit no files.
   - Library docs through context7, the rest through web search. For arXiv, search with `allowed_domains` arxiv.org and read the abstract page. Prefer papers with code or a production report over benchmark-only results.
   - Also search the Obsidian vaults: `obsidian vault=<Rick|Flux> search query=<text>` and `obsidian read path=<path>`.
3. Write. A decision document in the language of the question, under 800 words, sources cited inline, no intro or closing summary: Question, Options (what each costs us), Recommendation (one option, why), Risks, Unverified (the unknowns, so nothing is silently assumed), Open questions for me (at most 5, each one the sources cannot answer).
4. Check. One more read-only agent gets the document and the findings with their sources: "Check every factual statement. It needs a finding behind it, and that source must say what the statement says: open the source when the findings do not confirm it. Recommendations and open questions are not factual. List each failing statement quoted exactly with a one-sentence reason, and each one you cannot confirm."
5. Return the document. Append `## Not backed by the sources` with the failing statements, or `## Not checked` when the check agent returned nothing.
