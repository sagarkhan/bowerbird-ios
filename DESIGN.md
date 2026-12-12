---
name: Bowerbird
description: A private vault you save into without filing and find things in by asking.
colors:
  bower-teal: "#0E6B5C"
  bower-teal-dark: "#45C2A8"
  on-teal: "#FFFFFF"
  on-teal-dark: "#0B1F1B"
  teal-wash: "#E2EFEC"
  teal-wash-dark: "#163029"
  teal-wash-text: "#0A5246"
  teal-wash-text-dark: "#8FE0CE"
  satin-violet: "#5B47D6"
  satin-violet-dark: "#A99BFF"
  violet-wash: "#EEEBFF"
  violet-wash-dark: "#25203F"
  violet-ink: "#3F2FB0"
  violet-ink-dark: "#CFC6FF"
  date-amber: "#9A4A08"
  date-amber-dark: "#F2AE5B"
  amber-wash: "#FDF3E4"
  amber-wash-dark: "#33261A"
  amber-edge: "#F1D9B5"
  amber-edge-dark: "#4A3722"
  linen-ground: "#F4F3EF"
  linen-ground-dark: "#121110"
  card: "#FFFFFF"
  card-dark: "#1C1B19"
  card-recessed: "#F1F0EB"
  card-recessed-dark: "#262421"
  ink: "#121417"
  ink-dark: "#F3F1EC"
  ink-secondary: "#4A505A"
  ink-secondary-dark: "#B4B0A8"
  separator: "#EEECE6"
  separator-dark: "#2E2C29"
  pane-rule: "#D9D6CE"
  pane-rule-dark: "#3A3834"
  danger: "#B3261E"
  danger-dark: "#FF8A80"
typography:
  display:
    fontFamily: "SF Pro (system), Large Title text style"
    fontSize: "34pt"
    fontWeight: 700
    lineHeight: "41pt"
  headline:
    fontFamily: "SF Pro (system), Title 2 text style"
    fontSize: "22pt"
    fontWeight: 700
    lineHeight: "28pt"
  section:
    fontFamily: "SF Pro (system), Title 3 text style"
    fontSize: "20pt"
    fontWeight: 700
    lineHeight: "25pt"
  title:
    fontFamily: "SF Pro (system), Headline text style"
    fontSize: "17pt"
    fontWeight: 600
    lineHeight: "22pt"
  body:
    fontFamily: "SF Pro (system), Body text style"
    fontSize: "17pt"
    fontWeight: 400
    lineHeight: "22pt"
  label:
    fontFamily: "SF Pro (system), Subheadline text style"
    fontSize: "15pt"
    fontWeight: 600
    lineHeight: "20pt"
  meta:
    fontFamily: "SF Pro (system), Subheadline text style"
    fontSize: "15pt"
    fontWeight: 400
    lineHeight: "20pt"
  group-header:
    fontFamily: "SF Pro (system), Footnote text style, uppercased"
    fontSize: "13pt"
    fontWeight: 600
    lineHeight: "18pt"
  caption:
    fontFamily: "SF Pro (system), Caption text style"
    fontSize: "12pt"
    fontWeight: 600
    lineHeight: "16pt"
rounded:
  thumb: "12pt"
  group: "14pt"
  tile: "16pt"
  card: "22pt"
  capsule: "9999pt"
spacing:
  hairline: "2pt"
  tight: "4pt"
  snug: "8pt"
  gap: "10pt"
  row: "12pt"
  inset: "16pt"
  section: "22pt"
  roomy: "24pt"
  hero: "40pt"
components:
  button-primary:
    backgroundColor: "{colors.bower-teal}"
    textColor: "{colors.on-teal}"
    typography: "{typography.title}"
    rounded: "{rounded.capsule}"
    height: "50pt"
    width: "100%"
  button-secondary:
    backgroundColor: "{colors.card-recessed}"
    textColor: "{colors.ink}"
    typography: "{typography.label}"
    rounded: "{rounded.capsule}"
    padding: "0 16pt"
    height: "44pt"
  chip:
    backgroundColor: "{colors.card}"
    textColor: "{colors.ink}"
    typography: "{typography.label}"
    rounded: "{rounded.capsule}"
    padding: "0 12pt"
    height: "34pt"
  card:
    backgroundColor: "{colors.card}"
    rounded: "{rounded.card}"
    padding: "16pt"
  item-thumbnail:
    backgroundColor: "{colors.card-recessed}"
    textColor: "{colors.ink-secondary}"
    rounded: "{rounded.thumb}"
    size: "52pt"
  item-tile:
    backgroundColor: "{colors.card-recessed}"
    rounded: "{rounded.tile}"
  match-highlight:
    backgroundColor: "{colors.violet-wash}"
    textColor: "{colors.violet-ink}"
  on-device-badge:
    textColor: "{colors.violet-ink}"
    typography: "{typography.caption}"
  reminder-line:
    textColor: "{colors.date-amber}"
    typography: "{typography.group-header}"
  archived-tag:
    backgroundColor: "{colors.amber-wash}"
    textColor: "{colors.date-amber}"
    typography: "{typography.caption}"
    rounded: "{rounded.capsule}"
    padding: "3pt 8pt"
