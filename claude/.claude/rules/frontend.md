---
paths:
  - "**/*.{css,scss,html,jsx,tsx,vue,svelte,astro}"
---

# Frontend

- Vanilla CSS, CSS Modules in React. No Tailwind, Sass or CSS-in-JS.
- Only the project's tokens as custom properties. A value without a token becomes the nearest token. Colors always in `oklch()`, also tokens you rewrite.
- Numbers in tables and columns `tabular-nums`, right-aligned. IDs, hashes and codes in monospace.
- Mobile first with `min-width` queries. The project's breakpoints, else 390, 768, 1440.
- Always WCAG 2.2 AA.
- Semantic HTML5. No clickable `div` or `span`. ARIA only where no native element exists.
- Every interactive element has hover, active, `focus-visible` and disabled. Every data view has loading, empty and error.
- Labels always visible, a placeholder is not a label.
- One primary action per screen in the accent color.
- Emphasis through size, weight and color, not extra borders, cards or icons. Shadow only for what floats above the page.
- Copy in sentence case. Buttons name their action. No marketing words.
- Motion only in response to a user action, off with `prefers-reduced-motion`.
- Never: gradients, gradient text, glow, glassmorphism, rows of identical icon cards, cards in cards, labels above headings, emoji as icons, `→` after button text, fade-up on every section.
