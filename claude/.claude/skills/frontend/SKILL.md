---
name: frontend
description: Een frontend-feature bouwen in de stijl van het project, naar een design (screenshot of Figma-export) als dat er is, en bijwerken tot de browser klopt.
argument-hint: "[feature] [design.png] [url van de pagina]"
disable-model-invocation: true
allowed-tools: Read Edit Write Grep Glob Bash(pnpm *) mcp__chrome-devtools__navigate_page mcp__chrome-devtools__resize_page mcp__chrome-devtools__take_screenshot mcp__chrome-devtools__list_console_messages mcp__chrome-devtools__evaluate_script
---

Feature: $ARGUMENTS

## Voorbereiden
1. Zoek de bestaande feature die er het meest op lijkt (zelfde soort pagina, lijst, formulier of dialog) en volg die: mappen, routing, data ophalen, state en componenten. Een nieuwe component alleen als geen bestaande past.
2. Data of een endpoint die nog niet bestaat: vraag het, in plaats van mock-data in de feature te bouwen.
3. Met design: lees spacing, font-sizes, kleuren, radii en framebreedte af. Een Figma-export is meestal @2x: deel door 2.
4. Geen tokens in het project: stel eerst een set voor en wacht op akkoord, want die bepaalt elk scherm hierna.
   - Kleur: 4 tot 6 waarden in `oklch()`, genoemd naar hun rol (`surface`, `text`, `muted`, `border`, `accent`, `danger`), niet `gradient-start` of `purple-500`. Grijzen licht getint naar de accentkleur.
   - Type: één familie, of twee die duidelijk verschillen, gekozen bij het onderwerp van het product, met de reden in één zin. Niet Inter, Roboto, Arial, Geist, Space Grotesk of de systeemfont als merkfont. Max 6 sizes en 3 weights.
   - Spacing: 4 8 12 16 24 32 48 64 96.
   - Radius: max 2 waarden (controls, containers). Schaduw: max 2 niveaus.

## Bouwen en vergelijken
1. Bouw de feature, `navigate_page` naar de pagina, `resize_page` naar de framebreedte van het design (zonder design: 1440 en 390), `take_screenshot`. Zonder mobiel design: check op 390 met `evaluate_script` of `document.documentElement.scrollWidth > innerWidth`.
2. Met design: elk verschil als concrete waarde ("gap kaarten 16px, design 24px").
3. Loop de screenshot langs de frontend-regels en de patronen van gegenereerde UI, elk punt met het element erbij ("features-sectie: 3 identieke kaarten met icoon in rondje").
4. Grep de gewijzigde componenten op `-\[`, `#[0-9a-fA-F]{3,8}\b` en, bij standaard Tailwind-spacing, `\b-?(p|px|py|pt|pr|pb|pl|m|mx|my|mt|mr|mb|ml|gap|gap-x|gap-y|space-x|space-y)-(0\.5|1\.5|2\.5|3\.5|5|7|9|10|11|14|20)\b`. Elke hit wordt een token of een stap uit de schaal.
5. Fix en herhaal vanaf 1 tot er geen verschil, patroon of grep-hit meer is en `list_console_messages` geen nieuwe errors geeft. Max 5 rondes, daarna meld je wat nog afwijkt.

## Output
- Wat afwijkt van het design, met de waarden, en waarom (token, beperking)
- Nieuwe tokens en nieuwe componenten, met pad
