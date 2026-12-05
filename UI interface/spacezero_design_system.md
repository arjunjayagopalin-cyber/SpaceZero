---
name: "SpaceZero — Personal Space Intelligence"
description: "A dark-first macOS mission-control design system pairing deep midnight surfaces and Liquid Glass translucency with electric blue and mint telemetry accents."
---

## Overview

SpaceZero is a personal space intelligence command center for macOS, uniting Apple's native desktop craft with the precision of NASA mission control. The interface is built for long-duration focus in dark environments: deep midnight-blue surfaces replace harsh pure black, while translucent Liquid Glass layers establish spatial hierarchy without heavy shadows or decorative gradients.

Every visual decision serves scientific clarity. Confirmed observations, predictive models, and preliminary findings are visually distinct at a glance, ensuring researchers and enthusiasts never confuse verified measurements with projections.

## Colors

The palette anchors on deep midnight blue (`#0E131E` and `#090E19`) to eliminate light-text halation while evoking deep space. **Electric Blue** (`#3192FC` / `#A6C8FF`) drives primary interactive focus, orbital trajectories, and confirmed telemetry. **Mint** (`#04D899` / `#46F5B4`) signals nominal system health, live feed sync, and verified observations. **Amber** (`#FFB782`) is reserved for predictive models and elevated solar/asteroid advisories, and **Error** (`#FFB4AB`) is reserved strictly for critical threat alerts.

SpaceZero operates primarily in dark mode; all screens apply the `dark` color roles on `dark:bg-dark-background` and `dark:text-dark-on-surface`. Never place text directly on un-scrimmed imagery, and always pair color status with an icon or epistemic label.

```yaml
colors:
  electric-blue: "#2E90FA"
  mint-accent: "#2EE6A6"
  preliminary-violet: "#9E8CFC"
  light:
    primary: "#005CAB"
    on-primary: "#FFFFFF"
    primary-container: "#0075D7"
    on-primary-container: "#FEFCFF"
    secondary: "#006C4B"
    on-secondary: "#FFFFFF"
    secondary-container: "#4EFBB9"
    on-secondary-container: "#00714E"
    tertiary: "#904900"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#B45D00"
    on-tertiary-container: "#FFFBFF"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#93000A"
    background: "#FAF9FF"
    on-background: "#171B27"
    surface: "#FAF9FF"
    surface-dim: "#D6D9EA"
    surface-bright: "#FAF9FF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F1F3FF"
    surface-container: "#E9EDFE"
    surface-container-high: "#E4E8F8"
    surface-container-highest: "#DEE2F2"
    on-surface: "#171B27"
    surface-variant: "#DCE2F1"
    on-surface-variant: "#404753"
    outline: "#717784"
    outline-variant: "#C0C7D5"
    inverse-surface: "#2B303C"
    inverse-on-surface: "#EDF0FF"
    inverse-primary: "#A6C8FF"
  dark:
    primary: "#A6C8FF"
    on-primary: "#00315F"
    primary-container: "#3192FC"
    on-primary-container: "#002851"
    secondary: "#46F5B4"
    on-secondary: "#003825"
    secondary-container: "#04D899"
    on-secondary-container: "#00583C"
    tertiary: "#FFB782"
    on-tertiary: "#4F2500"
    tertiary-container: "#DE7403"
    on-tertiary-container: "#431F00"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    background: "#0E131E"
    on-background: "#DEE2F2"
    surface: "#0E131E"
    surface-dim: "#0E131E"
    surface-bright: "#343946"
    surface-container-lowest: "#090E19"
    surface-container-low: "#171B27"
    surface-container: "#1B1F2B"
    surface-container-high: "#252A36"
    surface-container-highest: "#303541"
    on-surface: "#DEE2F2"
    surface-variant: "#404753"
    on-surface-variant: "#C0C7D5"
    outline: "#8A919E"
    outline-variant: "#404753"
    inverse-surface: "#DEE2F2"
    inverse-on-surface: "#2B303C"
    inverse-primary: "#005FB0"
```

## Typography

SpaceZero pairs **Exo 2** for geometric, aerospace-inspired display and section headings with **Commissioner** for crisp, high-legibility UI copy and **Chivo Mono** for live UTC timestamps, orbital coordinates, launch countdowns, and telemetry figures. All numeric readouts, tables, and countdowns must use `tabular-nums` so live updates never cause horizontal jitter.

