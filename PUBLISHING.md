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
| Version / build | `1.0.26 (4)` in preparation; `1.0 (3)` is live (builds 1 and 2 also uploaded; build 1 has no purchase, build 2 is English and Turkish only) |
| App languages | 16: en, tr, es, fr, pt-BR, it, ja, ko, zh-Hant, id, el, ro, hr, th, ar, he (since build 3) |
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

## Build 2 (15 November 2026)

- **What's new since build 1:**
  - the SafeZone Pro purchase;
  - **Draw a Room** for iPhones and iPads without LiDAR;
  - floor-plan marking of missing hazards and safe spots;
  - the review-prompt policy (`ReviewPrompt.swift`);
  - Rate and Share in Settings;
  - App Store links in the drill, the PDF report and the shopping list.
- **Archive:** `/Users/osmandemiroz/Desktop/yigit/SafeZoneAR-Yigit-1.0-build2.xcarchive`
- **IPA:** `/Users/osmandemiroz/Desktop/yigit/SafeZoneAR-Yigit-1.0-build2/life-triangle.ipa` (31 MB)
- **Checked in the IPA:**
  - `codesign --verify --deep --strict` passes, signed by `Apple Distribution: YIGIT UZUN (6WLRJ2NL45)`;
  - `1.0 (2)`, `MinimumOSVersion = 18.0`, `ITSAppUsesNonExemptEncryption = false`;
  - `get-task-allow = false`;
  - profile `SafeZone AR AppStore Yigit`;
  - `PrivacyInfo.xcprivacy` and the app icon are included;
  - the binary holds the App Store RevenueCat key and not the Test Store key.
- **Tests:** the full unit suite passed before the final polish. After it, the RoomDraft, ReviewPromptPolicy, ProAccess and SafetyAssessmentEngine suites (48 tests) passed. The Release build compiled.
- **Upload:** `fastlane pilot upload` (same command as build 1, with this IPA). App Store Connect read back build 2 as `VALID` the same day. No TestFlight distribution yet.

## Build 3 (17 November 2026): the app in 16 languages

- **Why:** build 2's interface was English and Turkish only, while the store listing has 18 localizations. Build 3 localizes
  the whole app into every store language.
- **What changed:**
  - `Localizable.xcstrings`: 14 new languages (es, fr, pt-BR, it, ja, ko, zh-Hant, id, el, ro, hr, th, ar, he), 1,209
    entries each: every string used by the Release and Debug builds, plus the 3 plural strings as real plural variants.
    46 keys that no code uses any more stay English-only (Xcode marks them stale).
  - `InfoPlist.xcstrings`: the camera permission text and display name in every language.
  - `AppShortcuts.xcstrings`: both Siri phrases in every language.
  - `knownRegions` lists the 16 languages.
  - 8 directional arrows switched to `arrow.forward` / `chevron.forward` / `chevron.backward` so they mirror in Arabic and
    Hebrew.
  - Counts that would need grammatical agreement in Romanian, Croatian and Arabic use a label form ("Pericole: 3");
    Romanian uses "20 de cutremure" because the simulator always runs 20.
- **Tests:** all 220 unit tests passed.
- **Store copy:** the fr-FR and pt-BR descriptions no longer say the interface is English and Turkish only, and fr-FR now has
  the "No LiDAR? Draw the room" bullet (3,988 characters). Both were pushed with the API and read back.

## Version 1.0.26, build 4 (21 November 2026): Earthquake Mode rebuilt

- **Why:** the user asked to adapt QuakeReady's emergency features into Earthquake Mode, without an alerts section
  and without a backend.
- **What changed:** During Shaking / After Shaking tabs; I'm Safe / I Need Help texts through Apple's Messages composer
  (optional one-shot location); the Emergency Plan screen (up to 5 contacts, two meeting points); High-rise and Near the
  coast situations; the after-shaking checklist; Apple's Emergency SOS steps; a whistle-like signal tone and a Morse SOS
  flashlight. New `NSLocationWhenInUseUsageDescription` in all 16 languages. Privacy page section added in
  `hosting/privacy.html` (deploy it before release).
- **Built from a snapshot:** a widget session was editing the same checkout, so the archive was made from a copy of
  the verified tree in the session scratchpad, not from the working folder.
