# Mom's Christmas Gift App — Brainstorm Notes

_Started Dec 6, 2026. Living doc — updated as ideas evolve._

## What we know

**About Mom**
- Family Christmas photo every year is hugely important to her
- Loves music: 70s & 80s, plus holiday music

**About the project**
- Must be sentimental
- Native iOS app (Xcode + Swift) — you have a MacBook and an Apple developer account, and have shipped an App Store app before
- Should work for anyone, not just Mom. Mom's copy is the first one, set up with her family's content
- Doesn't have to be Christmas-only
- Music: use Apple's **MusicKit** to search and play Apple Music songs (full songs for subscribers, previews for everyone else). Don't bundle audio files.

**Timing**
- Christmas is Dec 25. App Store reviews slow down around the holidays.
- Plan: Mom's version installed through TestFlight by Christmas → public App Store launch next fall (Nov 2027 for a holiday app)

## Ideas

### 1. The Family Tree (Christmas through the years)
- Each family has a tree. **Every year is an ornament.**
- Tap an ornament → that year's family photo, notes from family members, and **a song the family picks for that year**
- Invite family to add memories to any year
- Slideshow mode: watch everyone grow up year by year
- **Ghost mode:** camera overlays last year's photo faintly so everyone can line up in the same spots
- **Letters for next Christmas:** notes sealed until next Christmas morning
- Name ideas: Ornament, Christmas Past, Every Christmas, Our Tree

### 2. Traditions (the tree, but for any yearly tradition)
- Same idea as #1, but any repeating moment gets its own timeline: Christmas photo, first day of school, birthdays, the yearly beach trip, Thanksgiving
- Christmas is just the default template
- Ghost mode works for all of them

### 3. Soundtrack of Your Life
- A music memoir: pick a song for each year of your life (or each big moment) and write the memory behind it
- Plays through MusicKit
- Family can add songs too: "the song Mom always sang in the car"
- Mom's gift: her life from the 70s and 80s onward, told in songs, with the family's songs and messages for her mixed in
- Works for anyone: everyone has songs tied to memories

### 4. Open When (sealed letters from the family)
- Family members write letters, record voice or video, and add photos, each locked until a date or moment: next Christmas, her birthday, Mother's Day, "open when you miss us," "open when you need a laugh"
- Mom's gift: letters from everyone that keep unlocking all through 2027, so the gift lasts the whole year
- Works for anyone: grandparents, kids leaving for college, long-distance couples, military families

### 5. Family Story Keeper
- A weekly prompt asks Mom about her life ("What was Christmas like when you were little?"), and she answers by voice or text
- Builds a family history book over time
- Note: StoryWorth already does a version of this, so we'd need a twist (e.g. songs and photos attached to each story)

## Observation
Ideas 1–4 share the same building block: a **memory card** made of a photo + a song + notes from family. The apps differ in how the cards are arranged:
- by year of a tradition (Tree / Traditions)
- by year of your life (Soundtrack)
- by unlock date (Open When)

## Decisions so far
- **Chosen concept: #1, the Christmas tree.** Christmas only for the first release; other holidays maybe later.
- Each family picks its own song (not an auto "#1 hit of the year")
- Invite family members to a shared tree. Anyone can open any ornament and see everything, but **people can only add or delete their own stuff**
- Photos and videos, uploaded any time, synced through Apple's cloud (CloudKit sharing)

## Structure (decided Dec 6)
- **One tree, for all years**
- **Each ornament belongs to one person** (each sibling), who fills it with their own family's photos and videos
- Everyone can open any ornament; only the owner can add or delete inside their own ornament

## Defaults (confirmed Dec 6)
- Inside each ornament, photos and videos are **grouped by Christmas year** (2026, 2025, …) so it stays "Christmas through the years"
- **The star on top is Mom's:** the whole-family Christmas photo for each year + the family song
- **You create the tree** → you own it (storage uses your iCloud) and can add to **any** ornament. This covers the Android sibling: they send you photos and you add them to their ornament.
- A web version for the Android sibling is possible later (Apple has web tools for CloudKit) but isn't easy, so not in v1

## Android sibling
- Everyone except one sibling is on iPhone. No Android app.
- v1: the tree owner adds photos to that sibling's ornament for them

## Technical notes (CloudKit)
- Tree creator owns the data and shares it with family via an iCloud share link
- Shared photos/videos count against the **tree creator's iCloud storage** (free tier is 5 GB) → compress videos, cap video length, or the creator needs an iCloud+ plan
- iCloud sharing only gives "can view" or "can edit" for the whole tree, so the **app enforces** "only edit your own ornament". That's fine for families.
- Everyone who joins needs an iPhone/iPad signed into iCloud
- Build: Swift + SwiftUI on the MacBook. Claude writes the code and pushes it here; you build/run in Xcode. Sharing has to be tested on real devices with at least two Apple IDs.

## Open questions
- Review the version 1 plan in PLAN.md
- Work on the Mac: connect this session through Remote Control, or start a new Claude Code session there
- How many years of Christmas photos exist, and can we get digital copies?