```yaml
typography:
  display-lg:
    fontFamily: "Exo 2"
    fontSize: 36px
    fontWeight: 600
    lineHeight: 42px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Exo 2"
    fontSize: 28px
    fontWeight: 600
    lineHeight: 34px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Exo 2"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Exo 2"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "Commissioner"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-md:
    fontFamily: "Commissioner"
    fontSize: 13px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Commissioner"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Commissioner"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0.1px
  label-sm:
    fontFamily: "Commissioner"
    fontSize: 11px
    fontWeight: 600
    lineHeight: 14px
    letterSpacing: 0.4px
  mono-lg:
    fontFamily: "Chivo Mono"
    fontSize: 24px
    fontWeight: 500
    lineHeight: 28px
    letterSpacing: -0.2px
  mono-md:
    fontFamily: "Chivo Mono"
    fontSize: 13px
    fontWeight: 400
    lineHeight: 18px
    letterSpacing: 0px
  mono-sm:
    fontFamily: "Chivo Mono"
    fontSize: 11px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.2px
```

## Layout & Spacing

The macOS desktop shell uses a **NavigationSplitView** architecture: a persistent `232px` Liquid Glass sidebar, a fluid main intelligence canvas with a `12-column` grid (`16px` gutters), and an optional `340px` right inspector drawer. At narrower MacBook Air widths (`1280px` and below), the inspector overlays or collapses cleanly, and multi-column bento grids reflow from 3 columns to 2 or 1 column without horizontal scrolling.

Spacing strictly follows an `8px` base unit (`4px` micro-step for tight badge and icon-label pairs).

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 16px
  gutter-lg: 24px
  gutter-xl: 32px
  section: 40px
  page-margin: 24px
```

## Elevation & Depth

Hierarchy is established through **Liquid Glass** translucency and subtle tonal layering rather than heavy drop shadows:
- **Window Backdrop:** Deepest midnight canvas (`surface-container-lowest`).
- **Sidebar & Unified Toolbar:** Frosted Liquid Glass (`bg-dark-surface-container-low/75 backdrop-blur-xl`) separated by `1px` hairline borders (`border-dark-outline-variant/40`).
- **Intelligence Cards & Chart Panels:** Tonal elevation (`bg-dark-surface-container/80 backdrop-blur-md`) with a subtle `1px` specular top-edge highlight (`border-dark-outline-variant/50`).
- **Do's and Don'ts:** Do not use heavy drop shadows, neon glow blobs, or multi-stop purple/cyan gradients. Keep depth crisp, architectural, and quiet.

## Shapes

Corner radii follow macOS Sequoia/Liquid Glass conventions: generous window-aligned radii on outer panels stepping down inside padded containers.

```yaml
rounded:
  sm: 6px
  DEFAULT: 10px
  md: 12px
  lg: 16px
  xl: 20px
  full: 9999px
```

## Motion & Micro-interaction

Motion is instrument-grade: immediate, restrained, and strictly respectful of `prefers-reduced-motion`. Interactive controls respond within `100ms`, while inspector panels and tab transitions settle cleanly in `220ms` using an ease-out deceleration curve. Never animate layout geometry (`width`, `height`, `top`, `left`); animate `transform`, `opacity`, and color only. No decorative looping animations.

```yaml
motion:
  state-change:
    duration: 100ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 220ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 150ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone:** Precise, calm, and scientifically rigorous—like a senior flight director briefing a mission specialist. Avoid marketing hype or filler.
- **Capitalisation:** Sentence case for all card titles, descriptions, and table headers; title case only for proper mission/object names (e.g., *Europa Clipper*, *Sagittarius A\**).
- **Epistemic Clarity:** Every measurement or event must carry its verification status (*Confirmed*, *Predicted*, *Preliminary*) alongside its UTC timestamp and source agency (e.g., *NASA CNEOS*, *ESA*, *NOAA SWPC*, *EHT Collaboration*).
- **Numbers & Units:** Use SI units (`km`, `AU`, `M☉`, `nT`, `W/m²`) and ISO-style UTC timestamps (`2026-12-05 07:50 UTC`) in `Chivo Mono` with `tabular-nums`.

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Badge** → `@components/badge.html` — `badge-numeric`, `badge-dot`
- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Searchbar** → `@components/searchbar.html` — `searchbar-standard`, `searchbar-with-suggestions`
- **Table** → `@components/table.html` — `table-standard`, `table-interactive`, `table-selectable`
