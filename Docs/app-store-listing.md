# App Store listing - Bowerbird 1.0.0

Text to paste into App Store Connect. Character counts are checked against
Apple's limits (shown in brackets).

## App information

| Field | Value |
|---|---|
| Name [30] | Bowerbird: Save & Ask (Home Screen name stays "Bowerbird") |
| Subtitle [30] | Find anything you've kept |
| Primary category | Productivity |
| Secondary category | Utilities |
| Price | Free, all regions except China mainland (the app uses on-device generative AI, which needs a separate China filing) |
| Bundle ID | com.cytrix.bowerbird |
| SKU | bowerbird-ios |
| Platforms | iOS (iPhone and iPad) and a native Mac app on the same record (universal purchase). Minimum iOS 26.0 and macOS 26.0, the first versions with the on-device Apple Intelligence model; the app also checks at launch that Apple Intelligence is available. |
| App Store Connect | Apple ID 6847002038, created 2026-12-14. iOS: build 1.0.0 (6) attached to the version, in TestFlight group "Internal" with automatic distribution. macOS (added 2026-12-14): build 1.0.0 (6) attached to macOS version 1.0.0. |
| Age rating | Answer "None" / "No" to every content question. No unrestricted web access (link previews only fetch the title and image of a link the user saved), no user-generated content shared with others, no messaging, no ads. Expected result: 4+ |
| Copyright | 2026 Sagar Khan |
| Privacy Policy URL | https://www.hexobyte.com/bowerbird/privacy.html |
| Support URL | https://www.hexobyte.com/bowerbird/support.html |
| Marketing URL (optional) | https://www.hexobyte.com/bowerbird/ |

## Promotional text [170]

Built on Apple Intelligence. Save anything in a tap, then just ask: Bowerbird reads your photos, documents and links on your device and finds them in seconds.

## Keywords [100]

vault,notes,receipts,documents,organizer,search,scan,warranty,passport,links,reminders,private,AI

## Description [4000]

Bowerbird is a private vault for the things you keep. Save photos, documents, links and notes without filing them, then find them by asking in plain language. Built on Apple Intelligence, it reads, sorts and answers right on your device.

SOUND FAMILIAR?
• You message yourself in a chat app so you won't forget a code, an address or an idea, then scroll for ages to find it again.
• You save a reel or a video to watch later, and later it's nowhere to be found.
• You screenshot a receipt, a ticket or where you parked, and it sinks among thousands of photos.
• A recipe lives in one app, a link in another and a note in a third.
Bowerbird is one place for all of it. Share it in a tap, and ask for it when you need it.

SAVE IN A TAP
• Share to Bowerbird from any app: links, text, photos, videos, audio, PDFs and any other file, several at once.
• Or tap + to scan a document, take a photo, pick files, paste or write a quick note.
• No folders to choose. New saves land in your Inbox, ready to check when you have a moment.

IT READS WHAT YOU SAVE
• Text in photos and PDFs is read on your device, so a photo of a receipt is as searchable as a note.
• Links get their title and preview.
• Apple Intelligence suggests a clear title, a short description and the collection that fits. You confirm; nothing is set without you.

JUST ASK
• "When does my passport expire?" "What's the cabin Wi-Fi?" "Where did I park?"
• Ask answers in plain words and shows the saves it used, so you can check.
• Library and Spotlight are there when you'd rather browse or search.

NEVER MISS A DATE
• Return windows, warranty ends, renewals and expiry dates found in your saves become suggested reminders.
• Confirm the ones you want and get a notification before the day.
• Expired documents can move to Archived on their own. Nothing is deleted.

PRIVATE BY CONSTRUCTION
• Everything is read on your device. There is no Bowerbird server and no cloud AI.
• Lock the app with Face ID or Touch ID, and hide IDs and documents so they need Face ID to open. Hidden items never show in Spotlight.
• Sync between your devices uses your own iCloud, or keep your vault on one device only.
• No account, no ads, no tracking. Export everything at any time.

