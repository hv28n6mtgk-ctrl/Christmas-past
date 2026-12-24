# Christmas Past — Version 1 Plan

_Draft for review · updated Dec 6, 2026 · App name: **Christmas Past** · Target: App Store submission Mon Dec 14_

---

## The app in one sentence

A family shares one Christmas tree. Each family member has their own ornament full of their family's Christmas photos and videos, and the star on top holds the whole-family photo from every year.

---

## ✅ Decided

- **Ornaments:** flexible, **1 to 20 per tree**. The tree layout adapts to however many there are.
- **Songs:** **one song per ornament** (its family picks) and **one song for the star** (Mom picks). Songs **play automatically** when opened, with a mute button the app remembers.
- **Phones:** iOS 17 or newer (iPhone XR/XS from 2018 or newer). Mom has a new iPhone on iOS 26. ✔
- **Family message:** the top of every ornament has **one message** from that family to Mom, which they can edit anytime
- **Spouses:** a sibling's husband or wife can join and **pick the same ornament**, so either of them can add photos
- **Videos:** any length (the 2-minute cap was removed Dec 24; past 3 minutes, the longer the video the more it is compressed, aiming for 450 MB at most), compressed to save iCloud space
- **Captions:** each photo or video can have an **optional caption**. There are no comments or likes in version 1.
- **Price:** free
- **Privacy policy + support page:** hosted on GitHub Pages (see "Before submitting")
- **Tree name:** creating a tree asks for **a name for the tree** (e.g. "Our Christmas Tree"). It doesn't ask who it's for.
- **Galleries:** every ornament **and the star** is simply a photo & video gallery. Add anything, anytime.
- **Apple Music:** Mom has it, so she hears **full songs**
- **Silent switch:** songs play even when the silent switch is on, like the Music app (mute button still works)
- **Photos:** all the old family Christmas photos are already digital ✔
- **Ornament colors:** each family picks their ornament's color (red, gold, silver, green, blue, purple)
- **iPhone and iPad** for version 1 (decided Dec 6): iPad in every orientation and resizable windows, iPhone stays portrait. The foldable iPhone Duo works folded and unfolded. App Store needs 13-inch iPad screenshots too
- **Look:** mockup approved (tree, inside an ornament, customize screen)
- **Year sorting:** galleries sort themselves by Christmas year from each photo's date
- **Customization:** owner picks tree name, lights (warm/multicolor), style (classic/snow-dusted), snow on/off. Families pick ornament color, name tag, cover photo, song and message.
- **App Store:** public. Every tree stays private and invite-only.
- **Name: Christmas Past.** App Store name "Christmas Past" (fallback if taken: "Christmas Past: Photo Tree"). Subtitle idea: "Your family's photo tree".
- **First-open reveal:** the tree starts dark, with no lights and no name tags. You tap **Turn on the lights** → lights come on one by one, ornaments brighten, name tags appear, and the star lights up last. **Happens once only** and is remembered in iCloud (even on a new phone). The owner can replay it from Settings.
- **New-photo notifications** ("Sarah added 5 photos"): yes, in the **1.1 update right after Christmas**
- **Photos:** kept at **full quality** (so Mom can print). **Videos:** compressed to 1080p (built into iOS, easy, still looks great on a phone, about 4× smaller than 4K).
- **Ornament order:** the owner can drag ornaments to rearrange them on the tree
- **App icon:** zoomed in on the tree so it fills the square (picked Dec 6, replacing the whole-tree icon): two tiers with scalloped bough edges, garland lights, red/gold/blue ornaments on the upper tier and purple/silver below. Source in `design/AppIcon.svg`
- **Reveal:** no welcome note and no music during the reveal. Everyone sees it once, the first time they open the tree.
- **Support email:** christmas-past-support@proton.me (website, App Store listing, and the in-app "Report a problem" button)
- **Website is live** (repo is public, GitHub Pages from `main` / `docs`):
  - Home: https://hv28n6mtgk-ctrl.github.io/Christmas-past/
  - Privacy policy (App Store Connect "Privacy Policy URL"): https://hv28n6mtgk-ctrl.github.io/Christmas-past/privacy/
  - Support (App Store Connect "Support URL"): https://hv28n6mtgk-ctrl.github.io/Christmas-past/support/
