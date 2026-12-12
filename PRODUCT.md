# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users

One person, in everyday life rather than at work. They save things on the go (receipts, IDs and passports, warranties, the Wi-Fi password, a link to read later, a recipe video, a parking photo) at the moment they meet them, usually from the share sheet or a quick capture. Later they need one of those things fast, often in a hurry or away from home, and ask for it in plain language instead of remembering where it went.

Not a team or family tool, and not a home-inventory app.

## Product Purpose

Bowerbird is a private vault: save anything without filing it, then find it by asking. It reads what is saved (text in photos and PDFs, link titles, dates), suggests a title and collection, turns dates it finds into reminders the person confirms, and answers questions with the items it used.

Success means the person trusts it enough to drop things in without sorting, and gets the right item back in seconds when they ask.

## Positioning

- Everything is read on the device by Apple Intelligence and Vision. There is no Bowerbird server and no cloud AI; nothing personal leaves the device.
- Sync and backup use the person's own iCloud (CloudKit private database), not an account with Bowerbird.
- Completely free: no ads, purchases, subscriptions, tips or donations. Running costs are kept near zero by design.
- Answers, not just search results: Ask cites the saved items behind each answer.
- Dates inside saved content (returns, expiries, renewals) become suggested reminders.
- Deep iOS integration: share extension for every content type, Spotlight, App Intents.

## Operating Context

- Capture: the share sheet from any app (links, text, images, video, audio, PDFs, any file, several at once), or the in-app + menu (scan document, take photo, photos and videos, files, paste, link, note).
- New saves land in the Inbox, are read in the background, and the person confirms titles, dates and collections there.
- Finding: Ask (plain-language questions), Library (everything, by type and collection), Home (recent saves, coming-up reminders, collections).
- Sensitive items can be hidden behind Face ID or Touch ID.
- Used one-handed on iPhone, at a desk on iPad and Mac, and on the unfolded iPhone Duo.

## Capabilities and Constraints

- Devices: iPhone, iPad and Mac, one SwiftUI codebase. iPhone and iPad ship today; the native Mac app is committed for 1.0 but not yet built. Watch is not in scope.
- Requires a device that supports Apple Intelligence, with it turned on. iOS 18 minimum to launch; Apple Intelligence features (titles, summaries, answers, emoji avatars) need iOS 26.
- Data: SwiftData models kept CloudKit-safe. Free developer accounts run without iCloud (vault stays on device); paid accounts turn on CloudKit sync.
- No third-party analytics or SDKs.
- Terminology used in the app: saves, Inbox, Ask, Library, Collections, Reminders, Coming up, Recent saves, "hidden" items, "read on this device".
- Undecided: adding a cloud AI option later (would mean revisiting the nothing-leaves-the-device promise).

## Brand Commitments

- Name: Bowerbird. App Store name "Bowerbird: Save & Ask", subtitle "Find anything you've kept".
- Icon: "Blue treasure" (teal background, white bower arch, blue orb), drawn by `Tools/make-icon.swift`.
- Voice: plain, calm and short. Example from onboarding: "Save it in a tap, then just ask when you need it. No folders, no filing, no digging." Say "this device", not "this iPhone".
- An existing design system ("Satin Bower") lives in code (`Shared/Palette.swift`, `Bowerbird/DesignSystem/`). It is not yet recorded in DESIGN.md.
- Settings keeps a Light / Dark / System appearance switch, default System, at the owner's request.
- Trademark clearance and domain are not done yet.

## Evidence on Hand

- Sample vault: `Bowerbird/Model/` sample data, loaded with the `-sampleVault` launch argument.
- Feature research: https://claude.ai/artifact/PKt6Kwj8ySpVZU67xkpRYa
- Design boards and prototype: https://claude.ai/artifact/48aBAZdrEk2poiZB66EUbG
- No testimonials, reviews, user counts or press exist. Do not invent them.

## Product Principles

1. Private by construction: if a feature needs data to leave the device, it does not ship that way.
2. Zero filing: saving takes one step; sorting is suggested, never required.
3. Ask, then show your work: answers point to the items they came from.
4. Nothing set without consent: suggested titles, collections and reminders wait for the person to confirm.
5. Free forever, so cost never shapes the experience.

## Accessibility & Inclusion

Full iOS support: Dynamic Type up to accessibility sizes, VoiceOver labels and traits on every control, Reduce Motion respected, and WCAG AA contrast in light and dark.
