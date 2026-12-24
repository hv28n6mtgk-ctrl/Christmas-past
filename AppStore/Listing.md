# App Store listing: Christmas Past 1.0

Copy each box into App Store Connect. Character counts are under Apple's limits (checked).

---

## App Information (left sidebar → App Information)

| Field | Value |
|---|---|
| Name | `Christmas Past: Photo Tree` (plain "Christmas Past" is taken; the name under the icon on the phone is still "Christmas Past") |
| Subtitle | `An ornament for every family` |
| Primary category | **Photo & Video** |
| Secondary category | **Lifestyle** |
| Content rights | **Yes**, it shows third-party content (Apple Music songs and artwork, through Apple's MusicKit), and **yes**, you have the rights (MusicKit is Apple's licensed way to do it) |
| Age rating | See "Age rating answers" below |

## Pricing and Availability

| Field | Value |
|---|---|
| Price | **Free** (USD 0.00) |
| Availability | All countries and regions |

## App Privacy (left sidebar → App Privacy)

| Field | Value |
|---|---|
| Privacy Policy URL | `https://hv28n6mtgk-ctrl.github.io/Christmas-past/privacy/` |
| Data collection | **"No, we do not collect data from this app"** → the label will say **Data Not Collected** |

Why that's the right answer: Apple counts data as "collected" only if it leaves the phone in a way that you (the developer) or a partner can get at it. Trees live in each family's own iCloud (CloudKit private and shared databases), which you can't see. There are no analytics, ads, crash-reporting tools or servers of your own. Song search goes straight to Apple. The privacy manifest in the app says the same thing.

---

## Version 1.0.4 update (build 5)

App Store Connect → the app → **+** next to iOS App → `1.0.4`. Paste this, update the description below (videos can be any length now), pick build 5, then Add for Review.

### What's New in This Version

```
• Songs now play in full for Apple Music members (they could get stuck on "Paused")
• Videos can be any length
• A note under the tree tells you when photos are still downloading from iCloud
```

---

## Version 1.0 page (iOS App → 1.0 Prepare for Submission)

### Promotional text (170 max, can be changed any time without review)

```
Fill a Christmas tree with your family's memories. Every family gets an ornament of photos, videos, a song and a message. Then turn on the lights together.
```

### Description (4,000 max)

```
Christmas Past is a shared Christmas tree for your whole family, and every ornament is full of photos and videos.

Each family gets its own ornament. Open it to find their photos and videos sorted by Christmas year, a message from the family, and a song they picked. The star on top holds the whole-family photos from every year.

MADE FOR GIVING
Set up a tree for Mom, Dad or Grandma, invite the family, and let everyone fill their ornament before Christmas. The first time the tree opens, it's dark. Tap "Turn on the lights" and watch the bulbs come on one by one, the ornaments glow, the name tags appear and the star light up.

AN ORNAMENT FOR EVERY FAMILY
• Up to 20 ornaments, each with its own color, name and cover photo
• Photos at full quality, and videos of any length
• Every December gets its own section, newest first
• A family message at the top of each ornament
• Captions, and a Christmas year for every photo
• Save any photo or video to your own library

A SONG ON EVERY ORNAMENT
Pick a Christmas song from Apple Music and it plays when someone opens your ornament. Apple Music members hear the whole song. Everyone else hears a 30-second preview.

PLAY THROUGH THE YEARS
Tap the star and play a slideshow of every Christmas, from the oldest photo to the newest, with the star's song.

INVITE EVERYONE WITH ONE LINK
Send one link, or let them scan a QR code. Family members open it, tap their ornament, and they're in. Husbands and wives share an ornament. Grandparents can join "just looking." No accounts and no passwords.

MAKE IT YOURS
Warm white or colorful lights, a classic or snow-dusted tree, and falling snow.

PRIVATE BY DESIGN
Your tree is stored in iCloud and shared only with the people you invite. No ads, no tracking, no analytics. The developer can't see your photos.

Christmas Past works on iPhone and iPad. Everyone needs to be signed in to iCloud. Photos and videos use the tree creator's iCloud storage.
```