- **No accounts:** joining uses the Apple ID already on the phone. No sign-up, no passwords.
- **Spouses with different Apple IDs:** both tap the same ornament. An ornament can have several people; everyone on it can add and delete anything in it.
- **Tree is created on Dad's phone** so it uses **Dad's iCloud storage**. Dad is the owner.
- **Co-owners:** the owner (or a co-owner) can make anyone a co-owner. Co-owners can do everything except **remove people from the tree** and **delete the tree**, which iCloud only lets the true owner (Dad) do.
- **"Just looking" (view-only):** extended family can join without an ornament. They can see and play everything and save photos, but can't add or delete. They don't count toward the 20 ornaments. The owner/co-owner can give them an ornament later.

## ❓ Still to check

1. **Name check:** search "Christmas Past" in the App Store app
2. **Dad's phone:** needs iOS 17+, signed into iCloud. 10 minutes with his phone to create the tree and make you co-owner.

---

## Who's who

| Person | What they can do |
|---|---|
| **Dad (owner)** | Created the tree on his phone, so **everything is stored in his iCloud**. Can do everything, including the two things only an owner can: **remove people** and **delete the tree**. Can sit on the star with Mom. |
| **You (co-owner)** | Everything else the owner can do: add, rename, reorder and delete ornaments; add to or delete from **any** ornament and the star; send the invite link; assign people to ornaments; make other co-owners; tree settings. |
| **Mom (star keeper)** | See everything. Add photos and videos to the star, and pick the star's song. |
| **Siblings (and spouses)** | See everything. Add and delete photos and videos **only in their own ornament** (each spouse on their own Apple ID, both on the same ornament). Pick their ornament's song and message. |
| **Just looking** | See and play everything, save photos. Can't add or delete anything. |

Your Android sibling: they text you their photos and you add them to their ornament (co-owners can edit any ornament).

**How the rules are enforced:** iCloud itself only knows "owner" and "everyone else who can edit". The app enforces co-owner, ornament and view-only rules by checking each person's Apple ID. That's the standard approach and fine for families.

---

## Screens

### 1. Welcome (first time the app opens)
- Two buttons: **Create a Tree** or **Join a Tree**. Joining happens automatically when someone opens an invite link.
- If the phone isn't signed into iCloud, a friendly screen explains how to sign in.

### 2. The Tree (home screen)
**First time only (the reveal):** the tree is dark: dim bulbs, dark ornaments, no name tags, unlit star. A **Turn on the lights** button sits at the bottom. Tapping it lights the bulbs one by one from the bottom up, brightens the ornaments, fades in the name tags, and lights the star last. No music during the reveal. After that the tree always opens lit.

**Every other time:**
- A drawn Christmas tree against a night sky, with soft twinkling lights and light snow. **Mockup:** https://claude.ai/artifact/6SipDLcaVDpxMy3VcKFGME
- The tree is **drawn in code** (SwiftUI shapes), not a picture, so it stays sharp on every screen, the lights can twinkle, and colors and layout change instantly
- **Ornaments** are round baubles with a cover photo inside and a little name tag ("Sarah & family")
- Holds **1 to 20 ornaments**. The tree has 20 "hooks" and ornaments fill them in a balanced order, so it looks full whether there are 3 or 20. The **+** button disappears at 20.
- **The star** sits on top
- Your own ornament has a gentle glow so you can find it
- Tap an ornament → **Ornament screen**. Tap the star → **Star screen**.
- The owner gets a **+** to add ornaments and send the invite link

### 3. Ornament screen
- Header: the name, the family's song (playing), and the cover photo
- **Family message** right below the header: a note from that family to Mom, shown like a handwritten card. Only that ornament's family can write or edit it.
- A **photo & video gallery**, automatically sorted by Christmas year from each photo's date, newest first: _Christmas 2026_, _Christmas 2025_, …
- Tap any photo → full-screen viewer (swipe, pinch to zoom, videos play, **Save to Photos** so Mom can print)
- **If it's your ornament:**
  - **Add photos or videos** opens your photo library so you can pick many at once. The app sorts them by the photo's date (a wrong year can be fixed).
  - Write or edit the family message
  - Add an optional caption
  - Select photos to delete
  - Pick or change your ornament's song
  - Choose the cover photo
