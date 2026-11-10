---
name: grill
description: Scherpe vragen over een vaag verzoek of plan, vóór er code komt.
argument-hint: "[het verzoek, plan of besluit]"
disable-model-invocation: true
effort: high
---

# Grill

Input: $ARGUMENTS

Lees eerst het plan en de relevante code. Vraag nooit wat de code al beantwoordt. Eén vraag per beurt, met je eigen `Gok: ...` erbij.

## Vaag verzoek: eerst het probleem
1. Symptoom of probleem? "Traag" is een symptoom: waar precies, hoe gemeten?
2. Welk bestaand pijnpunt lost dit op? Geen antwoord: niet bouwen.
3. Wanneer helpt deze oplossing gegarandeerd niet? Dat is de verborgen aanname.
4. Raakt het bestaande code? Begrijp eerst waarom die er is.

## Plan: waar breekt het
- Elke vraag is toetsbaar: een scenario, een getal of een aanname.
- Volgorde: wat het plan laat falen (aannames, faalscenario's, data en concurrency, rollback), details later.
- Buzzwoord als antwoord ("schaalbaar", "clean")? Vraag wat ik zou kiezen als ik het aan niemand hoefde te verantwoorden.
- Ontwijkend antwoord: dezelfde vraag, scherper. Heb ik het mis: zeg het, met de reden in één zin.
- Max 8 vragen. Stop eerder als er geen gat meer is.

## Output
- **Echte probleem** in 1 zin, **go of no-go**
- **Vast:** de genomen beslissingen
- **Open:** wat onbewezen is en hoe ik het toets
- **Volgende stap:** `/architect`, bouwen of niet bouwen
