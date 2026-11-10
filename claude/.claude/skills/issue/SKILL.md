---
name: issue
description: GitHub-issue aanmaken en op het gekoppelde GitHub Project zetten.
argument-hint: "<issue-number | issue description>"
disable-model-invocation: true
allowed-tools: Bash(gh repo view *) Bash(gh issue create *) Bash(find *)
---

Onderwerp: $ARGUMENTS

- Repo en projects: !`gh repo view --json nameWithOwner,projectsV2 2>&1 || true`
- Issue-templates: !`find . -maxdepth 3 -ipath '*issue_template*' -not -path '*/node_modules/*' 2>/dev/null || true`

1. Structuur: de issue-template van de repo als die er is, anders template.md. Titel en body in het Engels, bullets, geen intro.
2. Kun je Context of Acceptance criteria (of de verplichte velden van de repo-template) niet uit dit gesprek invullen? Vraag ernaar, verzin niets.
3. Project: één, gebruik die. Meerdere: vraag welke. Geen: maak het issue zonder project.
4. Maak het issue en koppel het project in één call: `gh issue create --project "<project title>"`.
5. Antwoord met de URL, plus "geen project" als dat zo is.
6. Fout over de `project` scope: geef `! gh auth refresh -s project` en stop.
