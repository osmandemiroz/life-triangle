# SafeZone AR: release, monetization and growth plan

_Written 2026-11-15. Items marked ✅ are built in this change; ⏳ items still need a person to act._

The app's niche shapes everything below. It's a safety app that people open before an earthquake, and sometimes during one. Trust is the product. So we:

- keep safety guidance free;
- never put a prompt or a paywall near a frightening moment;
- grow through families and households rather than through tricks.

> **Update, 25 December 2026 (version 1.4.53).** RevenueCat showed why nobody had paid: 61 new customers since launch,
> only 24 of them on a version that sells the plans, and no trial or purchase started. The Pro screen only opened from
> Settings or from testing a *second* room, so most people never saw it. What changed:
>
> - **Pro introduces itself twice, ever** (`Services/Purchases/ProOffer.swift`): once after onboarding, with "Not Now" in
>   the corner from the first moment, and once after someone tests their own first room and closes the results without
>   going on to the fix-it plan. Never within 10 minutes of the last Pro screen, never in the 72 hours after Earthquake
>   Mode, never without loaded prices, and never to existing users as a welcome. Earthquake Mode closes the Pro screen.
> - **New Pro screen:** the person's own rooms with their hazard counts, free and Pro side by side, the trial on real
>   dates, and the plans, price and button always on screen. There is no countdown, no invented review, no trial toggle
>   and no delayed close button.
> - **Trial reminder** (`TrialReminder.swift`): an optional local notification two days before the trial ends.
> - **Demo → own room:** a demo's results end with "Test Your Own Room"; before, they ended in a sentence.
> - **Rating prompt:** finishing a room that has a recommended protection spot may now ask, coming back on another day
>   counts (twice at most) but never asks, and there's no ask within 10 minutes of the Pro screen. Opening Earthquake Mode
>   for under 30 seconds and closing it counts as looking around, not as an earthquake.
> - **First In-App Event:** "Earthquake-Ready New Year", 4 January to 1 February 2027 (`Models/SeasonalEvent.swift`,
>   `Features/Home/SeasonalEventView.swift`). Three free steps: shake-test an own room, secure one thing, do the drill.
>   They tick themselves off, and the last screen invites family. The App Store card opens the event directly, after
>   onboarding for new people, and the welcome Pro screen stays out of the way.
> - **The free tier is unchanged.** Sections 2 and 3 below describe the rules before this update.

---

## 1. Tester feedback: "the app only works on iPhone Pro / Pro Max". Real issue, now fixed

**What was wrong.** RoomPlan room scanning needs a LiDAR scanner, and only Pro iPhones and iPads have one. On any other iPhone, tapping *Scan a Room* led to a dead end called "Limited Safety Mode": guides, a drill and a demo room, but no way to get *your own* room's protection spots, simulator or fix-it plan. That hurts in three ways:

- Most iPhones in use aren't Pro models, especially in Turkey, our main market. Those users would see the core feature as missing.
- It invites 1-star "doesn't work on my phone" reviews. Those hit rating and ranking hardest in the first weeks.
- **SafeZone Pro could be bought on a device where it did nothing.** It unlocks the simulator for every room, but that device had no rooms. That's a refund and App Review risk.

We can't restrict installs to LiDAR devices, because App Store device capabilities have no LiDAR key. So the fix is to make the core feature work everywhere.

**✅ Built: "Draw a Room" (`Features/DrawRoom/`).**
- On non-LiDAR devices, every entry point (Home tile, centre dock button, My Rooms, Getting Started, onboarding) opens **Draw a Room** instead of the camera. On LiDAR devices, the scan setup screen offers "Draw the Room Instead" for anyone who can't or would rather not walk the room.
- You set the width, length and ceiling height, then add windows, glass balcony doors and doors and slide them along the walls. Then you add furniture from a catalogue of 21 earthquake-relevant pieces (wardrobe, bookcase, TV on a stand, wall TV, mirror, ceiling light…), drag each one into place, resize it and turn it. New pieces are placed where they most likely go: against a free wall, out of a door's swing. Pieces snap flush when you drop them near a wall.
- The drawing becomes the same walls, openings and objects a scan produces. The safety engine, Verify questions, simulator, fix-it plan, PDF report and Pro gating therefore all work unchanged. A TV on a stand becomes a stand with a TV on it, so the simulator can topple it off.
- It stays honest, in line with spec §7:
  - Drawn objects are stored at *medium* confidence.
  - Rooms are tagged "Drawn by Hand" instead of a scan-coverage score.
  - The Review screen says "Here's the room you drew" and points to adding forgotten heavy items as hazards.
  - Object details say "Drawn by you" instead of showing detection confidence.
  - The AR view stays hidden, because a drawn room has no world map, and the misleading "scanned with an earlier version" tip no longer shows for drawn rooms.