---

# Design System: Bowerbird

## Overview

**Creative North Star: "The Quiet Keeper"**

Bowerbird looks after the things a person chose to keep: passports, receipts, the Wi-Fi password. Its look should earn the trust you give a careful, discreet keeper. It is steady and warm, and it never shows off. Most of every screen is a warm linen ground and plain white cards set in San Francisco. Colour is rare, and when it appears it means something specific: teal is the one thing to do, violet is what the device read for you, amber is a date that matters.

The keeper never shouts. Nothing glows or animates for its own sake, and nothing looks like a dashboard. It should not feel like a cold productivity tool (grey enterprise surfaces, dense tables, blue on everything). It should not feel like a flashy AI app either (gradients, sparkles, glowing purple everywhere). AI shows up quietly, as violet text and an "On-device" mark, not as spectacle.

It is native first. Navigation, sheets, menus, switches and lists are Apple's own. Brand comes through only where the platform leaves room: the tint, the warm neutrals, collection colours and glyphs, and the voice.

**Key Characteristics:**
- Warm linen ground with solid white cards; flat, with depth from tone rather than shadow.
- Three accents, each with one job: teal for the action, violet for AI, amber for time.
- Eight collection hues, always paired with an SF Symbol glyph.
- San Francisco through Dynamic Type text styles; bold section titles, quiet secondary text.
- Continuous rounded corners and capsules throughout; Liquid Glass only on floating controls.
- Every colour has a designed dark-mode pair.

## Colors

A warm, low-chroma neutral world with three narrow semantic accents and a soft collection palette. Every colour is a light/dark pair (`Palette` in `Shared/Palette.swift`); the `-dark` tokens are the dark-mode half. Under Increase Contrast, the accents, secondary text, recessed fill, separator and pane rule switch to stronger values (separators reach 3:1 against cards).

