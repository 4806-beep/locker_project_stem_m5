# SmartDoorLock Mobile UI — Design System (`DESIGN.md`)

## 1. Visual Identity & Core Principles
- **Theme:** Formal Minimalist Security & Smart Access — **White, Emerald Green & Charcoal Black**
- **Approach:** **Mobile-First** (primary viewport `390×844`, gracefully scaling down to `320px` and `1.5×` text size)
- **Minimal Text Mandate:** Eliminate multi-line prose, cartoon mascots, and redundant explanations. Communicate state and actions through crisp **Kubai Line-Duotone icons**, clear color contrast, numeric countdowns, and concise **1–4 word Thai labels**.
- **User-Friendly Ergonomics:** Primary action pinned in the bottom thumb zone (`56px` height), minimum `48×48px` touch targets, generous whitespace, calm card hierarchy, and instant visual feedback (`0% → 50% → 100%`).

## 2. Color Palette (WCAG 2.2 AA `>= 4.5:1`)
| Role | Hex | Usage |
| --- | --- | --- |
| Primary Brand (Formal Emerald) | `#0F7A4A` | Primary CTAs, active nav highlights, Kubai accent strokes, Online/Open status |
| Brand Pressed (Deep Forest) | `#0A5C36` | Active press state, high-contrast green ink |
| Brand Soft Surface | `#ECFDF3` | Active pill background, subtle positive highlights |
| Brand Soft Border | `#B7E4CE` | Soft borders for green badges and selected tiles |
| Charcoal Black (Primary Ink) | `#111827` | Headings, 4-digit PIN numerals, Kubai primary strokes, Locked security badge |
| Secondary Ink | `#374151` | Secondary labels, inactive icons |
| Subtle Ink | `#52606D` | Timestamps, helper captions |
| Pure White Surface | `#FFFFFF` | Cards, inputs, bottom navigation, modals |
| Off-White Canvas | `#F7F9F8` | Page background with crisp sage-neutral tint |
| Hairline Border | `#E3EAE6` | Crisp `1px` card & divider lines |
| Warning / Countdown | `#B45309` on `#FFFBEB` | Unlocked-waiting-open badge, PIN expiry timer |
| Alert / Emergency | `#B91C1C` on `#FEF2F2` | Tamper alerts, destructive confirmation, emergency stop |

## 3. Typography (`Google Sans`)
- **Headline / Display:** `22–24px`, Bold (`700`), `#111827`, tight line-height `1.3`
- **4-Digit PIN Numerals:** `32px`, Bold (`700`), `tabular-nums`, wide tracking (`0.22em`), `#111827`
- **Card / Section Title:** `16–18px`, SemiBold (`600`), `#111827`
- **Body / Row Label:** `14–15px`, Regular/Medium (`400–500`), `#374151`
- **Status Pills / Nav Labels:** `12–13px`, SemiBold (`600`), `tabular-nums` for timers

## 4. Iconography (Kubai Line / Line-Duotone)
- **Grid & Stroke:** `24×24` optical grid, smooth geometric corners, `2px` rounded stroke (`stroke-linecap: round`, `stroke-linejoin: round`)
- **Formal Two-Tone (`line-duo`):** Primary structure in Charcoal Black (`#111827`) + secondary detail/accent in Formal Emerald Green (`#0F7A4A`)
- **Emblem Badges:** Circular/squircle white or `#ECFDF3` badges (`44–56px`) with crisp `#E3EAE6` / `#B7E4CE` border framing a Kubai `line-duo` icon — replacing playful illustrations.

## 5. Layout & Spacing (8px Scale)
- **Page Margin:** `16px` horizontal (`12px` on `320px`)
- **Card Padding:** `16px–20px`, corner radius `16px` (`ROUND_TWELVE` / `16px` cards, `12px` inputs/buttons, `999px` status pills)
- **Elevation:** Flat precision — crisp `1px` `#E3EAE6` border on `#FFFFFF` cards over `#F7F9F8` canvas (zero heavy drop shadows)
- **Bottom Navigation:** Clean white bar (`64px` height) with emerald pill active indicator and Kubai icons.
