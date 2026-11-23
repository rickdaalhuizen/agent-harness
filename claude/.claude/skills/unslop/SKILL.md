---
name: unslop
description: Rewrites text to remove AI writing patterns and keeps its facts. Use on docs, PR descriptions, commit messages and any prose that should read as written by a person.
argument-hint: "<text or file>"
disable-model-invocation: true
allowed-tools: Read Edit
---

Text: $ARGUMENTS

Scan for the patterns below, rewrite, keep the meaning and the tone.

- No trailing "-ing" phrase that adds no fact ("highlighting...", "ensuring...").
- No vague attribution ("experts believe"). Name the source or delete it.
- No AI vocabulary: additionally, crucial, delve, enhance, foster, landscape, pivotal, showcase, testament, underscore, vibrant.
- "is" or "has", not "serves as", "stands as", "boasts", "features".
- No "not just X, but Y". State the point.
- Don't force ideas into threes.
- One name per thing. Repeat it.
- No "from X to Y" unless X and Y sit on a real scale.
- A colon goes before a list or an example, never mid-sentence as a connector.
- No bold label that restates its line.
- Sentence case headings. No decorative emojis. Straight quotes.
- No chatbot phrases ("I hope this helps!").
- Cut filler: "in order to" becomes "to", delete "it is important to note that".
- One hedge at most: "may".
- No generic conclusion. State specific plans or facts.
- No abstract metaphor nouns (substrate, wedge, vector, nexus, scaffolding, paradigm, north star, flywheel). Use the concrete word.
- Name the mechanism or the number, not how it feels. Cut a sentence that could appear unchanged in another project's docs.
- One idea per sentence. Active voice, name the actor.
- Cut adverbs or use a stronger verb. "use", not "utilize" or "leverage".
- No metaphor, aphorism or personified code where a literal phrase exists.
- Whole sentences with articles and verbs. Spell out arrows and abbreviations.