- **Missing hazards and safe spots can now be marked on the floor plan** whenever AR isn't available, for drawn rooms and for scans without an AR map. These cards used to be greyed out on any device without LiDAR.
- 14 unit tests in `RoomDraftTests` cover geometry, clamping, snapping (including turning wall furniture's back to the wall), rotation, wall pieces, ceiling fittings, the TV-on-stand support chain, and a drawn room feeding the safety engine.

**✅ Store copy.** All 18 `description.txt` files now say that scanning needs LiDAR but other iPhones can draw the room and get the same protection spots, hazard check and simulator. A "No LiDAR? Draw the room…" bullet sits under the scan section; fr-FR leaves it out to stay under 4,000 characters.

**⏳ Follow-ups**
- Let people **edit a drawn room** after saving it. Today a forgotten item can be added as a hazard marker on the plan, or the room can be drawn again.
- Add an App Store screenshot of the drawing screen, so non-Pro visitors see that the app works for them.
- Send a TestFlight build to the tester who reported this, on their non-Pro iPhone.

---

## 2. Ratings and reviews

**✅ Built: `Services/ReviewPrompt.swift`.** This uses Apple's own prompt only (`requestReview`). There's no "Enjoying the app?" pre-screen, because that kind of rating gate goes against App Review Guideline 5.6.1.

| Rule | Value | Why |
|---|---|---|
| Moments that may **show** the prompt | Finishing a drill, or marking a fix done in the Fix-it Plan | Calm moments of accomplishment |
| Moments that only **count** | A room's safety map shown for the first time, a simulation of your own room watched to the end, and a fix marked done inside the simulator | These screens show hazards. Asking there feels wrong |
| First ask | On the 3rd counted moment, if that moment may ask | The person has seen what the app does |
| Quiet period | **No asks for 72 h after Earthquake Mode opens**, and never while it's open (checked again after the 1.5 s delay) | It may have been a real earthquake |
| Frequency | At most once per app version, and 120 days apart | Apple also caps it at 3 a year |
| Debug / UI tests | Skipped when launched with `-inMemoryStore` | Debug builds show the prompt every time |

6 unit tests in `ReviewPromptPolicyTests` cover this.

**✅ Also built:** Settings has a new **Support SafeZone AR** section with *Rate SafeZone AR* (opens the App Store's write-review page) and *Share with Family and Friends*.

**⏳ For you**
- Reply to every early App Store review in App Store Connect, especially any "doesn't work on my phone" reviews. Point them to Draw a Room.
- The prompt **does nothing in TestFlight builds**. That's Apple's behaviour, so testers won't see it. Development builds show it every time.

---

## 3. Monetization: keep the model, fix the edges

The current model fits a safety app, so it stays:

- one non-consumable, *SafeZone Pro*, at $9.99, with Family Sharing;
- everything that keeps people safe stays free: Earthquake Mode, protection spots for every room, the drill and the guides;
- one room's simulator, fix-it plan and PDF are free;
- a second room can be earned through 1 drill plus 3 fixes.

That "earn a room" loop also drives the behaviour we want (practising, fixing). No subscriptions, no ads, and never a paywall in Earthquake Mode.

✅ Drawing rooms makes Pro worth buying on non-LiDAR iPhones, which closes the refund risk described in section 1.

**⏳ Decisions for you (App Store Connect changes, not made here)**
1. **Turkey price.** Auto-equalised from $9.99, the lira price may be steep for the main market. Check the TRY price in ASC → Pricing and consider a custom, lower price for Turkey.
2. **Launch price.** Non-consumables can't have introductory offers, but you can schedule a temporary price change (for example the first 2 weeks) to seed early buyers and reviews.
3. **Measure before changing anything else.** The app has no analytics by design: its privacy label is Purchase History only. Use App Store Connect → App Analytics (opt-in data) for the funnel, and RevenueCat for conversion and refunds.

---

## 4. Growth

**✅ Built: share loops that fit the niche.** Earthquakes affect whole households, so sharing goes to family:
- The drill's "Drill complete!" screen has **Invite Your Family to Practice**. It shares the App Store link with a short invitation.
- The PDF earthquake report (sent to family, landlords, building managers) now ends with "Check your own room for free: <App Store link>".
- The shared fix-it shopping list ends with the App Store link.
- Settings has *Share with Family and Friends*.

**⏳ Next growth moves, highest leverage first**
1. **Institutions.** Schools, municipalities, building managers and workplaces need preparedness tools, and the TÜBİTAK 2209-A study gives credibility. One school or district partnership can beat months of ASO.
2. **In-App Events on the App Store.** The first one runs in January 2027; the calendar is in `fastlane/aso/ASO-strategy.md`. Tie them to preparedness dates (Deprem Haftası, the Great ShakeOut), not to the anniversary of a disaster: App Review rejects apps that profit from tragic events, and it isn't what this app is for.
3. **Apple Search Ads** on exact-match "deprem" / "earthquake" terms once ratings are above about 4.5 and there are at least 20 of them.
4. **Screenshots:** add the drawing screen (see section 1). Optionally A/B test the first screenshot with Product Page Optimization.

---

## 5. Release checklist

- [x] Draw a Room for non-LiDAR devices, plus device-aware copy (en + tr; 72 new strings translated)
- [x] Review prompt policy, Rate and Share in Settings
- [x] Share links in the drill, PDF report and shopping list
- [x] Store descriptions updated in 18 locales
- [ ] Bump the build number, archive, and upload to TestFlight (signing flow in `PUBLISHING.md`)
- [ ] Test Draw a Room on a physical non-Pro iPhone (the tester's)
- [ ] Push the updated descriptions with `fastlane deliver` (metadata only) when this build is submitted
- [ ] Decide on Turkey pricing and launch pricing (section 3)