- Empty ornament: shows the name tag and "No photos yet"

### 4. Star screen (Mom's)
- Works exactly like an ornament: a **photo & video gallery** (the family Christmas photos go here), sorted by year
- **The star's song** plays automatically when it opens
- A **Play Through the Years** button runs a slideshow from the oldest photos to the newest, so you watch everyone grow up, with the star's song playing
- Mom (and you) can add or delete photos here and change the star's song

### 5. Song picker
- Search Apple Music by song or artist and tap to choose
- Uses Apple's official music tool (MusicKit): **full songs for Apple Music subscribers, 30-second previews for everyone else**
- Saves the song's name, artist and album art, not the audio itself

### 6. Invite & join (no accounts)
**Before inviting:** the owner creates the tree and adds an ornament for each family (name + color).

**Sending the invite:**
- Owner taps **Invite Family** → Apple's share sheet → send the link by text (a family group chat works), email, AirDrop, or a QR code in a card
- It's **one link for the whole tree**

**Accepting (what the family member sees):**
1. Tap the link on their iPhone
2. If they don't have the app, iPhone offers to get **Christmas Past** from the App Store. After installing, tap the link again.
3. The app opens: "You've been invited to **Our Christmas Tree**" → **Join**
4. **"Which one is you?"** shows the ornaments (and the star), each saying who's already on it ("Sarah is on this one"). They tap theirs; a spouse with a different Apple ID taps the same one. Or **"Just looking"** to view only.
5. The dark tree → **Turn on the lights** → they're in

**How it knows who they are:** the iCloud account already signed in on their iPhone. No sign-up, no password, no email confirmation. The app remembers "this Apple ID = Sarah's ornament", so it works on any of their Apple devices and survives reinstalls.

**Needs:** an iPhone signed into iCloud, with iCloud allowed for the app. If iCloud is off, the app shows simple steps to turn it on.

**Safety:**
- The link works like a key, so only send it to family
- The owner sees everyone who joined and can remove anyone, or change which ornament someone has
- Stricter option for later: "only people I invite" (each person invited by their Apple ID phone number or email). More secure, but it fails if someone's Apple ID uses a different email than the one you invite, so links are the simpler start.

### 7. Settings
- Tree name
- Family members list (owner: reassign or remove people)
- Ornaments (owner: rename, reorder, delete)
- Music: autoplay on/off
- **Replay the lights** (shows the first-open reveal again)
- Owner: drag to rearrange ornaments
- **Family members** list: owner, co-owners, people on each ornament, and "just looking". Tap a person → make co-owner, change ornament, make view-only, or (owner only) remove from tree
- Leave tree

---

## How syncing works (plain version)

- Everything is stored in **Apple's iCloud** (CloudKit), and the tree is shared from **the owner's** iCloud (Dad's) with the family
- Photos you add upload in the background; everyone else sees them shortly after
- Photos stay saved on the phone, so the tree opens fast and works without internet for things already downloaded
- **Storage:** everything counts against **the owner's (Dad's)** iCloud. Free iCloud is 5 GB, about 100 minutes of video plus a few thousand photos. The 50 GB iCloud+ plan ($0.99/month) is plenty for a family tree.
- **Privacy:** the photos live only in your family's iCloud. Not even you as the developer can see other families' trees. That's a nice selling point for the App Store later.

---

## The Christmas morning plan 🎁

1. **Setup on Dad's phone (10 min):** install Christmas Past on Dad's phone, create the tree, and send yourself the invite. Join on your phone, then on Dad's phone make yourself a **co-owner**. Dad can join the star.
2. **From your phone:** add an ornament for each sibling, send them the link. They fill their ornaments.
3. **You fill the star** with every year's family Christmas photo and pick the star's song.
4. **Christmas morning:** Mom installs Christmas Past, taps her invite link, and taps "the star" as hers. She sees a dark tree and a **Turn on the lights** button. She taps it, the tree lights up, every family's name appears, and the star glows with 20+ years of family photos inside.

Card idea: put a QR code for the invite link inside her Christmas card.

---

## Not in version 1 (saved for later)

