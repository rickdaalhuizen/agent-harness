Read abstracts only unless noted. Check a claim before quoting it.

- arXiv 2602.11988: repository context files do not generally improve task success and raise cost by over 20%. Repo overviews don't help. Developer-written files help slightly, LLM-generated files hurt.
- arXiv 2607.27250: context strategy does not move correctness for Claude Code or Codex. Failures are implementation skill, not missing repo knowledge.
- arXiv 2602.12670 (SkillsBench): curated skills raise pass rate from 33.9% to 50.5%. Skills with at most 3 modules beat larger bundles.
- arXiv 2608.23067: skills cut Pass@2 by 1.3 to 4.2% and raise token cost by 72 to 394%. An irrelevant skill of equal length reproduces most of the loss. Anti-pattern rules beat example-heavy content.
- arXiv 2507.11538 (snippet only): instruction following decays as the number of instructions grows, and earlier instructions are favoured.
- arXiv 2511.21654 and 2512.21028 (snippets only): agents hardcode test cases and edit tests, and "don't use the tests" alone is weak. No paper tests code comments as a hack channel, so the comment rule is a preference.
- Claude Code docs, skills.md: body under 500 lines, `description` plus `when_to_use` truncated at 1,536 characters, state what to do rather than narrating, standing instructions survive compaction and one-time steps do not.
- Anthropic docs, agent-skills/best-practices.md: add only what Claude lacks, `description` at most 1,024 characters, references one level deep, write evaluations before the skill and record a baseline.
- Anthropic docs, prompting best practices: explain why, say what to do instead of what not to do, soften "CRITICAL: you MUST" to plain wording.
- Claude Code docs, memory.md: CLAUDE.md under 200 lines, specific beats vague.
- Claude Code docs, output-styles.md: a style is an instruction, use a hook for guarantees.