### Keywords (100 max, commas, no spaces)

Words already in the name and subtitle (christmas, past, photo, tree, ornament, family) are searched automatically, so they're left out here.

```
pictures,album,memories,holiday,xmas,gift,shared,video,slideshow,mom,grandma,keepsake,scrapbook,noel
```

### URLs

| Field | Value |
|---|---|
| Support URL | `https://hv28n6mtgk-ctrl.github.io/Christmas-past/support/` |
| Marketing URL (optional) | `https://hv28n6mtgk-ctrl.github.io/Christmas-past/` |

### Version and copyright

| Field | Value |
|---|---|
| Version | `1.0` (matches the app) |
| Copyright | `2026 YOUR FULL NAME` (the name that should show on the App Store) |

### Screenshots

Drag the files from each folder in `AppStore/Screenshots/` into its slot, in number order (01 first; the first three are what people see in search):

| App Store Connect slot | Folder | Files | Size |
|---|---|---|---|
| iPhone 6.9" Display | `iPhone-6.9` | 6 | 1320 × 2868 |
| iPhone 6.3" Display, **required** | `iPhone-6.3` | 6 | 1206 × 2622 |
| iPad 13" Display, **required** (the app runs on iPad) | `iPad-13` | 5 | 2064 × 2752 |
| iPhone Duo, outer display (optional) | `Duo-Outer` | 6 | 1398 × 2034 |
| iPhone Duo, inner display (optional) | `Duo-Inner` | 6 | 2853 × 2007 |

Order: tree, ornament, dark tree, star, slideshow, invite. The iPad set has no star screen.

The Duo sets are optional for now. Adding them gets the "made for iPhone Duo" look on the store. If the Duo slots aren't there or give you trouble, skip them. Leave every other size empty: App Store Connect scales these down.

### App Review Information

| Field | Value |
|---|---|
| Sign-in required | **No** (uncheck it) |
| Contact | Your first name, last name, phone and email (only Apple sees these) |

**Notes** (paste):

```
Christmas Past is a shared family Christmas tree. There is no sign-in: the app uses the iCloud account already on the device, so please make sure the review device is signed in to iCloud.

To try it:
1. Tap "Create a Tree" and name it.
2. Tap "Turn on the lights" to see the one-time reveal.
3. Tap + > Add an Ornament, then tap the ornament to open it.
4. Tap "Add photos or videos" to add from the photo library. Tap a photo to view it full screen.
5. Tap the ... button > Pick a Song to choose a song from Apple Music (Apple Music members hear the full song; others hear a 30-second preview).
6. Tap the star at the top of the tree to open the shared star ornament. With two or more photos it offers "Play Through the Years," a slideshow.

Sharing: + > Invite Family makes one private iCloud share link (also shown as a QR code). Opening the link on a second device with a different Apple Account shows "Which one is you?" to pick an ornament. Sharing is private between invited people only; nothing is public. The tree owner can remove anyone under Settings > Family Members.

Data is stored only in the users' own iCloud (CloudKit). The app has no accounts, servers, ads or analytics.
```

### Version release

**Automatically release this version** (so it goes live the moment Apple approves it).

---

## Age rating answers

Apple asks a short list of questions. Answer:

- Every content question (violence, profanity, alcohol, gambling, horror, medical, sexual content and so on): **None** or **No**
- **Unrestricted web access:** No
- **Messaging or chat:** No
- **User-generated content:** **Yes** (family members share photos, videos and messages with each other). It's private between invited people, but answer yes anyway. That's the honest answer, and it's fine if it moves the rating up a notch.
- **Advertising:** No
- **Parental controls / age assurance:** No
- **Made for Kids:** No

## Export compliance

Nothing to answer. The app already tells Apple it uses no special encryption (`ITSAppUsesNonExemptEncryption = NO`), so App Store Connect skips the question.
