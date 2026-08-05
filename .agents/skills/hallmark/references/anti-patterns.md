# Anti-patterns — the named tells

The `hallmark audit` verb flags these by name. Every one of these is a signature of AI-generated UI. Seeing one is a problem; seeing two in the same view is a confirmation.

---

## Critical (ships as slop)

### The purple-gradient hero
A hero section with a background gradient from purple to blue or purple to pink, often with white centred text. This is the single most-recognised AI aesthetic.
**Fix.** Pick a single anchor hue. One accent. No gradient backgrounds on heroes. If you want warmth, tint the neutrals.

### Inter-everywhere
Inter (or Roboto, or Open Sans) used as both display and body, with no pairing face. A one-font page is a template page.
**Fix.** Pair a distinctive display face with a refined body face.

### The 3-column feature grid
Three equal columns, each with an icon above a two-line heading above a three-line body. Usually spanned full-width with 24px gap. Every LLM emits this.
**Fix.** Break the grid. Vary column widths. Mix card heights. Remove one card and use negative space. Move the icons inline, not above. Or drop the cards entirely and use typographic rhythm.

### Card-in-card
A bordered container with cards inside it. Or: a card containing another card containing a small "micro-card". Visual nesting with no semantic reason.
**Fix.** Pick one containment layer. Usually the outer one is the wrong one.

### The gradient headline
A headline with `background-clip: text` fill set to a linear gradient (usually purple-to-pink or blue-to-cyan). Signals "AI generated" faster than almost anything else.
**Fix.** Solid ink. Carry emphasis with weight, italic, or a display face — not a gradient fill.

### The side-stripe card
A card with a thick coloured border on one edge (usually left, 4–6px, purple or green). Very recognisable; very 2018-SaaS-AI.
**Fix.** Use a hairline border all around, or no border, or a small accent square beside the heading. Never an asymmetric thick stripe.

### Full-viewport centred hero
`min-height: 100vh` (or `100dvh`), everything centred, one short sentence, one big CTA. The default LLM landing page.
**Fix.** Let the hero be the height of its content. Bias left or right. Put more than a sentence in it.

### Pure black, pure white
`#000000` background or `#ffffff` surface. Both read as flat and synthetic.
**Fix.** Tint toward your anchor hue.

### The AI nav
Wordmark hard-left, 4–5 inline text links centred or right-grouped, a CTA button hard-right, full viewport width, sticky on scroll, white background, 1 px hairline border-bottom.
**Fix.** Pick floating pill, newspaper masthead, brutal slab, terminal command, or edge-aligned minimal.

### The AI footer
4 columns of links (Product · Company · Resources · Legal), social-icon row beneath, copyright line at the very bottom, faint 1 px top-border.
**Fix.** Pick mast-headed, inline single line, dense colophon, statement, letter close, or marquee scroll.

### Aurora-blob background
Flowing organic mesh blobs in purple-to-pink-to-cyan, layered behind hero text.
**Fix.** Solid surface or subtle two-stop CSS gradient + SVG noise.

### Floating-orb decoration
Ambient generic 3D spheres or blurred coloured circles drifting behind the hero.
**Fix.** Cut them. Use a strong typographic anchor.

---

## Major (looks AI-generated)

### Bounce and elastic easing
Buttons that bounce in, icons that wobble on hover.
**Fix.** Exponential ease-out.

### Centred everything
Headline centred, body centred, button centred, section after section of centred columns.
**Fix.** Bias the layout. Wide left margin, narrow right. Break symmetry.

### Italic headers
A roman headline with one word flipped to italic (`Built to <em>think</em>`).
**Fix.** Headers are roman (`font-style: normal`). Carry emphasis with weight, accent colour, or an underline.

### Eyebrow on every section
Every section starts with an uppercase mono-cap eyebrow (`01 / EXAMPLES`, `02 / WHAT'S INSIDE`).
**Fix.** Default OFF. Ship with zero eyebrows unless the macrostructure explicitly requires ordinal numbering.