- **Archive:** `/Users/osmandemiroz/Desktop/yigit/SafeZoneAR-Yigit-1.0.26-build4.xcarchive`
- **IPA:** `/Users/osmandemiroz/Desktop/yigit/SafeZoneAR-Yigit-1.0.26-build4/life-triangle.ipa`
- **Store text:** What's New and Promotional Text for all 18 localizations come from
  `fastlane/aso/release_1_0_26.py` (writes `release_notes.txt` and `promotional_text.txt`). They were pushed to version
  1.0.26 (`39eb978a-9880-4f46-8c8b-3a5e23556402`) with the API and read back with 0 mismatches.

## SafeZone Pro (in-app purchase, set up 11 November 2026)

| | |
|---|---|
| Product | `safezone_pro_lifetime`, Non-Consumable, Apple ID `6833484241` |
| Reference name | SafeZone Pro (one-time) |
| Price | US $9.99 base, Apple's automatic prices elsewhere (Türkiye ₺499.99), all 175 countries |
| Family Sharing | On (it can never be turned off) |
| Store text | All 18 store localizations (name "SafeZone Pro" plus a localized description; 16 added on 17 November 2026), with review notes saying where the purchase appears |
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

## Submitted for review (17 November 2026)

Version **1.0 (build 3)** and **SafeZone Pro** were submitted together on 17 November 2026 at 00:16 Istanbul time
(2026-11-16 21:16 UTC), as review submission `ab22fb4e-314c-4255-9c88-9d30bc27889d`. The API reads back
`WAITING_FOR_REVIEW` for the submission, the version and the purchase. Release type is **Manual**: once Apple approves,
someone has to press Release in App Store Connect.

How it was done: the version was added to a draft submission through the API. The purchase could not be added that way
(see below), so in Chrome it was added with SafeZone Pro → **Add for Review** → "Draft iOS Submission". The draft panel
said both items "will be reviewed together with iOS version 1.0", and **Submit for Review** returned "2 Items Submitted".

### Resubmitted with app preview videos (17 November 2026)

To add app preview videos, the first submission was cancelled and 1.0 was submitted again. The steps were:

1. Submission `ab22fb4e…` was cancelled through the API at about 18:30 Istanbul time. The version became `DEVELOPER_REJECTED` and the purchase `READY_TO_SUBMIT`.
2. Thirteen previews were uploaded, one per localization, into the `IPHONE_61` preview slot. That is the same 6.1" slot as the iPhone screenshots. Each was read back as `COMPLETE`.
   - The locales are en-US, es-MX, fr-FR, pt-BR, it, el, id, hr, ja, ko, zh-Hant, ar-SA and tr. en-GB and en-AU fall back to en-US.
   - Each video is 886×1920, 30 fps and about 29 s long, with a silent stereo AAC track. The poster frame is at 0:10.
   - Files: `screenshots/app-preview/iphone/<locale>.mp4`. Pipeline: `tools/app-preview/`.
3. Resubmitting first failed with `STATE_ERROR.PPM.compliance.form.…PENDING_COLLECT.NEW_APP_SUBMISSION_BLOCK`. Two new **App Compliance** forms for China mainland were missing. Spaceship hides the details; a raw API call lists them under `meta.associatedErrors`. On the user's answers, both were saved as **No** and now show **Active**:
   - **Security Assessment**: no end-to-end encrypted messaging and no distribution of AI-generated content.
   - **AI Generated or Synthetic Content**: no AIGC services. The only model is the on-device Core ML object detector.
4. Version 1.0 (build 3) was added to draft `2734f03b-d32f-4202-b625-9293f5729f4e` through the API. SafeZone Pro was added in Chrome via **Add for Review**, then the draft was submitted. The panel showed "2 Items Submitted".
5. Read-back at 15:36 UTC: the submission, the version and the purchase are all `WAITING_FOR_REVIEW`. The release type is still Manual.

## Before review (all done)

- **SafeZone Pro must go with the app version.** Done (see above). Apple requires the first non-consumable to be
  submitted with a new app version. Its review screenshot (`screenshots/review/safezone-pro-paywall.png`)
  was uploaded on 13 November 2026. The 1.0 version page has no In-App Purchases section; the purchase's own
  **Add for Review** menu offers the existing draft submission instead.
