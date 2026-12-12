# Christmas Past

An iPhone app: a shared family Christmas tree where each family has an ornament full of photos and videos. It's a Christmas gift for the user's mom and will also be published publicly on the App Store.

- **Plan (source of truth):** `PLAN.md`. Read it before doing anything. Every decision so far is in it.
- **Website:** `docs/` (GitHub Pages: home, `privacy/`, `support/`). Support email: christmas-past-support@proton.me
- **Mockup:** `mockup/`, viewable at https://claude.ai/artifact/6SipDLcaVDpxMy3VcKFGME
- **History:** `notes/brainstorm.md`, `notes/names.md`

## Status (Dec 6, 2026)
- Planning done; version 1 fully specced
- Xcode project created (`ChristmasPast.xcodeproj`): data model, iCloud sync stack, unit tests. One-time manual setup in `SETUP.md`.
- Tree screen built (`Views/Tree/`): drawn tree, twinkling lights, snow, star, ornaments laid out for 1–20, "Turn on the lights" reveal, add-ornament sheet, tree look settings
- Ornament screen built (`Views/Ornament/`): colored header, family message card, gallery by Christmas year, add photos/videos (full-quality photos, 1080p HEVC video, 2-min cap), full-screen viewer (zoom, video, Save to Photos), caption / year / cover / delete, customize (color, name, cover). Demo tree has drawn pretend photos.
- Sharing built (`Model/Sharing.swift`, `Model/Family.swift`, `Views/Family/`): one invite link per tree (Invite sheet with QR code), join screen ("Which one is you?"), family members screen (co-owner, change ornament, view-only, remove), leave / delete tree, welcome + create-tree screens. Real sharing still needs a test on two phones with two Apple IDs.
- Songs built (`Music/`, `Views/Ornament/SongPill.swift`, `SongPickerSheet.swift`): song in the ornament header with speaker button, song picker (search, previews, Christmas favorites), full songs for Apple Music subscribers and 30-second previews otherwise, Settings → Play songs. "Play Through the Years" slideshow on the star (`YearsSlideshow.swift`). Full-song playback still needs a test on a real iPhone with Apple Music.
- Ornament management built (`Views/Tree/OrnamentsSettingsView.swift`, `OrnamentEditorSheet.swift`): Settings → Ornaments, drag to reorder, tap to rename / recolor / delete (asks first; people on it become "just looking")
- App icon (Dec 6, v3): zoomed in on the tree, two tiers with scalloped bough edges, garland, red/gold/blue ornaments above and purple/silver below. v3 lifts the bottom garland 50 and the bottom ornaments 100 (they sat on the bottom edge in v2, which shipped in 1.0). Source `design/AppIcon.svg`; `design/flatten-icon.swift` has the steps to remake the PNG.
- iPad and iPhone Duo support done: universal app (iPad every orientation and resizable windows, iPhone portrait). Gallery and cover picker add columns on wide screens (`PhotoGrid`); top bars keep clear of iPad window buttons (`clearOfWindowControls`, `readWindowControlsWidth` in `Views/Theme.swift`) and the Duo's side status bar. Simulators: iPad Pro 13-inch, iPhone Duo.
- Privacy manifest added (`ChristmasPast/App/PrivacyInfo.xcprivacy`)
- App Store name: **Christmas Past: Photo Tree** (plain "Christmas Past" was taken); home-screen name stays "Christmas Past"; subtitle "An ornament for every family"
- App Store prep done (Dec 6): `AppStore/Listing.md` (every field to paste: subtitle, description, keywords, App Privacy = Data Not Collected, age rating, review notes), `AppStore/Walkthrough.md` (the user's step-by-step: CloudKit schema → Production, App ID check, New App, Archive + upload, TestFlight two-phone test, listing, submit), `AppStore/Screenshots/` (iPhone 6.9" and 6.3", iPad 13", Duo outer/inner; all exact sizes, no alpha). Remake them with `design/screenshots/make.sh` (instructions at its top).
- **Live on the App Store** (1.0 approved Dec 6, 2026)
- Dec 7: invite links failed in the App Store build (owner saw "The invite link hasn't been made yet"). Cause: Production had no `cloudkit.share` record type. iCloud only creates it in Development after a real share is made, and `-InitializeCloudKitSchema` doesn't make one. Fixed Dec 7: Deploy showed no changes even with `cloudkit.share` in Development, so: Reset Environment (Development only), make an invite link from an Xcode run, Deploy Schema Changes (now listed `cloudkit.share`). Verified with a Production-signed test copy on the user's iPhone: link made, no errors. Walkthrough Part 1 now includes this. Production test copy recipe: copy the entitlements, add `com.apple.developer.icloud-container-environment` = `Production`, build Debug for the device with `CODE_SIGN_ENTITLEMENTS=<copy> -allowProvisioningUpdates`, install and launch with `xcrun devicectl device process launch --console ... com.ChristmasPast.app -- -com.apple.CoreData.CloudKitDebug 1` (env `OS_ACTIVITY_DT_MODE=YES`) to read CloudKit errors. The owner's misleading message comes from `inviteURL` throwing `.noLinkYet` when the new share has no URL
- Dec 12: joining sometimes dropped people back on "Which one is you?" (found with two real phones). Cause: saving the join makes `TreeScreen` appear mid-save; its `tidyMyMembership()` saved too, Core Data refused the nested save (error 132001) and `save()` rolled everything back, join included. Real taps in the simulator: 5 of 25 joins undone before, 0 of 25 after (plus 0 of 15 with instant taps). Fix: `PersistenceController.save()` queues a save that arrives during another one; the tidy-up runs in `.task`. Don't save from `.onAppear`. Same change: `AppSession.refresh` keeps the user ID and screen through iCloud hiccups and remembers the ID between launches, and an invite link tapped again opens the tree already on the phone (matched by share zone). That last part still needs a try with a real link.
- To reproduce tap bugs: setting state from code did not trigger it; only real taps (an XCUITest with `-DemoTree 8 -DemoGuest 1`) did
- 1.0.2 (build 3) is ready in the repo: the join fix and the new icon (1.0.1 was the icon only). Needs Archive → Distribute, then a new version in App Store Connect (+ next to iOS App) with "What's New" text, pick the build, submit
- Tip for families: only the tree creator's iCloud storage is used (everyone's photos and videos), and the owner can't be changed later, so the person with iCloud+ space should create the tree and make others co-owners

