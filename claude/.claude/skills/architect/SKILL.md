---
name: architect
description: Eenvoudigste architectuur die werkt, met trade-off, effort in punten en taken.
argument-hint: "[het te ontwerpen onderdeel]"
disable-model-invocation: true
effort: high
---

# Architect

Te ontwerpen: $ARGUMENTS
Leeg: het onderwerp uit dit gesprek.

## Voor je kiest
- Is het probleem nog vaag, zonder concreet symptoom of meetbaar doel? Stop en adviseer `/grill`.
- Lees hoe de codebase vergelijkbare onderdelen al oplost. Kies een nieuw patroon alleen als je benoemt wat het bestaande patroon hier niet kan.

## Output
- **Beperking** die de keuze stuurt: performance, deadline of kennis
- **Keuze** in 1 zin
- **Bestaand patroon** dat je volgt, met bestand:regel, of waarom je ervan afwijkt
- **Sterkste alternatief** en waarom het afvalt
- **Trade-off:** wat je inlevert of wat later duurder wordt

Stop hier en wacht op mijn akkoord.

## Na akkoord
1. Raakt de keuze het datamodel, een publieke API, een nieuwe dependency of infra? Schrijf een ADR met template.md. Heeft de repo al ADR's, volg dan hun locatie en nummering.
2. Bij een feature: check `TaskList`, zodat er geen dubbele taken ontstaan.
3. De eerste taak legt de contracts vast: types, interfaces, schema's.
4. Daarna één `TaskCreate` per verticale slice: data, logica en UI samen, niet per laag. Description: de bestanden en een acceptatiecriterium dat in de browser of met een test te checken is. Volgorde via `blockedBy`.
5. Na elke 2 tot 3 taken een checkpoint-taak: alles groen, kernflow werkt end-to-end.
6. Stop. Ik check de taken.