- Other holidays
- Web or Android version for your sibling
- Ghost mode (last year's photo as a camera overlay)
- Letters sealed until next Christmas
- Notifications like "Sarah added 12 photos" (**planned for 1.1, right after Christmas**)
- Comments and reactions
- Multiple trees per person
- Pricing for the public release

---

## Schedule: on the App Store before Christmas

_Updated Dec 6: release on the App Store in about a week. No TestFlight step for family; everyone downloads it from the App Store. Assumes you can spend time on your Mac most days._

| Dates | What gets done |
|---|---|
| **Mon Dec 7 – Tue Dec 8** | Mac setup, Xcode project, the tree screen, ornaments, adding photos/videos, the photo viewer |
| **Wed Dec 9 – Fri Dec 11** | iCloud sync and invites (the hardest part, tested on two phones with two Apple accounts) |
| **Sat Dec 12 – Sun Dec 13** | Star, songs, app icon, polish |
| **Mon Dec 14** | App Store prep: screenshots (iPhone and 13-inch iPad), description, privacy policy, App Privacy answers, **publish the iCloud database setup to production** → **submit for review** |
| **Tue Dec 15 – Thu Dec 17** | Apple review (usually 1–2 days). If rejected, fix and resubmit right away. |
| **Thu Dec 17 – Wed Dec 23** | Siblings download it and fill their ornaments; you fill the star |
| **Thu Dec 24** | Spare day |
| **Fri Dec 25** | Mom opens her tree 🎄 |

**Why submit by Dec 14:** it leaves room for one rejection and resubmission, and Apple's reviews slow down the closer it gets to Christmas.

**If we fall behind, cut in this order:** (1) the "Play Through the Years" slideshow, (2) captions, (3) songs. Anything cut can come in a 1.1 update before or after Christmas. If invites aren't solid by Dec 11, we ship 1.0 with you filling every ornament yourself and add live family sharing in 1.1.

**Before submitting:**
- The iCloud database setup has to be published from "development" to "production" in Apple's CloudKit dashboard. If we skip this, the App Store version can't save anything. Easy to miss.
- A **privacy policy** page and a **support** page are required (Apple asks for both links). They live in this repo's `docs/` folder and are hosted on **GitHub Pages** (Settings → Pages → Deploy from branch → `main` / `docs`). Address: `https://hv28n6mtgk-ctrl.github.io/Christmas-past/` with `/privacy/` and `/support/`. On a free GitHub plan, Pages only works from a **public** repo.
- Apple's reviewer needs to be able to try it. They can create their own tree, so no demo account is needed.

**Big push next November:** the app will already be live, so next fall is for improvements (more holidays, ghost mode, letters) and getting the word out when people are actually looking for Christmas apps.

---

## App Store visibility

- **Public (recommended):** anyone can find and download the app, but **every tree is private**. Nobody sees your family's photos unless you send them the invite link. A stranger who downloads it just gets an empty app to make their own tree. This fits the goal of an app any family can use.
- **Unlisted:** Apple can make an app that doesn't show up in search and is only downloadable from a direct link. It takes a separate request to Apple and an extra approval on top of the normal review, with no guaranteed timing, so it's risky this close to Christmas.
- **TestFlight only:** private, but builds expire every 90 days. Not a good fit for a gift.

## Technical notes (for the build sessions)

- **Reveal flag:** "has turned on the lights" saved per person per tree in iCloud key-value storage (`NSUbiquitousKeyValueStore`) so it survives reinstalls and new phones

- **Swift + SwiftUI**, iOS 17 minimum
- **Data & sync:** Core Data with `NSPersistentCloudKitContainer` (Apple's built-in sync, which supports sharing between iCloud users). Fallback if it fights us: `CKSyncEngine`. We'll confirm with a quick test on day 1. (SwiftData's iCloud sync doesn't support sharing, so we're not using it.)
- **Data model** (built Dec 6, `ChristmasPast/Model/ChristmasPast.xcdatamodeld`): `Tree` (name, lights, style, snow; max 20 ornaments is an app rule) → `Ornament` (name, color, song, family message and its signature line, cover, position, **isStar** flag; the star is just a special ornament) → `MediaItem` (photo or video, date, Christmas year, caption, who added it, thumbnail) → `MediaFile` (the full-size photo/video, kept separate so galleries load fast). People are a `Member` row each (iCloud user ID, name, role: owner / co-owner / family / viewer, optional ornament) instead of lists of Apple IDs on `Tree`/`Ornament`: two spouses joining at the same moment can't overwrite each other, and the name is there for "Sarah is on this one".
- **Ornament layout** (built Dec 6, redone Dec 6): instead of 20 fixed hooks, the tree picks rows and bauble size for the count (1 row for 1–2 up to 7 rows for 18–20; baubles 56pt up to 8, then 48, 44, 40, and 36pt at 18–20). Every bauble hangs fully on the branches: each row only takes as many as fit, worked out from the tree's shape. A name tag's top is always on the tree (it may hang below a tier's edge, like the bottom row's). One ornament always hangs alone at the top; wider rows get more. Name tags share room in a row: a short name ("Liam") lends its spare room to the longer names beside it, and a tag may slide up to a quarter of a bauble off center to use it. Very long names still get "…" on crowded trees (13+).
- **Fonts:** titles use Apple's built-in serif (New York) as a stand-in for the mockup's Fraunces; body uses the system font (close to Inter). Can bundle Fraunces during polish.
- **Christmas year rule:** a photo's calendar year, except Jan 1–6, which counts as the Christmas just past. Editable per photo.
- **iCloud schema is permanent once in production:** after the Dec 14 deploy we can add fields but never rename or remove them, so the model must be final by then.
- **IDs:** bundle ID `com.ChristmasPast.app`, iCloud container `iCloud.com.ChristmasPast.app` (containers can never be deleted)
- **Sharing:** the owner shares the tree's data with one invite link that lets family edit. The rule "only edit your own ornament" is checked in the app by comparing the person's iCloud ID to the ornament's assigned people (iCloud sharing itself only offers view or edit for the whole tree).
- **Sharing as built** (Dec 6): the owner's tree is shared with one read/write `CKShare` link (made the first time someone taps Invite Family; co-owners reuse it). Opening the link accepts it, then the join screen asks "Which one is you?" and adds a `Member` row. Remove takes the person off the share and deletes their row; Leave deletes your row and drops the tree from your phone; Delete (owner only) removes it for everyone. Known gap: someone who was removed can rejoin if they still have the link (fix later by resetting the link).
- **Media:** PhotosPicker for selecting; **photos stored at full quality**; videos compressed to 1080p HEVC (`AVAssetExportSession`), any length; thumbnails generated for the grid; full-size files stored as iCloud assets
- **Music:** song search uses Apple's public iTunes Search service (no permission prompt, works for everyone; the song IDs are the same ones Apple Music uses). Playing: `ApplicationMusicPlayer` (MusicKit) for Apple Music subscribers, the 30-second preview with `AVPlayer` for everyone else. Store the catalog ID, title, artist and artwork URL. Turn on the MusicKit service for the App ID in the Apple Developer portal.
- **Songs as built** (Dec 6): the open ornament's song plays on a loop and stops when you go back to the tree. It pauses for videos and while picking a song, plays with the silent switch on, and pauses when the app goes to the background. The Apple Music permission is asked the first time a song plays; if they say no or don't subscribe, they hear the preview. The speaker button is remembered per phone and is also Settings → Play songs. Picker: Christmas favorites before typing, tap to hear a preview, "Use This Song". **Play Through the Years** (star only): the star's photos oldest first (videos skipped, undated last), 5 seconds each with a slow zoom and crossfade, the year at the bottom, tap for pause / skip, a "Merry Christmas" card at the end. Keeps the screen awake while it plays.
- **Ornaments as built** (Dec 6): Settings → Ornaments (owner and co-owners) lists the ornaments in hook order with drag handles always showing; drag to re-hang (the first hangs at the top, under the star). Tap one to rename, recolor or delete it; "Add an Ornament" at the bottom (also the + on the tree). Delete asks first and says how many photos and videos go with it; the people on it stay on the tree as just looking (co-owners keep their role), and the others close up the gap. Anyone inside a deleted ornament is sent back to the tree.
- **Xcode setup (day 1, on the Mac):** new App ID and bundle ID, iCloud capability with a CloudKit container, Background Modes → Remote notifications, MusicKit service turned on
- **Testing:** sharing has to be tested on real devices with at least two different Apple accounts
