#!/usr/bin/env python3
"""Single source for SafeZone AR's per-locale name / subtitle / keyword field.

Run from the repo root:  python3 -I fastlane/aso/keyword_plan.py
It writes fastlane/metadata/<locale>/{name,subtitle,keywords}.txt and prints
the character counts; then run validate_keywords.py. The reasoning for every
choice is in fastlane/aso/ASO-strategy.md.

Keyword candidates are listed in priority order. `pack` takes them in that
order and adds every one that still fits in 100 characters, so a long term
that does not fit is skipped and a shorter, lower-priority one can still use
the space. An entry with a comma ("triangle,life") is packed as one unit,
because its words only work together.
"""
import pathlib
import unicodedata

OUT = pathlib.Path(__file__).resolve().parents[1] / "metadata"
KEYWORD_LIMIT = 100

PLAN = {
    # ── English ────────────────────────────────────────────────────────────
    # en-US: United States, plus Japan's second language. Since 1.4.53 the
    # subtitle leads with preparedness and the drill: in six weeks the scanning
    # words (room scanner, lidar, 3d) never ranked, while the preparedness terms did.
    "en-US": (
        "Earthquake Safety: SafeZone AR",
        "Preparedness Drill & Simulator",
        ["emergency", "disaster", "prep", "kit", "quake", "survival", "tips", "plan",
         "checklist", "triangle,life", "home", "ready", "guide", "seismic", "shake",
         "family", "room"],
    ),
    # en-GB: the English listing in Türkiye, Greece, Indonesia, Romania, Croatia,
    # Israel, Thailand, Morocco, Nepal, the Philippines, Latin America, Italy,
    # Taiwan, Hong Kong, Korea, New Zealand and Australia. It never shares a
    # storefront with en-US, so it carries the same core set.
    "en-GB": (
        "Earthquake Safety: SafeZone AR",
        "Preparedness Drill & Simulator",
        ["emergency", "disaster", "prep", "kit", "quake", "survival", "tips", "plan",
         "checklist", "triangle,life", "home", "ready", "guide", "family", "seismic",
         "room"],
    ),
    # en-AU: New Zealand and Australia, where en-GB is indexed as well, so its
    # subtitle and keywords only add words en-GB does not have.
    "en-AU": (
        "Earthquake Safety: SafeZone AR",
        "Safe Spot Finder & Shake Test",
        ["hazards", "falling", "furniture", "aftershock", "protection", "zone", "cover",
         "tremor", "evacuation", "shelter", "quakes", "scan", "lidar", "3d", "family",
         "seismic"],
    ),
    # ── Türkiye (with en-GB) ───────────────────────────────────────────────
    # Since 1.4.53 the subtitle names the simulator and the drill: "deprem simülatörü" didn't
    # find the app at all, and "oda tarama" never ranked.
    "tr": (
        "Deprem Güvenliği: SafeZone AR",
        "Deprem Simülatörü ve Tatbikatı",
        ["anında", "uygulaması", "afet", "acil durum", "çantası", "yaşam,üçgeni", "hayat",
         "simülasyon", "hazırlık", "öncesi", "güvenli,alan", "sarsıntı", "çök kapan tutun",
         "rehber", "mobilya", "oda", "ev"],
    ),
    # ── Japan (with en-US) ─────────────────────────────────────────────────
    "ja": (
        "地震シミュレーション・家具転倒対策｜SafeZone AR",
        "防災アプリ｜部屋を3Dスキャンして身を守る場所と危険を確認",
        ["地震対策", "シミュレーター", "防災グッズ", "耐震", "家具固定", "転倒防止", "備え",
         "避難", "訓練", "揺れ", "震度", "緊急", "非常時", "南海トラフ", "大地震", "備蓄",
         "ハザード", "地震体験", "ルームスキャン", "間取り", "机の下", "落下物", "震災"],
    ),
    # ── Spanish: Mexico, Chile, Peru, Ecuador, Colombia, Central America
    #    (with en-GB) and the US (with en-US) ──────────────────────────────
    "es-MX": (
        "Sismo y Terremoto: SafeZone AR",
        "Simulador, Escáner y Simulacro",
        ["temblor", "sismos", "terremotos", "emergencia", "kit", "mochila", "prevención",
         "protección", "zona segura", "3d", "cuarto", "muebles", "desastre",
         "triángulo,vida", "plan", "casa", "guía", "consejos", "evacuación"],
    ),
    # ── Italy (with en-GB) ─────────────────────────────────────────────────
    "it": (
        "Terremoto in Casa: SafeZone AR",
        "Simulatore Sismico, Scanner 3D",
        ["terremoti", "sisma", "scosse", "prevenzione", "emergenza", "kit", "zaino",
         "planimetria", "stanza", "sicurezza", "mobili", "esercitazione", "triangolo,vita",
         "protezione", "consigli", "piano", "guida", "evacuazione"],
    ),
    # ── Greece (with en-GB) ────────────────────────────────────────────────
    "el": (
        "Σεισμός & Προστασία: SafeZone",
        "Προσομοίωση, Σάρωση 3D, Άσκηση",
        ["σεισμοί", "σεισμική", "αντισεισμική", "ασφάλεια", "έκτακτη ανάγκη", "κιτ",
         "σακίδιο", "έπιπλα", "δωμάτιο", "προετοιμασία", "κίνδυνοι", "οδηγός", "μετασεισμός",
         "δόνηση", "καταφύγιο", "εκκένωση"],
    ),
    # ── Indonesia (with en-GB) ─────────────────────────────────────────────
    "id": (
        "Siaga Gempa Bumi: SafeZone AR",
        "Simulasi Guncangan & Pindai 3D",
        ["bencana", "mitigasi", "evakuasi", "darurat", "tas", "latihan", "keselamatan",
         "aman", "zona", "ruangan", "kamar", "perabot", "rumah", "panduan", "persiapan",
         "lindu", "tanggap", "siap"],
    ),
    # ── Taiwan, Hong Kong (with en-GB) and the US (with en-US) ─────────────
    "zh-Hant": (
        "地震防災：3D房間掃描與搖晃模擬器｜SafeZone AR",
        "找出室內安全避難點與家具倒塌風險，並演練趴下、掩護、穩住",
        ["避難包", "防震", "地震對策", "緊急", "逃生", "災害", "震災", "防災包", "地震包",
         "家具固定", "平面圖", "地震體驗", "餘震", "演習", "天災", "大地震", "防災準備",
         "安全檢查", "防災演練", "居家安全", "防災用品", "緊急應變", "居家防災", "地震準備",
         "防災教育", "強震", "求生", "災難"],
    ),
    # ── Korea (with en-GB) and the US (with en-US) ─────────────────────────
    "ko": (
        "지진 안전·재난 대비 시뮬레이터: SafeZone AR",
        "방을 3D 스캔해 안전한 대피 위치·낙하물 위험 확인",
        ["재난안전", "비상가방", "생존가방", "행동요령", "훈련", "가구 고정", "안전교육",
         "비상", "여진", "생존", "재해", "방재", "평면도", "지진대비", "대피요령", "시뮬레이션",
         "흔들림", "모의훈련", "비상용품", "생존배낭", "진동", "가족", "대응", "응급", "체크리스트"],
    ),
    # ── Thailand (with en-GB) ──────────────────────────────────────────────
    "th": (
        "แผ่นดินไหว รับมือ: SafeZone AR",
        "สแกนห้อง 3D หาจุดหลบภัยในบ้าน",
        ["ภัยพิบัติ", "ฉุกเฉิน", "ความปลอดภัย", "จำลอง", "หมอบ ป้อง เกาะ", "ถุงยังชีพ",
         "อพยพ", "เฟอร์นิเจอร์", "ซ้อม", "เตรียมพร้อม", "คู่มือ", "แรงสั่น", "อาฟเตอร์ช็อก", "สั่นไหว", "สั่น"],
    ),
    # ── Israel (with en-GB) ────────────────────────────────────────────────
    "he": (
        "רעידת אדמה: היערכות | SafeZone",
        "סריקת חדר 3D, סימולציה ותרגול",
        ["רעש", "רעידות", "חירום", "התגוננות", "מוכנות", "רהיטים", "בטיחות", "אסון",
         "מקום בטוח", "הנחיות", "תרגיל", "פינוי", "מדריך", "ערכה", "הישרדות", "משפחה", "בית"],
    ),
    # ── Arabic: Morocco (with en-GB, fr-FR) and the US (with en-US) ────────
    "ar-SA": (
        "الزلازل والسلامة: SafeZone AR",
        "مسح الغرفة ومحاكاة الهزة 3D",
        ["زلزال", "زلازل", "هزات", "طوارئ", "كوارث", "حقيبة", "تدريب", "استعداد", "أثاث",
         "إخلاء", "حماية", "مكان آمن", "إرشادات", "هزة أرضية", "توابع"],
    ),
    # ── Romania (with en-GB) ───────────────────────────────────────────────
    "ro": (
        "Cutremur în Casă: SafeZone AR",
        "Simulator Seismic, Scanare 3D",
        ["cutremure", "seism", "pregătire", "urgență", "rucsac", "kit", "dezastru",
         "siguranță", "mobilier", "cameră", "exercițiu", "protecție", "ghid",
         "triunghiul,vieții", "evacuare"],
    ),
    # ── Croatia (with en-GB) ───────────────────────────────────────────────
    "hr": (
        "Potres i Sigurnost: SafeZone",
        "Simulator, 3D Skener i Vježba",
        ["potresi", "potresa", "hitno", "ruksak", "pripravnost", "zaštita", "evakuacija",
         "namještaj", "soba", "kuća", "upute", "katastrofa", "priprema", "savjeti",
         "sklonište", "dom"],
    ),
    # ── French: France, Belgium, Luxembourg, Senegal, Côte d'Ivoire (with en-GB),
    #    Switzerland (with en-GB + it), Morocco, Algeria, Tunisia (with en-GB +
    #    ar-SA) and the US (with en-US). Added 2026-11-13; research in
    #    data/autosuggest.json["FR"]. "séisme" and "tremblement de terre" are the
    #    head terms (alert apps own them); "simulateur séisme" is below the floor,
    #    so "simulateur" rides in the keyword field.
    "fr-FR": (
        "Sécurité Séisme : SafeZone AR",
        "Tremblement de terre & Scan 3D",
        ["simulateur", "séismes", "kit", "survie", "urgence", "scanner", "sismique",
         "préparation", "risque", "maison", "meubles", "abri", "catastrophe", "secours",
         "exercice", "prévention", "famille", "pièce", "conseils"],
    ),
    # ── Brazilian Portuguese: Brazil (with en-GB) and the US (with en-US).
    #    Portugal indexes pt-PT, not pt-BR. Research in data/autosuggest.json["BR"]:
    #    "terremoto" is the head term; "dicas de segurança terremoto",
    #    "simulador de terremoto" and "kit de emergência" all complete.
    "pt-BR": (
        "Terremoto em Casa: SafeZone AR",
        "Simulador e Kit de Emergência",
        ["segurança", "terremotos", "scanner", "3d", "tremor", "sismo", "abalo", "sísmico",
         "sobrevivência", "desastre", "prevenção", "abrigo", "proteção", "primeiros,socorros",
         "evacuação", "cômodo", "móveis", "dicas", "família", "treino", "risco",
         "triângulo,vida"],
    ),
}


def nfc(s):
    return unicodedata.normalize("NFC", s)


def pack(candidates, limit=KEYWORD_LIMIT):
    chosen, used = [], 0
    for c in candidates:
        c = nfc(c)
        cost = len(c) + (1 if chosen else 0)
        if used + cost <= limit:
            chosen.append(c)
            used += cost
    dropped = [nfc(c) for c in candidates if nfc(c) not in chosen]
    return ",".join(chosen), dropped


def main():
    for loc, (name, subtitle, cands) in PLAN.items():
        d = OUT / loc
        d.mkdir(parents=True, exist_ok=True)
        kw, dropped = pack(cands)
        for field, val in (("name", nfc(name)), ("subtitle", nfc(subtitle)), ("keywords", kw)):
            (d / f"{field}.txt").write_text(val + "\n", encoding="utf-8")
        print(f"{loc:8} name {len(nfc(name)):>2}/30  subtitle {len(nfc(subtitle)):>2}/30  "
              f"keywords {len(kw):>3}/100  dropped: {', '.join(dropped) or '—'}")


if __name__ == "__main__":
    main()
