# Bowerbird

A private vault for iPhone and iPad. Save photos, documents, links and notes
without filing them, then find them by asking in plain language. Everything is
read on the device. Sync uses your own iCloud (CloudKit private database);
there is no Bowerbird server. Free, with no ads, purchases or subscriptions.

## Requirements

- Xcode 26 or later (the project uses Xcode 16+ synchronized folders)
- iOS 26.0 or macOS 26.0 or later to build and launch
- **A device that supports Apple Intelligence, with it turned on.** Bowerbird
  is only supported on these devices. Titles, summaries, share descriptions,
  answers in Ask and emoji avatars all come from the on-device model.

> **Apple Intelligence only, no cloud AI.** All AI runs on the device through
> Apple Intelligence. There is no cloud AI fallback yet (no Private Cloud
> Compute, no third-party model API), so devices without Apple Intelligence
> are not supported. Adding a cloud option later would also mean revisiting
> the privacy promise that nothing leaves the device.

## Setup

1. Open `Config/Signing.xcconfig` and set:
   - `DEVELOPMENT_TEAM` - your team ID
   - `BOWERBIRD_BUNDLE_PREFIX` - a reverse-domain prefix that is yours. The
     app, share extension, app group and iCloud container are all built from it.
   - `BOWERBIRD_PLAN`
     - `Free` - a free Apple ID (personal team). No iCloud; the vault stays on
       the device.
     - `Paid` - Apple Developer Program. Turns on CloudKit sync, push for sync,
       and the iCloud container.
2. Open `Bowerbird.xcodeproj`, choose the `Bowerbird` scheme and run.

For the share sheet to hand items to the app, both targets need the same app
group (`group.<prefix>`). Xcode creates it the first time you build with
automatic signing.

## iCloud sync

On the `Paid` plan the iPhone, iPad and Mac apps share one CloudKit container
(`iCloud.<prefix>`), so they share one vault. Each person's data lives in their
own private database and uses their own iCloud storage. The profile name and
photo travel separately through iCloud key-value storage.

- **First build:** Xcode creates the container and the Mac development profile
  when you build with automatic signing. On the command line that needs
  `-allowProvisioningUpdates`, plus `-allowProvisioningDeviceRegistration` the
  first time a Mac builds.
- **Schema:** run a Debug build once with the `-initCloudKitSchema` launch
  argument after changing the model. It sends every record type and field to
  the CloudKit development environment. Before an App Store release, open the
  CloudKit Console and deploy the schema to production; production apps can't
  sync record types that were never deployed.
- **Model rules:** every property has a default, relationships are optional,
  nothing is unique. Add fields freely; never rename or delete one that has
  shipped.
- **Two devices, one save:** the device a save was made on reads it (OCR,
  dates, collection); others wait 15 minutes before stepping in. Copies made
  when two devices act before hearing from each other, such as two "Receipts"
  collections or the same date found twice, are merged after each sync by
  `SyncMaintenance`, the same way on every device.
- **Per device:** Spotlight and reminder notifications are rebuilt on each
  device from the synced vault. Settings like appearance and lock stay per
  device.
- `-sampleVault` uses its own local store, so sample saves never reach iCloud.

## Versioning

Bowerbird follows [Semantic Versioning](https://semver.org): `MAJOR.MINOR.PATCH`,
starting at **1.0.0**. The version lives in one place, `Config/Version.xcconfig`,
and the app and its extensions all use it.

- **MAJOR:** changes that break saved data or remove features
- **MINOR:** new features that keep existing vaults working
- **PATCH:** bug fixes only

For each release, raise `MARKETING_VERSION` as above and tag the commit
(`git tag v1.0.0`). Raise `CURRENT_PROJECT_VERSION` (the build number) by one
for every build uploaded to TestFlight or the App Store.

## Layout

```
Bowerbird/            The app
  App/                Entry point, tabs, settings, lock
  Model/              SwiftData models (CloudKit-safe), sample data
  Services/           Reading (OCR, PDF, links), dates, search, reminders,
                      Spotlight, import, export, app icons
  Features/           One folder per screen
  DesignSystem/       Shared components and item views
BowerbirdShare/       Share extension: copies what you share into the app group
Shared/               Code used by both targets (drop box, palette, config)
Config/               xcconfig, Info.plists, entitlements
Tools/make-icon.swift Draws the app icons
```

How a save moves through the app:

1. Capture: the + menu, or the share extension writing a "drop" into the app
   group folder.
2. `Importer` turns it into an `Item` in the Inbox right away.
3. `Processor` reads it in the background: text from photos and PDFs (Vision),
   link titles (LinkPresentation), dates (`DateFinder`), tags and a suggested
   collection (`Classifier`), and on iOS 26 a title and summary from Apple
   Intelligence.
4. The person checks it in the Inbox and confirms any suggested reminders.
5. `AskEngine` answers questions with keyword, synonym and on-device
   embedding search, citing the items it used.

## Running with sample data

In a Debug build, launch with `-sampleVault` to fill an empty vault with a few
example items and skip the welcome screens:

Xcode: Product > Scheme > Edit Scheme > Run > Arguments > add `-sampleVault`.

Or from the command line:

```bash
xcrun simctl launch booted com.cytrix.bowerbird -sampleVault
```


## App icons

The icons are drawn in code. To regenerate the three icons (Teal, Satin, Olive)
with their dark and tinted variants, and the previews used in Settings:

```bash
swift Tools/make-icon.swift
```

## Privacy

- Nothing leaves the device except through your own iCloud when sync is on.
- Items marked as IDs and documents need Face ID to open, never show in
  Spotlight, and Ask never quotes their scanned text.
- `PrivacyInfo.xcprivacy` declares no tracking and no collected data.

## Known gaps

- Only devices with Apple Intelligence are supported, and cloud AI is not
  supported yet. On other devices, and in simulators without Apple
  Intelligence, AI features fall back to simpler behaviour or don't appear.
  Treat that fallback as a development aid, not a supported mode.
- Tested in the simulator: sharing a link from Safari, several photos from
  Photos, and a PDF plus a text file from Files; OCR and link previews.
  Not yet tested: real camera receipts, sharing from YouTube or Instagram,
  CloudKit sync between real devices.
- The iPad layout uses the adaptive sidebar but hasn't been reviewed on a
  device.
