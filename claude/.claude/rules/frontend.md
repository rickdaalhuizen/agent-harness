---
paths:
  - "**/*.{css,scss,html,jsx,tsx,vue,svelte,astro}"
---

# Frontend

## Tokens
- Alleen tokenwaarden van het project (Tailwind-config, `@theme`, CSS-variabelen), zodat elk scherm dezelfde maten en kleuren deelt: geen `p-[13px]`, `text-[#333]`, losse kleur of px. Een waarde zonder token wordt het dichtstbijzijnde token, met het verschil erbij ("design 22px, token 24px").
- Kleuren altijd in `oklch()`, ook in nieuwe tokens.
- Bij standaard Tailwind-spacing alleen `1 2 3 4 6 8 12 16 24`, geen `mt-7` of `p-5`.
- Nog geen styling in het project: plain CSS met custom properties, geen Tailwind toevoegen, zodat de markup leesbaar blijft zonder class-ketens.
- Scheiden met een rand of spacing. Schaduw alleen voor wat boven de pagina zweeft (menu, dialog, toast), nooit samen met een rand.

## Regels
- Per scherm één primaire actie in de accentkleur, de rest secundair of ghost. Accent verder alleen voor links en status.
- Binnen een groep minder ruimte dan tussen groepen (label naar input 8, tussen velden 24). Een kop krijgt meer ruimte boven dan onder.
- Nadruk met grootte, gewicht en tekstkleur, niet met extra kaders, kaarten of iconen.
- Lopende tekst max `65ch`, body 16px, line-height 1.5.
- Getallen in tabellen en kolommen `tabular-nums`, rechts uitgelijnd. IDs, hashes en codes in monospace.
- Elke interactieve component heeft hover, active, `focus-visible` en disabled, klikdoel min 24x24px, op touch 44x44px. Elke view met data heeft loading, empty en error. Een design laat die meestal weg, dus ontwerp ze zelf met dezelfde tokens.
- Label altijd zichtbaar, placeholder is geen label. Een fieldfout staat bij het veld, gekoppeld met `aria-describedby`.
- Destructieve actie: bevestiging met de naam van wat verdwijnt, of undo.
- Beweging alleen als reactie op een actie van de gebruiker: 150 tot 250ms, ease-out, uit bij `prefers-reduced-motion`.
- Copy in sentence case. Knoppen zeggen wat ze doen ("Wijzigingen opslaan", niet "Verzenden"). Marketingwoorden ("supercharge", "seamless", "naadloos") worden wat de gebruiker ermee doet; weet je dat niet, meld ze. Een error zegt wat er misging en wat de gebruiker nu doet.

## Patronen van gegenereerde UI
Bouw ze niet, tenzij het design of de bestaande stijl ze vraagt. Doe wat erachter staat.
- Paars of blauw-naar-paars verloop, gradient-tekst, glow, glassmorphism, halo achter content: effen kleur uit de tokens.
- Drie identieke kaarten met icoon op een rij: lijst, tabel, of één uitgelicht item met de rest kleiner.
- Kaart in kaart: één container, binnenin scheiden met spacing of een divider.
- Gekleurde streep aan de zijkant van een kaart: alleen voor status (fout, waarschuwing).
- Label of pill in kapitalen boven een kop: weg, of de info in de kop zelf.
- Icoon in een gekleurd rondje boven elke kop, emoji als icoon: icoon naast de tekst uit de icon-set van het project, of geen icoon.
- Fade-up op elke sectie, hover-lift op elke kaart: statisch.
- 01 / 02 / 03 bij content die geen volgorde is, `→` achter knoptekst: weg.
- Hero met groot getal en rij stats: een hero die zegt wat het product doet.
- Crème met serif en terracotta, of zwart met neongroen, om "anders" te zijn: de tokens van het project.
