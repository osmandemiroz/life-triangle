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

## Before review

- Because iPad is supported, App Store Connect needs 13-inch iPad screenshots as well as
  the iPhone ones (`docs/app-store-screenshot-prompts.md`). Setting
  `TARGETED_DEVICE_FAMILY = 1` would make the app iPhone-only, like FREQ.
- The publisher submits the app for review.