### Primary
- **Bower Teal** (#0E6B5C, dark #45C2A8): the main action on a screen only, such as the primary button, the capture +, the selected sidebar row and icons in empty states. In dark mode text on it switches to **On Teal** dark (#0B1F1B) to keep 8.6:1 contrast.
- **Teal Wash** (#E2EFEC, dark #163029) with **Teal Wash Text** (#0A5246, dark #8FE0CE): soft teal panels such as the "new saves to check" card and the selected sidebar row.

### Secondary
- **Satin Violet** (#5B47D6, dark #A99BFF): anything the on-device AI found or wrote, such as the "Text read on this device" label and AI-suggested collections.
- **Violet Wash** (#EEEBFF, dark #25203F) with **Violet Ink** (#3F2FB0, dark #CFC6FF): matched words in Ask results, AI suggestion chips and the On-device badge.

### Tertiary
- **Date Amber** (#9A4A08, dark #F2AE5B): dates, reminders, "Expires", "Return by", "in 3 days" and archived-expired tags.
- **Amber Wash** (#FDF3E4, dark #33261A) and **Amber Edge** (#F1D9B5, dark #4A3722): suggested-reminder cards and their border.

### Neutral
- **Linen Ground** (#F4F3EF, dark #121110): the page background everywhere.
- **Card** (#FFFFFF, dark #1C1B19): content surfaces, row groups and cards.
- **Card Recessed** (#F1F0EB, dark #262421): thumbnails without an image, secondary buttons and inset fields.
- **Ink** (#121417, dark #F3F1EC): primary text.
- **Ink Secondary** (#4A505A, dark #B4B0A8): subtitles, metadata, group headers and counts.
- **Separator** (#EEECE6, dark #2E2C29): row dividers and chip outlines.
- **Pane Rule** (#D9D6CE, dark #3A3834): the visible line between side-by-side panes on iPad and Mac.
- **Danger** (#B3261E, dark #FF8A80): destructive actions only.

### Collection hues
Eight Okabe-Ito-based families, each a strong/soft pair (`CollectionHue` in `Bowerbird/Model/VaultCollection.swift`): amber, sky, green, sun, blue, vermilion, plum and slate. Strong is used for the glyph and tag text, soft for the badge or tag fill. Items with no collection take a hue from their kind (note amber, link sky, photo green, document blue, video vermilion, audio plum, file slate).

### Named Rules
**The One Teal Rule.** Bower Teal marks the one main action on a screen and is never decoration. If two things on a screen are teal-filled, one of them is wrong.

**The Violet Means AI Rule.** Satin Violet appears only where the on-device AI read, matched, suggested or answered. Buttons, headings and decoration are never violet.

**The Amber Means Time Rule.** Date Amber is reserved for dates, deadlines, reminders and expiry. A non-date in amber reads as a warning that does not exist.

**The Glyph Always Rule.** A collection colour never appears without its SF Symbol glyph or name, so colour is never the only signal.

## Typography

**UI Font:** San Francisco (SF Pro) through Dynamic Type text styles, with no custom faces. The one exception is avatar initials, which use SF Rounded semibold.

Character: plain and confident. Bold weights carry the structure (titles, section heads), and regular weights in Ink Secondary carry everything supporting. Sizes follow the user's reading size; the points below are the default Large size.

### Hierarchy
- **Display** (Large Title, bold, 34pt): top-level screen titles (Library, Inbox, Reminders, Ask).
- **Headline** (Title 2, bold, 22pt): item titles on detail screens and welcome headings.
- **Section** (Title 3, bold, 20pt): section heads such as "Coming up", "Collections" and "Recently saved" (`SectionTitle`, marked as a header for VoiceOver).
- **Title** (Headline, semibold, 17pt): row titles and primary button labels.
- **Body** (Body, 17pt): notes, extracted text and form fields.
- **Label** (Subheadline, semibold, 15pt): chips, secondary buttons and tile titles.
- **Meta** (Subheadline, regular, 15pt): row subtitles ("Document, 12 Dec") and empty-state messages, in Ink Secondary.
- **Group Header** (Footnote, semibold, 13pt, uppercased): date group labels ("TODAY", "THIS WEEK") with a right-aligned count, plus reminder lines in amber.
- **Caption** (Caption, semibold, 12pt): collection tags, the On-device badge and archived tags.

## Layout

- **Margins:** 16pt page inset on iPhone; cards pad 16pt inside.
- **Rhythm:** 22pt between Home sections, 20pt between date groups, 8 to 12pt inside rows, 10pt between grid tiles.
- **Rows:** 52pt thumbnail, 12pt gap to text, 3pt between title and subtitle.
- **Grids:** item grids use 2 columns on compact width, otherwise one column per 230pt of width (at least 3), in a masonry layout with 10pt gaps. Collection cards adapt with a 160pt minimum width.
- **Reading widths:** lists, forms and reading screens (Inbox, Reminders, Ask, Settings, item detail, Home's saves column) cap at 760pt via `.readableWidth()`; grids that earn more columns (Library and its pushed lists) cap at 1100pt via `.readableWidth(ColumnWidth.wide)`; compact Home caps at 720pt. All centered. When a tab's root screen is centered, its title goes inline so it doesn't sit alone at the far left edge.
- **Horizontal rows:** chip and card rows use `.edgeToEdge()`: they scroll to the screen edge while their first item lines up with the 16pt margin.
- **Split view:** on iPad, Mac and unfolded Duo, Home uses a sidebar (290 to 400pt, ideal 330pt) beside the saves, divided by the Pane Rule. When upright and the sidebar floats over the saves, picking something closes it.
- **Navigation:** the system tab bar (Home, Inbox, Reminders, Library, Search) as a bar only, never a tab sidebar. Floating toolbar clusters sit top-trailing.

## Elevation & Depth

Flat, with depth from tone. Linen Ground sits behind, white Cards sit on it, and Card Recessed sits inside cards. Content never floats.

Shadows are reserved for a few hero objects:

**Shadow Vocabulary**
- **Hero icon** (`black 15%, radius 12, y 8`): the app icon on the welcome screen.
- **Share hero** (`black 18%, radius 24, y 10`): the preview image in the share extension sheet.
- **Selection mark** (`black 15%, radius 2, y 1`): the selection circle over grid images, for legibility on photos.

### Named Rules
**The Solid Content Rule.** Content sits on solid surfaces. Liquid Glass (iOS 26, or ultra-thin material earlier) is only for floating controls such as toolbar clusters and the capture button cluster, never for cards or rows.

## Shapes

All corners use the continuous (squircle) style.

- **Card** (22pt): Home cards, panels and grouped content blocks.
- **Tile** (16pt): grid cards, save cards and image tiles.
- **Group** (14pt): smaller grouped containers and sheet elements.
- **Thumb** (12pt): row thumbnails (scales with size in grids).
- **Collection badge:** a rounded square at 28% of its size, soft hue fill and strong hue glyph.
- **Capsule:** every button, chip, tag and floating control.
- **Borders:** almost none. Chips on a white fill get a 1pt Separator outline; suggested-reminder cards use Amber Edge.

## Components

### Buttons
Calm and pill-shaped, one loud button per screen at most.
- **Primary** (`button-primary`): full-width Bower Teal capsule, 50pt tall, Title-weight label in On Teal. Pressed drops to 85% opacity; disabled shows teal at 40%.
- **Secondary** (`button-secondary`): Card Recessed capsule, 44pt minimum height, 16pt side padding, Label type in Ink. Pressed drops to 70% opacity.
- **Toolbar and menu actions:** system toolbar items with SF Symbols in Bower Teal, grouped in glass capsules.

### Chips and tags
- **Chip** (`chip`): 34pt capsule, 12pt side padding, Label type, optional small leading symbol. On white it gets a 1pt Separator outline; filled variants drop the outline (for example Violet Wash for AI suggestions).
- **Collection tag:** caption-semibold capsule with glyph and name in the hue's strong colour on its soft fill, 3 by 8pt padding.
- **Archived tag** (`archived-tag`): the same shape in amber, reading "Archived · expired 24 Nov 2026".

### Cards and rows
- **Card** (`card`): white, 22pt corners, 16pt padding, full width.
- **Item row:** thumbnail (52pt, 12pt corners) then title (Title, 2 lines max), subtitle (Meta), an optional collection tag, an optional violet-highlighted snippet (3 lines) and an optional amber reminder line with a bell. A lock glyph trails hidden items. The whole row is one VoiceOver element.
- **Item thumbnail** (`item-thumbnail`): the real image when there is one, otherwise the kind's SF Symbol on Card Recessed. Videos get a small play disc.
- **Save card:** recent saves look like what they are. A photo or link shows its picture, a note shows its words, and anything without a picture gets its hue and a symbol. Nothing is a grey square.

### AI marks
- **Match highlight** (`match-highlight`): matched words in Violet Ink on Violet Wash, semibold.
- **On-device badge** (`on-device-badge`): `lock.shield` plus "On-device" in caption-semibold Violet Ink, shown on every AI reading or answer.

### Selection
- **Selection mark:** `checkmark.circle.fill` or `circle`, palette-rendered, before list rows or top-trailing on grid cards over a white disc. Selecting changes the title to "N selected", with Select All, Share and Done in the toolbar.

### Empty states
- **Empty state:** a centered 34pt semibold SF Symbol in Bower Teal, a Title-weight line and a Meta message, with 28pt padding.

### Navigation
- **Tab bar:** the system tab bar with Search as its own role tab. Badges show Inbox and suggested-reminder counts.
- **Home sidebar:** profile greeting with avatar, an Ask field, the "new saves to check" teal-wash card, Coming up, and a Collections list with badge, name and count. The selected row gets a Teal Wash fill.

### Mac
- **Window:** one main window. Sidebar (Home, Inbox, Reminders, Library, then Collections with their glyph and count, Settings… at the foot), the saves in a grid of tiles, and the chosen save in the inspector (⌥⌘I). Inbox and Reminders reuse the iOS lists.
- **Tiles:** 4:3 picture or kind glyph on the collection's soft hue, title and subtitle under it. The selected tile gets a Teal Wash fill and a 2pt Teal ring. Click selects, double-click opens the file in its own app, the link in the browser, or a note in an item window.
- **Inspector:** preview, title, collection chip, amber reminder rows, the violet "Text read on this Mac" box with the On-device mark, then Open and Share. Hidden items show a lock card until Touch ID.
- **Saving:** New save in the toolbar (note, link, files, clipboard), File menu shortcuts, a dashed Teal drop overlay over the whole window, and Quick save from the menu bar or ⌥⌘V in any app.
- **Ask:** the toolbar search field (⌘K) swaps the grid for matches, best match first.

## Do's and Don'ts

### Do:
- **Do** take every colour from `Palette` or `CollectionHue` light/dark pairs; never a single raw hex.
- **Do** keep Bower Teal (#0E6B5C / #45C2A8) for the one main action per screen.
- **Do** mark AI output with Satin Violet and the On-device badge, and nothing else with violet.
- **Do** show dates and reminders in Date Amber (#9A4A08 / #F2AE5B).
- **Do** pair every collection colour with its SF Symbol glyph.
- **Do** use Dynamic Type text styles and SF Symbols; check large accessibility sizes and dark mode.
- **Do** use continuous corners: 22pt cards, 16pt tiles, 12pt thumbnails, capsules for controls.
- **Do** use system controls, menus, sheets and the system tab bar.

### Don't:
- **Don't** let it drift toward a cold productivity tool: grey enterprise surfaces, dense tables, blue on everything.
- **Don't** make AI flashy: no gradients, sparkles, glows or purple washes beyond the match highlight.
- **Don't** add drop shadows to cards or rows; depth comes from Linen Ground, Card and Card Recessed.
- **Don't** put Liquid Glass behind content; it is for floating controls only.
- **Don't** use teal, violet or amber decoratively or outside their single job.
- **Don't** show a grey placeholder square for an item; use its picture, its words, or its hue and symbol.
- **Don't** hard-code point sizes for text (the avatar initials are the one sized exception).
