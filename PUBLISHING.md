# Publishing — SafeZone AR

SafeZone AR is published from **Yiğit Uzun's** developer account. It follows the same
process as FREQ (`../manifest/PUBLISHING.md`).

| | |
|---|---|
| Team | `6WLRJ2NL45` (YIGIT UZUN) |
| Bundle ID | `yigit-uzun.safezone-ar`, registered via the API as `TNA8N65V75` |
| App Store Connect app ID | `6833083545` (name `SafeZone AR`, SKU `safezone-ar`, primary language English (U.S.), full user access) |
| Distribution certificate | `Apple Distribution: YIGIT UZUN` (`L7DBAWU77K`), valid until 25.10.2027 |
| App Store profile | `SafeZone AR AppStore Yigit` (`2544YYZ2NS`, UUID `764d6981-00fd-4ada-a9e8-2b5bee7fa6cf`), valid until 25.10.2027 |
| Version / build | `1.0 (1)` |
| Minimum iOS | 18.0 |
| Devices | iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`) |
| Encryption | `ITSAppUsesNonExemptEncryption = NO` |
| API key | `~/.config/freq/yigit/fastlane_api_key.json` (the same key as FREQ, `N9789TQTBK`) |

## Signing

- **Release** (app target): manual signing with `Apple Distribution`, team `6WLRJ2NL45`,
  and the profile `SafeZone AR AppStore Yigit`.
- **Debug**: keeps automatic signing on the personal team (`NX6QCY3N2X`), as FREQ does.
- Test targets use automatic signing on `6WLRJ2NL45`.
- Export options: `Signing/ExportOptions-Yigit.plist`.

## Build 1 (10 November 2026)

- **Archive:** `/Users/osmandemiroz/Desktop/yigit/SafeZoneAR-Yigit-1.0-build1.xcarchive`
- **IPA:** `/Users/osmandemiroz/Desktop/yigit/SafeZoneAR-Yigit-1.0-build1/life-triangle.ipa`
- **Checked in the IPA:**
  - the signature passes `codesign --verify --deep --strict`;
  - the authority is `Apple Distribution: YIGIT UZUN (6WLRJ2NL45)`;
  - bundle ID, version `1.0 (1)`, `MinimumOSVersion = 18.0`;
  - `get-task-allow = false`;
  - the embedded profile is `SafeZone AR AppStore Yigit`;
  - `PrivacyInfo.xcprivacy` and the app icon are included.
- **Tests:** all 191 unit tests passed. The full shake demo was also run on an iOS 18.2
  simulator.
- **App record:** created on the App Store Connect website on 10 November 2026, because
  the API can't create one: Apps → + → New App.
- **Upload:** done with `fastlane pilot upload`, as for FREQ. No TestFlight distribution
  was made.

  ```bash
  fastlane pilot upload --api_key_path ~/.config/freq/yigit/fastlane_api_key.json --ipa "/Users/osmandemiroz/Desktop/yigit/SafeZoneAR-Yigit-1.0-build1/life-triangle.ipa" --app_platform ios --skip_waiting_for_build_processing true
  ```

## SafeZone Pro (in-app purchase, set up 11 November 2026)

| | |
|---|---|
| Product | `safezone_pro_lifetime`, Non-Consumable, Apple ID `6833484241` |
| Reference name | SafeZone Pro (one-time) |
| Price | US $9.99 base, Apple's automatic prices elsewhere (Türkiye ₺499.99), all 175 countries |
| Family Sharing | On (it can never be turned off) |
| Store text | English (U.S.) and Turkish, with review notes saying where the purchase appears |
| RevenueCat project | `life-triangle` (`cdb4bf79`) |
| RevenueCat app | SafeZone AR (App Store), bundle `yigit-uzun.safezone-ar`; in-app purchase key `KZMG772LN4` and App Store Connect API key `N9789TQTBK` (the team's existing keys) |
| Entitlement | `life_triangle_pro` ("SafeZone Pro") |
| Offering | `default`, one `$rc_lifetime` package holding the App Store product and its Test Store twin |

The public SDK keys are in `life-triangle/Services/Purchases/ProStore.swift` (`RevenueCatKeys`). Debug
builds use the Test Store key; Release builds use the App Store key.

## Website and legal links (set up 13 November 2026)

| | |
|---|---|
| Site | <https://safezone-ar-app.web.app> (Firebase Hosting site `safezone-ar-app` in the `korean-computer` project, target `safezone`) |
| Privacy Policy | <https://safezone-ar-app.web.app/privacy> |
| EULA (Terms of Use) | <https://safezone-ar-app.web.app/eula> |
| Support | <https://safezone-ar-app.web.app/support> (contact `osmanndemirozz@gmail.com`) |
| Source | `hosting/`, `firebase.json`, `.firebaserc` |

Deploy after editing `hosting/` (bump `styles.css?v=N` in the pages when the CSS changes, because it is cached for a day):

```bash
firebase deploy --only hosting:safezone --project korean-computer
```

In App Store Connect, all 16 locales have the Privacy Policy URL, Support URL and Marketing URL set from
`fastlane/metadata/<locale>/{privacy,support,marketing}_url.txt`, and every description ends with
localized EULA and Privacy Policy links. All of this was pushed with `deliver` and read back on 13 November
2026 with 0 mismatches.

## App Store settings (set 13 November 2026)

| | |
|---|---|
| Categories | Primary **Utilities** (matches `LSApplicationCategoryType`), secondary **Education** |
| Age rating | **4+**: every questionnaire answer is No/None, and there is no override |
| App Privacy | Published as one data type: Purchases → Purchase History, used for App Functionality, not linked to the user, not used for tracking. This matches RevenueCat's privacy manifest and the privacy policy. |
| Server notifications | Production and sandbox URLs both point to RevenueCat's Apple notification URL (Version 2). |

## Before review

- **SafeZone Pro must go with the app version.** Apple requires the first non-consumable to be
  submitted with a new app version. Its review screenshot (`screenshots/review/safezone-pro-paywall.png`)
  was uploaded on 13 November 2026, and the purchase is Ready to Submit. On the 1.0 version page, add it
  under In-App Purchases before submitting.
- **Paid Applications agreement.** It must be active in Business for the purchase to be sold.
- **Content Rights.** Still to answer in App Information ("Set Up Content Rights Information").
- **Build.** The IPA from 10 November (build 1) has no purchase in it. Archive a new build (1.0 (2))
  from this code.

- **iPad screenshots are done** (see "iPad screenshots" below). iPhone screenshots exist for en-US
  and 12 translated languages (see "iPhone screenshots"). he, ro, th, en-GB and en-AU still fall back
  to the en-US iPhone set.
- The publisher submits the app for review.

## iPad screenshots (uploaded 14 November 2026)

- **Upload:** 7 screenshots per listing in the 13-inch iPad slot (`APP_IPAD_PRO_3GEN_129`, 2064×2752, no alpha) for all 18 localizations of version 1.0. Read back: 7/7, all `COMPLETE`.
- **Languages:** en-US, en-GB and en-AU share the English set. Every other listing has its own translated headlines.
- **Design:** Canva design "SafeZone AR — iPad App Store screenshots" has one page per language. It matches the iPhone set: white background, orange and black headline, iPad frame with an orange halo.
- **Files:** `screenshots/ipad-canva/<language>/01-07.png`, plus `overview-1..4.png` contact sheets. The raw simulator captures are in `screenshots/ipad-raw/`. The app UI in the shots is English, except Turkish.
- **Export:** this Canva plan cannot download PNGs at a custom size. The finals were made from the print-quality PDF (full-resolution images, vector text), rendered at 2× and cut into slides.

## iPhone screenshots (uploaded 15 November 2026)

- **Upload:** 7 screenshots per language in the same iPhone slot as en-US (`APP_IPHONE_61`, 1179×2556, no alpha). The 12 languages are es-MX, fr-FR, ja, tr, pt-BR, ko, it, ar-SA, el, id, zh-Hant and hr. Read back: 7/7, all `COMPLETE`.
- **Order:** 01 hero, 02 shake test, 03 scan, 04 take cover, 05 fix-it plan, 06 Earthquake Mode, 07 privacy.
- **Source:** the images were generated in ChatGPT from the `docs/store-art-prompts` prompts, in 12 shared chats, mostly out of order. Each image was placed by its content. `screenshots/iphone/sources.txt` records which chat image fills which slot.
- **Fitting:** ChatGPT returned 794×1981 (narrower than 1179×2556) and a few 852×1846. Nothing was stretched or cropped.
  - Every image was scaled uniformly to 2556 tall.
  - Phone shots: the white side margins continue each row's edge color.
  - Heroes: the full-bleed photo gets plain white side margins (about 77 px).
  - The 852×1846 images already had the right shape and were only scaled.
- **Files:** `screenshots/iphone/<language>/01-07.png`, plus `overview-1..3.png`.
- **Still missing:** he, ro and th have no iPhone set yet.
