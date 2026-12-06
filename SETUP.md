# One-time setup (by hand)

Things only you can do, in order. Bundle ID: `com.ChristmasPast.app` · iCloud container: `iCloud.com.ChristmasPast.app`

## Today

1. **Select Xcode** (Terminal, asks for your Mac password). The simulator panel in Claude and command-line builds need this.
   ```
   sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
   ```

2. **Push to GitHub.** Open GitHub Desktop → Christmas-past → **Push origin**. (Terminal git on this Mac has no GitHub login, so Claude commits and you push.)

3. **Open the project.** Double-click `ChristmasPast.xcodeproj` in the repo folder.

4. **Sign Xcode into your Apple account** (skip if already done). Xcode → Settings → Accounts → **+** → Apple Account. Your paid team should be listed.

5. **Pick your team.** In the left sidebar click the blue **ChristmasPast** project icon → under Targets pick **ChristmasPast** → **Signing & Capabilities** tab:
   - **Automatically manage signing**: on
   - **Team**: your paid team (not "Personal Team")
   - Xcode registers `com.ChristmasPast.app` with Apple for you.
   - Then pick the **ChristmasPastTests** target and set the same Team.

6. **Check the iCloud container.** Still on Signing & Capabilities for ChristmasPast, in the **iCloud** section:
   - Services: **CloudKit** and **Key-value storage** checked
   - Containers: **iCloud.com.ChristmasPast.app** checked. If it's red or missing, click the refresh button under the list. If it's still missing, click **+** and type `iCloud.com.ChristmasPast.app` exactly. ⚠️ Containers can never be deleted, so check the spelling.
   - **Push Notifications** and **Background Modes → Remote notifications** should already be there. If Background Modes is missing, click **+ Capability**, add it, and tick **Remote notifications**.

7. **Turn on MusicKit** (Apple Developer website). Go to developer.apple.com/account → **Certificates, IDs & Profiles** → **Identifiers** → `com.ChristmasPast.app` → **App Services** tab → tick **MusicKit** → **Save**. Songs are built now: without this, Apple Music members only hear 30-second previews.

8. **Run it on your iPhone.**
   - On the iPhone (first time only): Settings → Privacy & Security → **Developer Mode** → on, then restart.
   - Plug the iPhone into the Mac. In Xcode's top bar, pick your iPhone as the run destination and press **▶**.
   - You should see "Christmas Past" with a **Create a Tree** button. Tap it.

9. **Quick iCloud test** (the day-1 check from the plan). After creating the tree, delete the app from the phone and press ▶ again. Within a minute it should show "Our Christmas Tree" again. That means it came back from iCloud. If it doesn't, tell Claude what you see.

## Later

- **Push the full iCloud layout** (any time, and again on Dec 14): Product → Scheme → Edit Scheme → Run → Arguments → tick `-InitializeCloudKitSchema` → run once on your phone → untick it.
- **Dec 14, before submitting:** CloudKit Console (icloud.developer.apple.com) → `iCloud.com.ChristmasPast.app` → **Deploy Schema Changes** to Production. If this is skipped, the App Store version can't save anything.
- **App icon:** goes in `ChristmasPast/Assets.xcassets/AppIcon` (option C, the tree). Required before uploading.
