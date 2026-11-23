---
name: bug-theories
description: Investigates a complex bug with one agent per theory, tries to refute each, and ranks the survivors. Use when a bug has several plausible causes.
argument-hint: "<symptom>"
disable-model-invocation: true
effort: high
allowed-tools: Read Grep Glob Agent
---

Symptom: $ARGUMENTS (empty: ask for it).

Every agent prompt restates: edit no files, and a theory counts as supported only with `file:line` evidence.

1. Reproduce. Find a read-only command or an existing test that shows the symptom, and run it. Keep the command and the trimmed output that shows the symptom. None found: say so, and the confidence stays low.
2. Theorize. Unless I gave theories, one agent reads the code first and lists at most 3 distinct, testable root-cause theories, one sentence each.
3. Investigate. In one message, one agent per theory with `model: "sonnet"`: "Find evidence for or against this theory in the code, at most 5 references. When the reproduction fits this theory, run it again and add the output. Give the smallest fix when supported."
4. Refute. Per supported theory, one more agent with `model: "haiku"`: "Try to refute this. Rerun the reproduction if there is one. Refuted unless the evidence explains the symptom, reason in two sentences at most."
5. Verdict.
   - No theory survives: list each theory with why it failed, and ask me for more symptoms.
   - One survives: its cause and fix. Confidence is high only with a reproduction that fits, else low, and the next step is to reproduce before fixing.
   - Several survive: the most likely cause and its smallest fix, one sentence each. A theory with a reproduction outweighs one with code reading only. When several apply, say so.
6. Report cause, fix, confidence and the next check. Nothing else.