- **Paid Applications agreement.** Checked in Business on 17 November 2026: the Paid Apps and Free Apps agreements are
  both Active until 23 September 2027, the TRY bank account is Active, and the U.S. W-8BEN tax forms are Active. The
  Brazil tax form and the Mexico tax questionnaire still say "Missing Tax Info"; the account holder can fill them in
  under Business → Tax Forms.
- **Content Rights.** Done: the API reads back `DOES_NOT_USE_THIRD_PARTY_CONTENT` (checked 16 November 2026).
- **App Review notes.** Added on 16 November 2026 (they were empty): no login needed, the demo paths (Shake Test,
  Earthquake Now), Draw a Room on non-LiDAR devices, where SafeZone Pro and Restore are, on-device processing, and the
  16 interface languages.
- **The first purchase can't be added through the API.** `POST /v1/inAppPurchaseSubmissions` returns 409
  `STATE_ERROR.FIRST_NON_CONSUMABLE_MUST_BE_SUBMITTED_ON_VERSION`, even with the version already in the draft. Use the
  website: the purchase's **Add for Review** → the draft that holds the version → **Submit for Review**. The Claude
  desktop browser pane can't show Apple's sign-in form; Chrome (already signed in) works.
- **Build.** Done: **build 3** (16 languages) was attached on 17 November 2026. Before that, **build 2** was selected on 16 November 2026, replacing
  build 1 (10 November), which has no purchase in it.

- **iPad screenshots are done** (see "iPad screenshots" below). iPhone screenshots exist for en-US
  and 12 translated languages (see "iPhone screenshots"). he, ro, th, en-GB and en-AU still fall back
  to the en-US iPhone set.
- Submitted for review on 17 November 2026 (see "Submitted for review" above).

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

## Product page header and search art (uploaded 15 November 2026)

App Store Connect now has two more image slots per listing:
- **Header:** `PRODUCT_PAGE_HEADER_ASSET`, 3840×1646.
- **Search results:** `APP_STORE_SEARCH_RESULTS_ASSET`, 3840×2560.

- **Upload:** a localized header and search image for the 15 translated listings: tr, ja, ko, zh-Hant, th, he, ar-SA, es-MX, fr-FR, pt-BR, it, el, id, ro and hr. Read back the same day: both placements are `ACTIVE` on all 15.
- **App card in the search image:** on the Turkish search image, the protection-spot card shows the app's Turkish strings, "Bir korunma noktanız var" and "Sağlam masanın altı" (Inter, in the card's own green and near-black). It matches the Turkish iPhone and iPad screenshots. Every other language keeps the English card, because the app's interface ships in English and Turkish only.
- **English:** en-US keeps the art that was already uploaded on 13 November. en-GB and en-AU fall back to it.
- **Design:** the Canva design "SafeZone AR — App Store header & search art (localized)" has one page per language. Each page is 3840×4206, with the header on top and the search image below.
  - The background is the en-US living-room art with its headline removed.
  - The headline uses the screenshot style: an orange and near-black split, bold for the header, bold plus regular for the search image.
- **Fonts:** chosen per script, so every character renders in a real typeface rather than a fallback.

  | Script | Font |
  |---|---|
  | Latin and Greek | Inter |
  | Japanese | Noto Sans JP |
  | Korean | Noto Sans KR |
  | Traditional Chinese | Source Han Sans (思源黑体) |
  | Thai | Noto Sans Thai |
  | Hebrew | Heebo |
  | Arabic | IBM Plex Sans Arabic |

- **Safe area:**
  - Each headline is measured in its own font, centred, and shrunk only if needed to fit Apple's safe area.
  - The header safe area is 29–71% of the width and 30–70% of the height. The search safe area is 22–78% of the width and 30–70% of the height.
  - The text stays readable however the store crops the image on each device.
  - The header line sits on the plain wall above the "1" badge. Only the tall Thai and Arabic marks rise slightly above the safe line.
  - Hebrew and Arabic run right to left.
- **Files:** `screenshots/product-page/<language>/header.png` and `search.png`, plus `overview-1..2.png`.
  - The `en` folder holds a safe-area version of the English art. It is ready to replace the en-US images, but has not been uploaded.
- **How it was uploaded:** through the App Store Connect asset-library API.
  1. Create an `appAssetLibraryImages` record and upload the bytes.
  2. PATCH it with `uploaded: true`.
  3. Once it reaches `PREPARE_FOR_SUBMISSION`, create an `appAssetLibraryPlacements` record that links the image to the version localization.
