# Christmas Past

An iPhone app: a shared family Christmas tree where each family has an ornament full of photos and videos. It's a Christmas gift for the user's mom and will also be published publicly on the App Store.

- **Plan (source of truth):** `PLAN.md`. Read it before doing anything. Every decision so far is in it.
- **Website:** `docs/` (GitHub Pages: home, `privacy/`, `support/`). Support email: christmas-past-support@proton.me
- **Mockup:** `mockup/`, viewable at https://claude.ai/artifact/6SipDLcaVDpxMy3VcKFGME
- **History:** `notes/brainstorm.md`, `notes/names.md`

## Status (Dec 6, 2026)
- Planning done; version 1 fully specced
- Xcode project created (`ChristmasPast.xcodeproj`): data model, iCloud sync stack, placeholder home screen, unit tests. One-time manual setup in `SETUP.md`.
- Next: the tree screen and ornaments from the mockup

## Building
- Xcode 27 is at `/Applications/Xcode.app`. If `xcode-select -p` still shows CommandLineTools, prefix commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
- Test: `xcodebuild -project ChristmasPast.xcodeproj -scheme ChristmasPast -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO test`
- Unsigned builds have no iCloud permission, and CloudKit stops the app if touched without it. Tests skip iCloud (`PersistenceController.isRunningTests`).
- Terminal git can't push (no GitHub login in the shell). Commit here, and the user pushes from GitHub Desktop.
- Target: submit to the App Store **Mon Dec 14**; Mom opens it Dec 25

## Working with the user
- Keep replies short and plain-spoken
- They like seeing mockups before building
- Commit and push to `main`
