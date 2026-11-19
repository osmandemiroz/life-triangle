# Reply — r/Earthquakes "Best earthquake app?"

- Thread: https://www.reddit.com/r/Earthquakes/comments/1dg3nhf/best_earthquake_app/ (2 years old, comments still open)
- OP's problem: MyShake and QuakeFeed alert too late.
- Sub rules (sidebar, 2026-11-19): no misinformation, no Dutchsinse, no all-caps titles, be respectful. Nothing against
  mentioning your own app. It's a science-focused sub, so the facts below come from USGS / ShakeAlert.
- Post as a top-level comment (not a reply to someone else's comment).

## Comment

A few things that might explain it:

- **QuakeFeed is a feed, not an early-warning app.** It lists quakes after USGS has located them, so a few minutes late is normal for it.
- **MyShake (CA/OR/WA)** is the actual ShakeAlert app, but it only works in the background with location set to Always: Settings → Privacy & Security → Location Services → MyShake → Always, with Precise Location on. It alerts for M4.5+ where at least weak shaking (MMI III) is expected.
- **Check Settings → Notifications → Emergency Alerts** (at the very bottom) is on. Those come through the phone itself, no app needed, but only for M5+ with expected MMI IV shaking.
- **Close to the epicenter, shaking can reach you before any alert does.** That's the physics, not the app.

Full disclosure: I'm the developer of SafeZone AR, which doesn't do alerts, so it won't fix this. I built it for the other half of the problem: even a good warning buys you only a few seconds, so it scans your room and shows where to take cover and what could fall, so you already know where to go when the alert comes.

## Sources for the facts

- MyShake / app thresholds M4.5 + MMI III, WEA M5 + MMI IV: USGS ShakeAlert partner presentation
  (https://www.caloes.ca.gov/wp-content/uploads/Earthquake-Tsunami-Volcano/Documents/Partner-Presentation-No-1-USGS.pdf)