## Building
- Xcode 27 is at `/Applications/Xcode.app`. If `xcode-select -p` still shows CommandLineTools, prefix commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- Test: `xcodebuild -project ChristmasPast.xcodeproj -scheme ChristmasPast -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO test`
- Unsigned builds have no iCloud permission, and CloudKit stops the app if touched without it. Tests skip iCloud (`PersistenceController.isRunningTests`).
- Simulator without iCloud: build with `CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM=` (keeps the entitlements), and turn on the in-memory demo tree with `xcrun simctl spawn <udid> defaults write com.ChristmasPast.app DemoTree -int 8` (1–20; `defaults delete` to turn off). In Xcode: the `-DemoTree 8` scheme argument. To see the demo as an invited family member (join screen first), also set `DemoGuest -bool YES` (scheme: `-DemoGuest 1`).
- Screenshots: iPhone 17 Pro Max simulator (6.9") exists for these. Clean status bar: `xcrun simctl status_bar <udid> override --time "9:41" --dataNetwork wifi --wifiMode active --wifiBars 3 --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100` (`clear` to undo). The Duo needs `--display=1 --mask=ignored` (outer; without the mask the camera hole shows) or `--display=3` (inner) on `simctl io <udid> screenshot`. On the iPad Pro 13" simulator, `simctl launch` doesn't bring the app forward; tap its icon.
- Terminal git can push: `gh` is logged in and set up as git's credential helper (Dec 6). If `gh` isn't found, add `/opt/homebrew/bin` to PATH.
- Target: submit to the App Store **Mon Dec 14**; Mom opens it Dec 25

## Working with the user
- Keep replies short and plain-spoken
- They like seeing mockups before building
- Commit and push to `main`