MADE FOR EVERY SCREEN
• iPhone, iPad and the unfolded iPhone Duo, with a sidebar on wider screens.
• Light, dark or system appearance, and three app icons to choose from.

FREE
Every feature is free. No ads, purchases or subscriptions.

REQUIRES APPLE INTELLIGENCE
Bowerbird is built on Apple Intelligence. It needs an iPhone or iPad that supports Apple Intelligence, running iOS 26 or later, with Apple Intelligence turned on.

## What's New (version 1.0.0)

First release.

## App Privacy (privacy "nutrition label")

**Data Not Collected.** Answer "No, we do not collect data from this app".

Reasoning, if asked:
- The developer has no server, account system, analytics or advertising SDKs. `PrivacyInfo.xcprivacy` declares no tracking and no collected data types.
- Saved items, text read from them, reminders and the profile name/photo stay on the device, and with iCloud sync on, in the user's private CloudKit database and iCloud key-value store. Apple's guidance treats data the developer cannot access (private CloudKit database) as not collected.
- Apple Intelligence runs on device (Foundation Models); no Private Cloud Compute or third-party AI.
- Link previews (LinkPresentation) request the saved URL directly from that site; nothing is sent to the developer.

Export compliance: `ITSAppUsesNonExemptEncryption = NO` is set in the Info.plist (only Apple's standard encryption).

## App Review Information

**Sign-in required:** No. Bowerbird has no accounts.

**Contact:** Sagar Khan, bowerbird@hexobyte.com (add a phone number in App Store Connect).

### Notes [4000]

Thank you for reviewing Bowerbird.

WHAT IT DOES
Bowerbird is a personal vault for one person. Users save photos, documents, links, notes and files (from the share sheet or the + button), and the app reads them on device: text with Vision, link titles with LinkPresentation, dates with NSDataDetector, and with Apple Intelligence (the Foundation Models framework) a title, description and collection. Users find things again by asking in plain language (the Ask tab), which shows the saved items it used.

HOW TO TEST
1. Open Bowerbird, enter any name on the welcome screen (or skip), and allow notifications if you like.
2. Tap + and choose Note, Paste or Link (for example https://www.apple.com), or share a photo or PDF from Photos or Files with "Bowerbird".
3. New saves appear in the Inbox. Open one to see the text read from it, the suggested title and collection, and any dates found (for example "Return by" on a receipt). Tap Keep.
4. In Ask, type a question about what you saved, for example "apple website" or the name of a note.
5. Settings > Privacy: "Lock with Face ID" and "Hide IDs and documents".

APPLE INTELLIGENCE
Bowerbird is built on Apple Intelligence and opens only where the on-device model is available (SystemLanguageModel.default.availability). On a device that isn't eligible it shows a screen explaining the requirement. If Apple Intelligence is turned off it asks the user to turn it on in Settings > Apple Intelligence & Siri, and opens once it is on. While the model is still downloading it waits and opens by itself. Please review on an iPhone or iPad with Apple Intelligence turned on.

BACKGROUND MODES
- remote-notification: used only by SwiftData with CloudKit to keep the user's own devices in sync.

DATA AND PRIVACY
No data is collected by the developer. The vault is stored on the device and, if the user is signed in to iCloud and has not turned on "Keep on this device only", in the user's private CloudKit database. There's no account, server, analytics or advertising. All AI runs on device.

PERMISSIONS
- Camera: only when the user chooses Scan Document or Take Photo.
- Face ID: only when the user turns on the app lock or hidden items.
- Notifications: local reminders the user confirms for dates found in saves.

EXTENSIONS
- "Bowerbird" share extension: copies what the user shares into the app group, shows a preview and a collection picker.
- "Save to Bowerbird" action: saves in one tap without the sheet.

## macOS version

The same app record carries a native Mac app (universal purchase, same bundle ID). macOS version 1.0.0 has its own description, screenshots, What's New, review notes and build; name, subtitle, category, privacy answers, price and age rating are shared with iOS. Promotional text, keywords, URLs, copyright and the review contact are the same as iOS.

### Mac description [4000]

Bowerbird is a private vault for the things you keep. Save documents, screenshots, links and notes without filing them, then find them by asking in plain language. Built on Apple Intelligence, it reads, sorts and answers right on your Mac.

SOUND FAMILIAR?
• You message yourself in a chat app so you won't forget a code, an address or an idea, then scroll for ages to find it again.
• You save a reel or a video to watch later, and later it's nowhere to be found.
• You take a screenshot of a receipt, a ticket or an error message, and it sinks into your Desktop.
• A recipe lives in one app, a link in another and a note in a third.
Bowerbird is one place for all of it. Save it in a moment, and ask for it when you need it.

SAVE FROM ANYWHERE
• Quick save from the menu bar or with ⌥⌘V in any app: whatever is on the clipboard, a new screenshot, a file or a quick note, straight to your Inbox.
• Drop files, PDFs, images or links anywhere in the window, several at once.
• New Note, New Link and Choose Files are in the File menu, with keyboard shortcuts.
• No folders to choose. New saves land in your Inbox, ready to check when you have a moment.

IT READS WHAT YOU SAVE
• Text in images and PDFs is read on your Mac, so a screenshot of a receipt is as searchable as a note.
• Links get their title and preview.
• Apple Intelligence suggests a clear title, a short description and the collection that fits. You confirm; nothing is set without you.

JUST ASK
• "When does my passport expire?" "What's the cabin Wi-Fi?" "When do I return the headphones?"
• Ask from the toolbar, and see the matching saves with the text read from them.
• The inspector shows any save at a glance: its reminder, its collection and the text found in it.
• Saves also show up in Spotlight.

NEVER MISS A DATE
• Return windows, warranty ends, renewals and expiry dates found in your saves become suggested reminders.
• Confirm the ones you want and get a notification before the day.

PRIVATE BY CONSTRUCTION
• Everything is read on your Mac. There is no Bowerbird server and no cloud AI.
• Lock the app with Touch ID, and hide IDs and documents so they need Touch ID to open. Hidden items never show in Spotlight.
• Sync with your iPhone and iPad through your own iCloud, or keep your vault on this Mac only.
• No account, no ads, no tracking.

ONE PURCHASE, EVERY DEVICE
Bowerbird is free on Mac, iPhone and iPad. No ads, purchases or subscriptions.

REQUIRES APPLE INTELLIGENCE
Bowerbird is built on Apple Intelligence. It needs a Mac with Apple silicon that supports Apple Intelligence, running macOS 26 or later, with Apple Intelligence turned on.

### Mac What's New

First release.

### Mac review notes [4000]

Thank you for reviewing Bowerbird for Mac.

WHAT IT DOES
Bowerbird is a personal vault for one person. Users save files, images, PDFs, links and notes, and the app reads them on device: text with Vision, link titles with LinkPresentation, dates with NSDataDetector, and with Apple Intelligence (the Foundation Models framework) a title, description and collection. Users find things again by asking in plain language from the toolbar search field.

HOW TO TEST
1. Open Bowerbird. Enter any name on the welcome screen (or skip), and allow notifications if you like.
2. Use the + button in the toolbar (or File > New Note, New Link, Choose Files) to save something, or drag a file or image into the window.
3. Press Option-Command-V in any app, or use the tray icon in the menu bar, to open Quick save: save the clipboard, take a screenshot, choose a file or type a note.
4. New saves appear in Inbox. Select one to see the text read from it, the suggested title and collection, and any dates found. Click Keep.
5. Type a question in the "Ask your vault" field, for example the name of a note.
6. Bowerbird > Settings > Privacy: "Lock with Touch ID" and hiding IDs and documents.

APPLE INTELLIGENCE
Bowerbird is built on Apple Intelligence and opens only where the on-device model is available (SystemLanguageModel.default.availability). On a Mac that isn't eligible it shows a screen explaining the requirement. If Apple Intelligence is turned off it asks the user to turn it on in System Settings > Apple Intelligence & Siri, and opens once it is on. While the model is still downloading it waits and opens by itself. Please review on a Mac with Apple Intelligence turned on.

GLOBAL SHORTCUT
Option-Command-V is registered with RegisterEventHotKey only to open Bowerbird's own Quick save window. The app does not monitor keystrokes and needs no Accessibility or Input Monitoring permission.

BACKGROUND MODES AND SYNC
SwiftData with CloudKit keeps the user's own devices in sync through their private iCloud database (remote notifications are used only for that).

DATA AND PRIVACY
No data is collected by the developer. The vault is stored on the Mac and, if the user is signed in to iCloud and has not turned on "Keep on this Mac only", in the user's private CloudKit database. There's no account, server, analytics or advertising. All AI runs on device.

PERMISSIONS
- Files: only files the user chooses or drops into the window (App Sandbox, user-selected read-write).
- Screen recording: only when the user clicks Screenshot in Quick save, which uses the system screenshot tool.
- Touch ID: only when the user turns on the app lock or hidden items.
- Notifications: local reminders the user confirms for dates found in saves.

## Screenshots

Style: flat Bower teal background, serif headline (New York) with one italic phrase, framed app screen running off the bottom edge; a sand-colored "Private by construction" card closes each set. Raw captures are in `Docs/review/screenshots/`, framed store images in `Docs/review/store/`, made with `python3 Tools/store-screenshots/render.py`. Captures use the built-in sample vault (Debug build launched with `-sampleVault -profileName Maya`), light mode, status bar at 9:41.

| App Store Connect slot | Files | Simulator | Size |
|---|---|---|---|
| iPhone 6.3" (iPhone with Dynamic Island, medium display) | `store/iphone/01-08` | iPhone 18 Pro | 1206 x 2622 |
| iPad 13" | `store/ipad/01-06` | iPad Pro 13-inch (M5) | 2064 x 2752 |
| iPhone Duo | `store/duo/01-03` inner screen, `04-08` outer screen | iPhone Duo (`--display=3` inner, `--display=1` outer) | 2853 x 2007 and 1398 x 2034 |
| Mac | `store/mac/01-06` | Mac Debug build, see below | 1440 x 900 |

Mac captures: the sandboxed Debug app can't read a hooks folder outside its container, so a copy of the Debug build is re-signed ad hoc without entitlements (sample vault only, no iCloud) and started with `open -n --env BOWERBIRD_DEBUG_HOOKS=<folder> Bowerbird.app --args -sampleVault -profileName Maya -hasSeenWelcome YES`, then `open Bowerbird.app` again to bring up the main window. Each screen is set with a hooks command (`section:`, `query:`, `quicksave`) and captured with `screencapture -x -o -l<window id>`, which keeps the glass sidebar that the hooks' own `shot:` flattens. The window is 1180 x 760 at 1x and sits pixel for pixel on the 1440 x 900 canvas. The Mac Reminders screen is left out of the set; its white header band is fixed from build 3.

Share shot (iPhone `06-share`): a receipt photo (`Oakline receipt.jpg`, drawn for the purpose) added with `xcrun simctl addmedia`, opened in Photos and shared. The frame shows the share sheet with Bowerbird in the app row; the "Save to Bowerbird" sheet is cropped from a second capture and floated over the lower part. In the simulator the drafted note only repeats the file name (Vision can't read the image there), so it was removed with Remove and the sheet shows its default line.

Headlines: "Everything worth keeping, one question away", "Just ask", "It reads what you save", "Never miss a return date", "Sorted for you", "Save from any app", "Folded or open", "On every device", "Private by construction". The "On every device" card is built from the Mac home, iPad library and iPhone Ask captures; the privacy card is always last.

## CloudKit

Before the first App Store or TestFlight build is used with real data, deploy the development schema of `iCloud.com.cytrix.bowerbird` to Production in the CloudKit Console (Schema > Deploy Schema Changes).
