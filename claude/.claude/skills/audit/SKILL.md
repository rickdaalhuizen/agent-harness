---
name: audit
description: Risk-based audit van tests. Wat weg kan, welke kritieke gaten er zijn, wat te herschrijven.
argument-hint: "[testbestand, bv. @foo.test.ts. Leeg = tests van de diff]"
disable-model-invocation: true
effort: high
allowed-tools: Read Grep Glob Edit Write Bash(git diff *) Bash(git log *) Bash(rg *) Bash(fd *) Bash(pnpm *)
---

Scope: $ARGUMENTS

Doel: een kleinere testset die faalt als een gebruiker schade lijdt. Een test die de mock test of een detail vastpint kost onderhoud en geeft valse zekerheid.

- Bestand genoemd: alleen dat bestand. Leeg met een diff: de tests die de gewijzigde bestanden raken. Leeg zonder diff: alle tests in de repo.
- Eerst een plan zonder code of snippets. Stop daarna en wacht op mijn akkoord.

## Risico per test
Vraag per test: als deze test faalt, verliest een gebruiker dan geld of toegang, of krijgt die een kapotte app?

- **High:** app of feature laadt niet (bv. blank canvas). Verkeerde prijzen, afmetingen of corrupte downstream data. Auth, checkout of state-mutaties met dataverlies.
- **Low:** cosmetische asserts zonder state erachter. Private state, aantal helper-aanroepen, library-defaults. Tests die de mock testen in plaats van gedrag.
- Daartussen: laten staan, niet melden.
- Mockt een test pricing-, measurement- of BOM-modules, dan test hij die rekenlogica niet: REFACTOR naar de echte module als het scenario High is, anders DELETE.

## Plan
Eén tabel, High eerst:

| Actie | Test of scenario | Risico | Waarom en doel |
| --- | --- | --- | --- |

- **DELETE:** Low-tests. Waarom in één zin.
- **REFACTOR:** max 3. Waarom de test niets echts bewijst, en het doel: echte input naar observeerbare output.
- **GAP:** alleen High-scenario's zonder test. Testtype (Playwright voor wat alleen in de browser zichtbaar is, zoals het canvas of een flow over meerdere schermen, anders Vitest) en `Given [x] When [y] Then [business-uitkomst]`.

<example>
| Actie | Test of scenario | Risico | Waarom en doel |
| --- | --- | --- | --- |
| GAP | Prijs bij gewijzigde afmeting | High | Vitest. Given een kast van 80 cm When breedte 120 cm Then prijs volgt de staffel |
| REFACTOR | `price.test.ts`: berekent totaal | High | Mockt `calcPrice`, test dus de mock. Doel: echte `calcPrice` met een echte configuratie |
| DELETE | `Button.test.tsx`: heeft class btn-primary | Low | Pint styling vast, geen state erachter |
</example>

## Na akkoord
Voer alleen uit wat in het plan staat. Draai daarna tests, lint en typecheck.
