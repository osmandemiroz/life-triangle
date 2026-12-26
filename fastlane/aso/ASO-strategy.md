# SafeZone AR — keyword strategy (16 locales)

Research date: 2026-11-12. Method: vibe-aso phase 1 (keyword research) and the keyword part of
phase 2 (name, subtitle, keyword field per locale). The vibe-aso config has `keyword_source: none`,
so demand comes from Apple's own search autosuggest (completion order reflects volume; no completion
means the term is below Apple's floor). Difficulty comes from who ranks for the term and how many
ratings they have. Raw data is in `data/`.

- **App Store Connect:** app `6833083545` (Yiğit Uzun's team), version 1.0 in Prepare for Submission.
  The live listing has only en-US, with the name `SafeZone AR` and no subtitle, keywords or description.
- **The `~/.vibe-aso` key can't see this app** because it belongs to the personal account. Reads were
  done with the team key from `PUBLISHING.md`, passed to vibe-aso's `asc.rb` through its env overrides.
- **Files:** `keyword_plan.py` is the single source and writes `../metadata/<locale>/{name,subtitle,keywords}.txt`.
  `validate_keywords.py` is the automated review.

## What the app is, for search

You scan a room with LiDAR. The app shows where to take cover and what could fall or tip over, shakes
a copy of the room in an earthquake simulator, and gives a fix-it plan. It also has an offline
Drop · Cover · Hold On Earthquake Mode and a drill.

It does **not** send earthquake alerts and does **not** judge whether the building is safe. Both
limits shape the keyword choices below.

## The finding that drives the whole plan: who indexes what

Apple indexes, in each storefront, only the localizations listed for it
(`data/storefront-indexing.json`, from Apple's *App Store localizations* table):

| Storefront | Localizations indexed |
|---|---|
| United States | en-US + es-MX, zh-Hant, ko, ar-SA (and others we don't ship) |
| Japan | ja + en-US |
| Türkiye, Greece, Indonesia, Romania, Croatia, Israel, Thailand | **en-GB** (default) + the local language |
| Mexico, Chile, Peru, Ecuador, Colombia, Central America | es-MX + en-GB |
| Italy · Taiwan, Hong Kong · Korea | local + en-GB |
| New Zealand, Australia | en-AU + en-GB |
| Morocco | en-GB + ar-SA + fr-FR |
| Nepal, Philippines, Albania, India, Pakistan, UK | en-GB |

Three consequences:

- **en-GB is the English listing of almost every earthquake country.** en-US only reaches the US and
  Japan, so en-GB has to carry the full core English set.
- **en-US and en-GB never share a storefront**, so giving both the same set wastes nothing.
- **en-AU and en-GB do share New Zealand and Australia.** en-AU's subtitle and keywords therefore only
  add words en-GB lacks. That gives about 130 extra characters in New Zealand, a top earthquake market.
  en-AU keeps the same *name* on purpose, because the name is what New Zealand shoppers see.

## Locale set: why these 16

These are the earthquake-exposed markets with real iPhone use, each in the localization its storefront
indexes:

- **Core:** en-US, en-GB, en-AU, tr. Turkish is the app's second UI language.
- **High-hazard markets:** ja, es-MX, it, el, id, zh-Hant, ro, hr, ko, th, he, ar-SA.

Left out:

- **en-CA:** Canada then gets the en-US listing, which is identical, so nothing is lost.
- **zh-Hans:** apps without an ICP filing can't be sold in China mainland.
- **es-ES, pt-PT, fr-FR, de-DE, hi:** low earthquake salience, or people there search in English
  and en-GB already covers them.

## Competition, in one paragraph

Every head term ("earthquake", "deprem", "sismo", "地震", "σεισμός", "gempa"…) is owned by alert and
tracker apps in the Weather category, with 2k–150k ratings. SafeZone can't win those terms soon and
doesn't serve that intent.

The preparedness niche is nearly empty. The top US results for "earthquake safety" are two kids'
cartoon games (652 and 35 ratings). Nobody puts "earthquake simulator" in their name except iTemblor
and a tower-building game, yet it is the **#1 completion for "earthquake s"** in the US, UK, NZ,
Canada and Türkiye.

In Greece, Romania, Croatia, Thailand, Israel and Indonesia, the local-language head term returns almost
only English-named alert apps. A local-language name with the head term is a near-free first-page slot.

## English keyword evidence

| Keyword | Surface | Evidence (autosuggest) | Competition | Why it fits |
|---|---|---|---|---|
| earthquake | Name | head term everywhere | very high (alerts) | the category word; builds every combo below |
| safety | Name | "earthquake safety tips" #4 for "earthquake s" | kids' games (max 652) | exact intent |
| simulator | Subtitle | "earthquake simulator" #1 for "earthquake s" (US/GB/NZ/CA/TR) | iTemblor + games | the app literally shakes your room |
| quake | Subtitle | "quake" completions (quake alert, quakefeed) | alerts | short synonym, builds "quake simulator" |
| room scanner | Subtitle | #2 for "room scan"; "lidar / 3d room scanner" | Polycam, magicplan (high) | true feature; carries lidar/3d combos |
| emergency, preparedness, prep, kit | Keywords | "emergency preparedness (kit)", "emergency prep", "emergency kit" | small apps (max ~1k) | the prep audience |
| disaster | Keywords | "disaster prep", "disaster preparedness" | low | same audience, wider net |
| lidar, 3d, scan | Keywords | "lidar room scanner", "3d room scanner", "room scan lidar" | high, but cheap chars | match how LiDAR owners search |
| tips | Keywords | completes "earthquake safety tips" | kids' game | 4 chars for a top completion |
| triangle, life | Keywords | "triangle of life" completes | none | the app has a dedicated Life Triangle guide |
| drill, plan, checklist, ready | Keywords | below floor / weak ("emergency plan", "ready kit") | low | real features; filler after proven terms |
| en-AU only: safe spot finder, shake test, zone, hazards, furniture, falling, aftershock… | Subtitle/Keywords | mostly below floor | none | adds words en-GB lacks; "safe"+"zone" also catches "safe zone" brand searches |

## Final metadata (all validated)

| Locale | Name | Subtitle | Keywords |
|---|---|---|---|
| en-US | Earthquake Safety: SafeZone AR (30) | Quake Simulator & Room Scanner (30) | emergency,preparedness,disaster,prep,kit,lidar,3d,scan,tips,drill,plan,checklist,triangle,life,ready (100) |
| en-GB | Earthquake Safety: SafeZone AR (30) | Quake Simulator & Room Scanner (30) | *same as en-US* (100) |
| en-AU | Earthquake Safety: SafeZone AR (30) | Safe Spot Finder & Shake Test (29) | survival,guide,family,hazards,falling,furniture,seismic,aftershock,protection,zone,home,cover,tremor (100) |
| tr | Deprem Güvenliği: SafeZone AR (29) | Oda Tarama ve Sarsıntı Testi (28) | anında,uygulaması,afet,acil durum,çantası,yaşam,üçgeni,hayat,simülasyon,tatbikat,hazırlık,mobilya,ev (100) |
| ja | 地震シミュレーション・家具転倒対策｜SafeZone AR (29) | 防災アプリ｜部屋を3Dスキャンして身を守る場所と危険を確認 (29) | 地震対策,シミュレーター,防災グッズ,耐震,家具固定,転倒防止,備え,避難,訓練,揺れ,震度,緊急,非常時,南海トラフ,大地震,備蓄,ハザード,地震体験,ルームスキャン,間取り,机の下,落下物,震災 (99) |
| es-MX | Sismo y Terremoto: SafeZone AR (30) | Simulador, Escáner y Simulacro (30) | temblor,sismos,terremotos,emergencia,kit,mochila,prevención,protección,zona segura,3d,cuarto,muebles (100) |
| it | Terremoto in Casa: SafeZone AR (30) | Simulatore Sismico, Scanner 3D (30) | terremoti,sisma,scosse,prevenzione,emergenza,kit,zaino,planimetria,stanza,sicurezza,mobili,consigli (99) |
| el | Σεισμός & Προστασία: SafeZone (29) | Προσομοίωση, Σάρωση 3D, Άσκηση (30) | σεισμοί,σεισμική,αντισεισμική,ασφάλεια,έκτακτη ανάγκη,κιτ,σακίδιο,έπιπλα,δωμάτιο,προετοιμασία,οδηγός (100) |
| id | Siaga Gempa Bumi: SafeZone AR (29) | Simulasi Guncangan & Pindai 3D (30) | bencana,mitigasi,evakuasi,darurat,tas,latihan,keselamatan,aman,zona,ruangan,kamar,perabot,rumah,siap (100) |
| zh-Hant | 地震防災：3D房間掃描與搖晃模擬器｜SafeZone AR (29) | 找出室內安全避難點與家具倒塌風險，並演練趴下、掩護、穩住 (28) | 避難包,防震,地震對策,緊急,逃生,災害,震災,防災包,地震包,家具固定,平面圖,地震體驗,餘震,演習,天災,大地震,防災準備,安全檢查,防災演練,居家安全,防災用品,緊急應變,居家防災,地震準備 (98) |
| ko | 지진 안전·재난 대비 시뮬레이터: SafeZone AR (30) | 방을 3D 스캔해 안전한 대피 위치·낙하물 위험 확인 (29) | 재난안전,비상가방,생존가방,행동요령,훈련,가구 고정,안전교육,비상,여진,생존,재해,방재,평면도,지진대비,대피요령,시뮬레이션,흔들림,모의훈련,비상용품,생존배낭,진동,가족,대응,응급 (99) |
| th | แผ่นดินไหว รับมือ: SafeZone AR (30) | สแกนห้อง 3D หาจุดหลบภัยในบ้าน (29) | ภัยพิบัติ,ฉุกเฉิน,ความปลอดภัย,จำลอง,หมอบ ป้อง เกาะ,ถุงยังชีพ,อพยพ,เฟอร์นิเจอร์,ซ้อม,เตรียมพร้อม,สั่น (100) |
| he | רעידת אדמה: היערכות \| SafeZone (30) | סריקת חדר 3D, סימולציה ותרגול (29) | רעש,רעידות,חירום,התגוננות,מוכנות,רהיטים,בטיחות,אסון,מקום בטוח,הנחיות,תרגיל,פינוי,מדריך,ערכה,הישרדות (99) |
| ar-SA | الزلازل والسلامة: SafeZone AR (29) | مسح الغرفة ومحاكاة الهزة 3D (27) | زلزال,زلازل,هزات,طوارئ,كوارث,حقيبة,تدريب,استعداد,أثاث,إخلاء,حماية,مكان آمن,إرشادات,هزة أرضية,توابع (98) |
| ro | Cutremur în Casă: SafeZone AR (29) | Simulator Seismic, Scanare 3D (29) | cutremure,seism,pregătire,urgență,rucsac,kit,dezastru,siguranță,mobilier,cameră,exercițiu,protecție (99) |
| hr | Potres i Sigurnost: SafeZone (28) | Simulator, 3D Skener i Vježba (29) | potresi,potresa,hitno,ruksak,pripravnost,zaštita,evakuacija,namještaj,soba,kuća,upute,katastrofa,dom (100) |

Fill: names average 29.4/30, subtitles 29.1/30, keyword fields 99.4/100.

### Per-market notes

- **tr:** Nearly every preparedness phrase is below Apple's floor ("deprem çantası", "deprem
  hazırlık", "deprem tatbikatı" all return nothing). The proven Turkish completions are "deprem
  uygulaması", "deprem anında", "afet çantası", "acil durum" and "yaşam üçgeni", and the keyword field
  is built on those. "Deprem" in the name turns each keyword into a "deprem X" phrase. English
  searches in Türkiye ("earthquake simulator" completes there too) are covered by en-GB.
- **ja:** No-space queries work: "地震シミュレーション", "防災アプリ", "ルームスキャン" and
  "3dスキャン" all complete. 家具転倒対策 is the core Japanese prep concept. The name says
  シミュレーション and the keywords say シミュレーター, because both are searched.
- **es-MX:** It serves Latin America and US Spanish speakers. "Simulacro" means the national drill in
  Mexico, though in Peru it skews to exam mock tests. "kit" and "3d" sit here, as well as in en-GB,
  because Apple doesn't combine words across localizations, so "kit de emergencia" and "escáner 3d"
  need both words in this listing.
- **el, ro, hr:** Their names drop "AR" where keeping it would push out the local keyword. The
  home-screen name stays "SafeZone AR".
- **Brand:** The brand stays in Latin script in every locale. This deliberately departs from
  vibe-aso's "transliterate the brand in non-Latin scripts" rule: the installed app shows
  "SafeZone AR" in every language, so a katakana or Hangul store name would not match what users see
  after installing.

## Rejected terms

- **alert, warning, tracker, detector, map, early warning, "uyarı", "alerta", "速報", "預警":** the
  biggest volume, but those searchers want push alerts. SafeZone sends none, so ranking would only
  bring 1-star "no alerts" reviews.
- **"deprem riskim", "deprem risk haritası", "bina deprem raporum":** real Turkish demand, but they
  ask about the *building*. The app explicitly assesses the room's contents, not the structure.
  Likewise 耐震/抗震 in Chinese (structural seismic resistance). Japanese 耐震 stays, because there it
  also covers furniture: 家具の耐震対策.
- **AFAD, FEMA, ShakeOut, USGS, Kandilli, BMKG, GeoNet, NERV, Protezione Civile, Protección
  Civil, פיקוד העורף, 민방위:** agency or app names. Apple bans other apps' and companies' names in
  keywords (guideline 2.3.7). The validator blocks the common ones.
- **free / ücretsiz / gratis / 無料:** the simulator for more than one room is a paid unlock, so
  "free" would be a rejection risk.
- **survival (US/GB), furniture (US), home safety, floor plan, safe room:** autosuggest shows games,
  shopping or design apps. "survival" and "furniture" survive only in en-AU, as long-tail filler
  combined with "earthquake".
- **Geo filler ("earthquake turkey", "sismos chile", "terremoti italia"):** banned by vibe-aso
  ("adapt, never invent"), and Apple already scopes results by storefront.

## Checks

Run `python3 -I fastlane/aso/validate_keywords.py`. It checks:

- the hard limits (name and subtitle 30, keywords 100 characters), plus fill under 90%;
- spaces after commas, empty or 1-character entries, and duplicates;
- keyword words already present in the name or subtitle;
- words repeated across localizations indexed by the same storefront (with a documented allow-list);
- banned agency or app names, and Apple product names in the name or subtitle.

Current result: **16 locales, 0 errors, 0 warnings.**

Apple's doc says the keyword field is "100 bytes", but App Store Connect enforces 100 *characters*. The
developer's live Turkish listing (Kademe: 100 chars, 110 bytes) and Bird ID's Japanese and Korean
listings (100 chars, 240+ bytes, with 1–2 character entries) were all accepted and read back.

## Descriptions and promotional text (2026-11-12)

The en-US source was written from the app's own copy and code: the 20-run simulator
(`QuakeEngine.swift`), intensity V–X chosen by the user, 12 Prepare Home steps, and the Pro rules in
`ProAccess.swift`. The description says what is included without the word "free" or any price,
because the earthquake simulator for more than one room is a paid unlock.

- **English variants:** en-GB and en-AU are the same text with British spelling ("colours", "torch").
- **Other 13 locales:** translated by four subagents (the vibe-aso `subagents` engine) from one shared
  brief. The brief fixes the brand form, the verbatim atoms, Apple's own localized feature names, and
  each country's protective-action phrase.
- **Turkish:** uses the app's own UI names, and was reviewed line by line against the app.
- **Validation:** `validate_keywords.py` now also checks these fields:
  - description ≤ 4000 and promotional text ≤ 170;
  - the verbatim atoms survive;
  - the bullet count matches the source;
  - no "free" or price word in any language;
  - the text is not left untranslated.

Lengths run 1,184–3,750 characters for descriptions (CJK is denser) and 63–169 for promos.

**Worth a native speaker's look before submission.** The translators found no official three-word
"Drop, Cover, Hold On" slogan for these locales, so they used the common form:

| Locale | Phrase used |
|---|---|
| he | התכופפו, תפסו מחסה, היאחזו (built around the Home Front Command's "תפסו מחסה") |
| el | Σκύψε, Καλύψου, Κρατήσου |
| ro | Apleacă-te, Adăpostește-te, Ține-te |
| hr | Sagni se, pokrij se, drži se |
| it | Abbassati, Riparati, Reggiti |
| ko | 탁자 아래로 들어가 몸을 보호 (the interior ministry's own wording; Korea has no slogan) |

## Before this can go live

1. **Privacy policy and support URLs in every locale** (vibe-aso gotcha). Each `app_info` localization
   needs a privacy URL, and each version localization needs a support URL. Nothing is hosted yet. FREQ
   and Mashd use Firebase Hosting pages (`<site>.web.app/privacy`, `/support`).
2. **Push** with `deliver` using the team key, not `~/.vibe-aso`, and `LC_ALL=en_US.UTF-8` because
   15 of 16 locales are non-ASCII. Then read every locale back. App Store Connect writes need the
   developer's explicit go-ahead in chat. The version has 0 review attachments, so `deliver`'s
   attachment wipe is harmless.
   `LC_ALL=en_US.UTF-8 fastlane deliver --api_key_path ~/.config/freq/yigit/fastlane_api_key.json --app_identifier yigit-uzun.safezone-ar --metadata_path fastlane/metadata --skip_binary_upload true --skip_screenshots true --force true --submit_for_review false --run_precheck_before_submit false --precheck_include_in_app_purchases false`
3. **Categories:** set on 13 November 2026 to Utilities (primary, matching the Info.plist) and Education (secondary).
4. **Name collisions:** if a locale's name is already taken, append a distinguishing word to that one
   locale only, save it back in `keyword_plan.py`, and re-run.
5. **Validate the main keyword with a real tool** (Astro, AppTweak) before 1.1. Autosuggest proves
   demand exists but gives no numbers. vibe-aso recommends this before betting the name on a term.

## Added 2026-11-13: French (fr-FR) and Brazilian Portuguese (pt-BR)

Added so that the localized screenshots in `docs/store-art-prompts/` have listings to go into.
Research uses the same autosuggest method as the rest of this file, in `data/autosuggest.json["FR"]` and `["BR"]`.

**Where they are indexed.** Data is in `data/storefront-indexing.json`.
- **fr-FR:** France, Belgium, Luxembourg, Senegal and Côte d'Ivoire (with en-GB); Switzerland (with en-GB and it);
  Morocco, Algeria and Tunisia (with en-GB and ar-SA); and the US. French matters mostly for North Africa's earthquake
  belt, not for France.
- **pt-BR:** Brazil (with en-GB) and the US. **Portugal indexes pt-PT, not pt-BR**, so Portugal still gets the en-GB
  listing.

**French findings:**
- "séisme" and "tremblement de terre" are the head terms, and alert apps own them.
- "simulateur séisme", "sécurité séisme", "risque sismique" and "triangle de vie" are below the floor.
- "kit de survie" and "kit d'urgence" complete to small prepper apps.
- "scanner 3d" and "scanner lidar" are strong, but owned by room-scanner apps.

**Brazilian findings:**
- "terremoto" is the head term, owned by alert apps.
- "dicas de segurança terremoto", "simulador de terremoto" (a single game), "kit de emergência" and "scanner 3d"
  complete.
- "abalo sísmico", "triângulo da vida" and "simulador terremoto" are below the floor.

| Locale | Name | Subtitle | Keywords |
|---|---|---|---|
| fr-FR | Sécurité Séisme : SafeZone AR (29) | Tremblement de terre & Scan 3D (30) | simulateur,séismes,kit,survie,urgence,scanner,sismique,préparation,risque,maison,meubles,abri,pièce (99) |
| pt-BR | Terremoto em Casa: SafeZone AR (30) | Simulador e Kit de Emergência (29) | segurança,terremotos,scanner,3d,tremor,sismo,abalo,sísmico,sobrevivência,desastre,prevenção,abrigo (98) |

**Choices:**
- **French "Scan 3D".** It repeats en-GB's "scan" in every French storefront. It stays because the phrase "scan 3d"
  only matches inside one listing; "scan" was added to `ALLOWED_SHARED` for that reason.
- **US overlap.** In the US, both listings overlap en-US and es-MX cognates such as terremoto and simulador. That is
  accepted (`SECONDARY` in the validator), because their main markets are elsewhere.
- **Interface language.** Both descriptions say the interface is in English and Turkish, because neither language
  is localized in the app.

## Changed 2026-12-25 for 1.4.53: preparedness and the drill instead of scanning

Six weeks after launch, search results were checked by position (iTunes Search API, first 200 results), next to App Store
autosuggest. Positions, not volumes: neither source gives search numbers.

| Storefront | Ranks | Doesn't rank |
|---|---|---|
| US | earthquake safety 2, earthquake kit 6, earthquake drill 33, earthquake preparedness 41, earthquake simulator 161 | room scanner, lidar room scanner, triangle of life, emergency preparedness |
| Türkiye | deprem güvenliği 1, hayat üçgeni 1, yaşam üçgeni 2, deprem tatbikatı 2, deprem simülasyonu 4, deprem anında 13, deprem hazırlık 14, afet çantası 15, deprem çantası 16 | deprem simülatörü (only 8 apps do), oda tarama |
| Japan | 家具転倒防止 1, 地震対策 3, 地震体験 3, 地震 シミュレーション 4 | |
| Mexico / Italy / Taiwan | simulador de sismos 4 / simulatore terremoto 3 / 地震模擬 7 | |

**Decisions:**
- **English (en-US, en-GB):** the subtitle "Quake Simulator & Room Scanner" becomes "Preparedness Drill & Simulator". The
  scanning words (scanner, lidar, 3d, scan) never ranked and give their space to quake, survival, home and family. The
  preparedness, drill and simulator terms already rank, so they move into the stronger field. "Earthquake" stays in the
  name and combines with all of them.
- **en-AU** loses the words en-GB now carries (survival, guide, home, family) and keeps scan and 3d for New Zealand and
  Australia.
- **Turkish:** "Oda Tarama ve Sarsıntı Testi" becomes "Deprem Simülatörü ve Tatbikatı", a phrase people type that the app
  wasn't found for. "tatbikat" leaves the keyword field, which gains "öncesi" (deprem öncesi).
- **Everything else is unchanged.** Those listings already rank for their main terms.
- **Check again** four weeks after release, with the same searches. If "earthquake simulator" and "deprem simülatörü"
  haven't moved, put the old subtitle back.

## In-App Events: Earthquake-Ready New Year (added 2026-12-25)

Installs are the main limit, and an event card is a second place in search results and on the product page, without an ad
budget. Texts, dates and settings: `event_new_year_2027.py` (18 locales, checked against Apple's limits).

- **Why the new year:** people make plans for their home in January, and it belongs to no disaster. It runs in every
  storefront at once.
- **Words:** the event name carries the main term in each language (earthquake, deprem, 地震, sismo, terremoto…), and the
  short description carries what people do: test, secure, drill. The name doesn't repeat the badge, and no text has a
  price, "best" or "free".
- **Settings:** badge Challenge, no purchase needed, for new users, high priority, 175 territories. The card appears on
  1 January 2027, the event runs from 4 January to 1 February, always at 08:00 UTC.
- **Link:** `safezonear://event/new-year-2027`. It only works from version 1.4.53, so **1.4.53 has to be released before
  the card appears on 1 January.**
- **Artwork:** `screenshots/in-app-events/new-year-2027/` (card 3840×2160, details 2160×3840), without any text, because
  the App Store writes over the lower part.
- **Judge it** in App Store Connect > Analytics > In-App Events: event page views, then downloads from the event.

**Next events, one at a time:**

| When | Where | Idea |
|---|---|---|
| 1–7 March 2027 | Türkiye | Deprem Haftası: a family drill week. Submit by about 20 February |
| 30 August – 5 September 2027 | Japan | 防災週間 (Disaster Preparedness Week): secure the furniture |
| 21 October 2027 | US, Canada, Italy and other ShakeOut countries | The Great ShakeOut drill |

Each event needs its own entry in `SeasonalEvent` and an app update, because the app only opens events it knows.
