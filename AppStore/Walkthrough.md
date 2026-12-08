# Submitting Christmas Past: step by step

About 2 hours of clicking, plus waiting on Apple. Do the parts in order. Everything you'll paste is in [Listing.md](Listing.md).

You'll need: the Mac with Xcode, your iPhone and cable, and your Apple Developer login.

---

## Part 1: Send the iCloud layout to Apple (10 min)

The app stores trees in iCloud. Apple keeps two copies of the iCloud setup: **Development** (what Xcode builds use) and **Production** (what App Store and TestFlight copies use). Production starts out empty. Until you copy the layout over, the App Store version can't save anything.

1. Open `ChristmasPast.xcodeproj`. Plug in your iPhone and pick it as the run destination in Xcode's top bar.
2. **Product → Scheme → Edit Scheme… → Run → Arguments.**
   - Tick `-InitializeCloudKitSchema`
   - Make sure `-DemoTree 8` is **not** ticked
   - Close
3. Press **▶** and let the app open on the phone. In Xcode's console at the bottom, wait for **"CloudKit schema initialized."** (search the console for "schema" if it scrolls by).
4. Press **■** to stop. Go back to Edit Scheme and **untick** `-InitializeCloudKitSchema`.
5. **Make one invite link.** Press **▶** again. In the app, create a tree, then tap **+ → Invite Family** and wait for the link and QR code. (iCloud only adds the sharing piece, `cloudkit.share`, to the layout after a real link is made. Skip this and the App Store version can't make invite links.)
6. Go to **icloud.developer.apple.com** → **CloudKit Database** → pick the container **iCloud.com.ChristmasPast.app** at the top.
7. Make sure it says **Development**. Under **Schema → Record Types** you should see `CD_Tree`, `CD_Ornament`, `CD_Member`, `CD_MediaItem`, `CD_MediaFile` **and `cloudkit.share`**. If any are missing, tell Claude.
8. Click **Deploy Schema Changes…** (bottom of the left sidebar), check the list, and click **Deploy**. Then switch to **Production** → Record Types and check `cloudkit.share` made it. If Deploy says there's nothing to deploy but `cloudkit.share` is missing from Production: **Reset Environment…** (Development only; Production isn't touched), redo step 5, then deploy again.

Done. You only do this again if a future update changes what the app saves.

## Part 2: Check the App ID (2 min)

developer.apple.com/account → **Certificates, IDs & Profiles** → **Identifiers** → `com.ChristmasPast.app`:

- **Capabilities** tab: **iCloud** (with CloudKit) and **Push Notifications** are ticked
- **App Services** tab: **MusicKit** is ticked. Without it, Apple Music members only get 30-second previews.

If anything was unticked, tick it and **Save**.

## Part 3: Create the app in App Store Connect (5 min)

1. **appstoreconnect.apple.com** → **Apps** → **+** → **New App**.
2. Fill in:
   - Platforms: **iOS**
   - Name: `Christmas Past: Photo Tree`
   - Primary language: **English (U.S.)**
   - Bundle ID: **com.ChristmasPast.app** (pick it from the list)
   - SKU: `christmaspast1` (only you see this)
   - User access: **Full Access**
3. **Create.**

(Plain "Christmas Past" is taken. The name under the icon on the phone stays "Christmas Past".)

## Part 4: Upload the app (20 to 40 min, mostly waiting)

1. In Xcode's top bar, set the run destination to **Any iOS Device (arm64)**.
2. **Product → Archive.** Takes a few minutes. The Organizer window opens when it's done.
3. Select the new archive → **Distribute App** → **App Store Connect** → **Distribute** (keep the default options). Xcode signs it for the App Store and uploads it.
4. Wait for Apple's email saying the build **has completed processing** (usually 5 to 30 minutes).

If you ever upload again (a fix after testing, or after a rejection), the build number has to go up first: click the blue **ChristmasPast** project → **General** → **Build**, and change `1` to `2`.

## Part 5: Try the real thing with TestFlight (30 min, strongly recommended)

TestFlight copies use **Production** iCloud, just like the App Store version. This is the only way to check Part 1 worked before Mom gets it.

1. App Store Connect → your app → **TestFlight** tab. When the build shows up, click **Internal Testing → +**, make a group (call it "Family"), and add yourself.
2. On your iPhone, install **TestFlight** from the App Store, open the email invite, and install Christmas Past.
3. Check:
   - Create a tree, add an ornament and a couple of photos
   - Delete the app, reinstall it from TestFlight, and open it. Within a minute your tree should come back. **That's the proof that Production iCloud works.**
   - Pick a song. With Apple Music, the whole song should play.
4. **Two-phone sharing test** (the one thing not tested yet): Invite → send the link to a second iPhone signed in to a **different Apple Account**. It should open to "Which one is you?". Pick an ornament, add a photo, and check it shows up on your phone.
   - The second phone needs TestFlight too. The simplest way: App Store Connect → **Users and Access** → **+**, add that person's Apple Account email with the **Marketing** role (the lowest role TestFlight accepts), then add them to your Family test group. You can remove them after.
5. Delete this test tree when you're done (Settings → Delete Tree) so you can make Mom's real one.

If anything goes wrong, stop here and tell Claude what happened. Don't submit yet.

## Part 6: Fill in the listing (20 min)

App Store Connect → your app → **Distribution** tab. Go down [Listing.md](Listing.md) top to bottom and copy each piece in:

1. **App Information**: subtitle, categories, content rights, age rating (the answers are near the end of Listing.md)
2. **Pricing and Availability**: Free, all countries
3. **App Privacy**: privacy policy URL, then **Get Started** → "No, we do not collect data from this app" → **Publish**
4. **iOS App 1.0** page:
   - Screenshots: drag in each folder from `AppStore/Screenshots/`, in number order (table in Listing.md)
   - Promotional text, description, keywords, support URL, marketing URL, version, copyright
   - **Build**: click **+** and pick the build you uploaded
   - **App Review Information**: untick "Sign-in required", add your contact info, paste the notes
   - **Version Release**: Automatically release this version
5. **Save** at the top right.

## Part 7: Submit (1 min)

Click **Add for Review** → **Submit for Review**.

Apple usually reviews in 1 to 2 days. You'll get emails as the status changes ("Waiting for Review" → "In Review" → "Ready for Distribution"). If it's rejected, paste Apple's message to Claude. Most rejections are a quick fix and a resubmit.

Once it's live, make Mom's tree, invite the family, and let everyone fill their ornaments before Dec 25.
