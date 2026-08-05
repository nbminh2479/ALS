# Slop Test Gates — The 57 Verification Rules

Before handing back any UI code, Hallmark runs these verification gates.

## 1. Visual & Layout Gates
- **Gate 01 (No Purple Hero Gradient)**: No linear/radial gradient background on hero sections with purple/cyan hue combinations.
- **Gate 02 (Typography Pairings)**: Primary display font and body font must come from a designated pairing. Never use Inter as both display and body.
- **Gate 03 (Asymmetric Grids)**: Grid columns must vary in width (e.g. 7:5, 8:4, 5:7) or offset cards vertically. No uniform 3-equal-column grids.
- **Gate 04 (Single Containment Layer)**: Never put cards inside cards.
- **Gate 05 (Solid Headline Fill)**: Headlines must use solid color. No `background-clip: text` gradient fill.
- **Gate 06 (Uniform Hairline Borders)**: Card borders must be 1px around all edges or omitted entirely. No 4-6px thick single-edge side stripes.
- **Gate 07 (Tinted Neutrals)**: Backgrounds must be tinted OKLCH neutrals (e.g., `oklch(0.98 0.01 240)`), never pure `#000000` or `#ffffff`.

## 2. Microinteraction & State Gates
- **Gate 20 (All 8 Interactive States)**: Interactive elements must define styles for `default`, `hover`, `focus-visible`, `active`, `disabled`, `loading`, `error`, `success`.
- **Gate 21 (Exponential Easing)**: Transitions must use `cubic-bezier(0.16, 1, 0.3, 1)` or exponential ease-out. No bounce/elastic keyframes.

## 3. Responsive & Mobile Gates
- **Gate 34 (No Horizontal Scroll)**: Root `overflow-x: clip` applied on `html` and `body`.
- **Gate 49 (No Multi-line Buttons/CTAs)**: Primary buttons and nav items must maintain single-line text on 320px screens.
- **Gate 50 (Flexible Grid Tracks)**: Image-bearing grid tracks use `minmax(0, 1fr)`.

## 4. Pre-emit Self-Critique Scoring
Score 1–5 on 6 axes:
1. **Philosophy** (Does this design refuse AI defaults?)
2. **Hierarchy** (Is focal point crystal clear?)
3. **Execution** (Are contrast, spacing, tokens clean?)
4. **Specificity** (Is it tailored to the exact brief?)
5. **Restraint** (Is decoration minimal and semantic?)
6. **Variety** (Does it differ from prior project pages?)
