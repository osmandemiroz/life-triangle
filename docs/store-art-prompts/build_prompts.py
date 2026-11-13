#!/usr/bin/env python3
"""Single source for SafeZone AR's App Store image prompts in every language.

Edit this file, never the generated Markdown, then run:

    python3 docs/store-art-prompts/build_prompts.py

It writes docs/store-art-prompts/<locale>.md and checks that the English screenshot
prompts it builds are word for word the ones in docs/app-store-screenshot-prompts.md,
so every language uses exactly the same style block.

What gets translated:
- headlines, captions and the marketing labels drawn outside the phone (pills, chips,
  legend cards) are translated for every language;
- text on the phone screen, and on cards copied from it, is the app's real interface.
  The app ships in English and Turkish only, so it stays English everywhere except
  Turkish. Showing a Japanese interface would promise Japanese UI the app doesn't have.
"""
from __future__ import annotations

import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
EN_DOC = HERE.parent / "app-store-screenshot-prompts.md"

O, B = "o", "b"  # headline parts: heavy safety orange / regular near-black
LATIN_FONT = "a clean geometric grotesk like SF Pro Display"

# --------------------------------------------------------------------------------------
# Text on the phone screen (the app's real interface)
# --------------------------------------------------------------------------------------
UI_EN = dict(
    cancel="Cancel", walls="Walls", windows="Windows", objects="Objects", finish_scan="Finish Scan",
    living_room="Living Room", safety_map="Safety map", protection_spot="You have a protection spot",
    under_table="Under the sturdy table",
    verdict="Drop to your hands and knees, crawl under the table, and hold on to a leg with one hand.",
    quake_test="Earthquake Test", simulate="Simulate an Earthquake",
    fixit="Fix-it Plan", fixit_sub="Secure what would fall first", pct="25%", fixes_done="1 of 4 fixes done",
    time_left="About 35 minutes left", bedroom="Bedroom", now="Now", plan_done="With the plan done",
    severe="Severe", low="Low", task1="Anchor it to the wall", bookcase="Bookcase", min15="15 min",
    low_cost="Low cost", task2="Strap the TV down", tv="TV", min10="10 min",
    task3="Put heavy things on the bottom shelves",
    quake_mode="Earthquake Mode", indoors="Indoors", in_bed="In bed", wheelchair="Wheelchair",
    outdoors="Outdoors", drop="DROP", cover="COVER", hold="HOLD ON", saved_spots="YOUR SAVED SPOTS",
    app_title="SafeZone AR", tagline="Be ready before it shakes", works_offline="Works offline",
    quake_now="Earthquake Now", quake_now_sub="Drop, Cover, Hold On guidance in one tap",
    getting_started="Getting Started", progress="1/3", gs1="Scan a room",
    gs2="Answer the safety questions", gs3="Practice Drop, Cover, Hold On",
)

# Taken from life-triangle/Resources/Localizable.xcstrings (the shipping Turkish UI).
UI_TR = dict(
    cancel="İptal", walls="Duvarlar", windows="Pencereler", objects="Nesneler", finish_scan="Taramayı Bitir",
    living_room="Oturma Odası", safety_map="Güvenlik haritası", protection_spot="Bir korunma noktanız var",
    under_table="Sağlam masanın altı",
    verdict="Elleriniz ve dizleriniz üzerine çökün, masanın altına girin ve bir elinizle masanın ayağını tutun.",
    quake_test="Deprem Testi", simulate="Deprem Simüle Et",
    fixit="Önlem Planı", fixit_sub="Önce düşecek olanları sabitleyin", pct="%25",
    fixes_done="1 / 4 önlem tamamlandı", time_left="Yaklaşık 35 dakika kaldı", bedroom="Yatak Odası",
    now="Şimdi", plan_done="Plan tamamlandığında", severe="Çok Yüksek", low="Düşük",
    task1="Duvara sabitleyin", bookcase="Kitaplık", min15="15 dk", low_cost="Düşük maliyet",
    task2="Televizyonu kayışla sabitleyin", tv="Televizyon", min10="10 dk",
    task3="Ağır eşyaları alt raflara koyun",
    quake_mode="Deprem Modu", indoors="İç mekânda", in_bed="Yataktayken", wheelchair="Tekerlekli sandalye",
    outdoors="Dışarıda", drop="ÇÖK", cover="KAPAN", hold="TUTUN", saved_spots="KAYITLI NOKTALARINIZ",
    app_title="SafeZone AR", tagline="Sallanmadan önce hazır olun", works_offline="İnternetsiz çalışır",
    quake_now="Deprem Oluyor", quake_now_sub="Tek dokunuşla Çök, Kapan, Tutun rehberi",
    getting_started="Başlarken", progress="1/3", gs1="Bir oda tarayın",
    gs2="Güvenlik sorularını yanıtlayın", gs3="Çök, Kapan, Tutun tatbikatı yapın",
)

# --------------------------------------------------------------------------------------
# Languages. `m` holds the marketing text; headlines are lists of lines, each line a list
# of (text, O|B) parts. Terms follow each locale's App Store description.
# --------------------------------------------------------------------------------------
LOCALES: dict[str, dict] = {
    "en": dict(
        lang="English", asc="en-US, en-GB, en-AU", font=LATIN_FONT, latin=True, rtl=False, ui=UI_EN,
        rule="",
        m=dict(
            cap1="Scan a room, see where to take cover", cap2="and what could fall in an earthquake.",
            your_room="Your room", safety_view="Safety view",
            legend_p="Protection", legend_v="Verify first", legend_a="Avoid",
            intensity="Intensity VIII · Severe", before="Before", after="After",
            privacy_chip="No account. No tracking.",
            h02=[[("Shake Test", O)], [("your own room", B)]],
            h03=[[("Scan", O), ("Your", B)], [("Room", B)]],
            h04=[[("Where", O), ("to", B)], [("Take Cover", B)]],
            h05=[[("Fix", O), ("What", B)], [("Falls First", B)]],
            h06=[[("Earthquake", O), ("Mode", B)], [("Works Offline", B)]],
            h07=[[("Private", O), ("by", B)], [("Design", B)]],
            header=[[("Know where to", B), ("take cover", O)]],
            search=[[("Where", O), ("to take cover", B)]],
        ),
    ),
    "tr": dict(
        lang="Turkish", asc="tr", font=LATIN_FONT, latin=True, rtl=False, ui=UI_TR,
        rule="Keep every Turkish letter exactly as written, including ı, İ, ş, ğ, ç, ö and ü.",
        m=dict(
            cap1="Odanızı tarayın; nerede korunacağınızı", cap2="ve depremde neyin düşebileceğini görün.",
            your_room="Odanız", safety_view="Güvenlik görünümü",
            legend_p="Korunma", legend_v="Önce doğrulayın", legend_a="Kaçının",
            intensity="Şiddet VIII · Şiddetli", before="Önce", after="Sonra",
            privacy_chip="Hesap yok. Takip yok.",
            h02=[[("Sarsıntı Testi", O)], [("kendi odanızda", B)]],
            h03=[[("Odanızı", B)], [("Tarayın", O)]],
            h04=[[("Korunma", O), ("Noktanızı", B)], [("Bulun", B)]],
            h05=[[("Düşecekleri", B)], [("Önceden", B), ("Sabitleyin", O)]],
            h06=[[("Deprem", O), ("Modu", B)], [("İnternetsiz Çalışır", B)]],
            h07=[[("Gizlilik", O), ("Odaklı", B)], [("Tasarım", B)]],
            header=[[("Nerede", B), ("korunacağınızı", O), ("bilin", B)]],
            search=[[("Korunma noktanızı", O), ("bulun", B)]],
        ),
    ),
    "ja": dict(
        lang="Japanese", asc="ja", font="a clean modern Japanese sans-serif like Hiragino Sans",
        latin=False, rtl=False, ui=UI_EN,
        rule="Copy every kana and kanji exactly as written. Add no spaces, and no romaji; the coloured "
             "parts of a line join with no space between them.",
        m=dict(
            cap1="部屋をスキャンして、身を守る場所と", cap2="地震で落ちそうな物をチェック。",
            your_room="あなたの部屋", safety_view="安全ビュー",
            legend_p="身を守る場所", legend_v="要確認", legend_a="避ける",
            intensity="揺れの強さ VIII・非常に強い", before="対策前", after="対策後",
            privacy_chip="アカウント不要。トラッキングなし。",
            h02=[[("揺れテスト", O)], [("自分の部屋で", B)]],
            h03=[[("部屋を", B)], [("スキャン", O)]],
            h04=[[("身を守る場所", O), ("を", B)], [("見つける", B)]],
            h05=[[("倒れそうな物から", B)], [("先に", B), ("対策", O)]],
            h06=[[("地震モード", O), ("は", B)], [("オフラインで使える", B)]],
            h07=[[("プライバシー", O), ("を", B)], [("守る設計", B)]],
            header=[[("身を守る場所", O), ("を、先に知る", B)]],
            search=[[("身を守る場所", O), ("がわかる", B)]],
        ),
    ),
    "zh-Hant": dict(
        lang="Traditional Chinese (Taiwan)", asc="zh-Hant",
        font="a clean modern Traditional Chinese sans-serif like PingFang TC", latin=False, rtl=False, ui=UI_EN,
        rule="Use Traditional Chinese characters exactly as written, never Simplified. Add no spaces; the "
             "coloured parts of a line join with no space between them.",
        m=dict(
            cap1="掃描房間，看清地震時該在哪裡掩護，", cap2="以及哪些東西可能倒下或掉落。",
            your_room="你的房間", safety_view="安全檢視",
            legend_p="避難點", legend_v="需確認", legend_a="避開",
            intensity="搖晃強度 VIII・劇烈", before="改善前", after="改善後",
            privacy_chip="不需帳號，不追蹤。",
            h02=[[("搖晃測試", O)], [("就在你的房間", B)]],
            h03=[[("掃描", O)], [("你的房間", B)]],
            h04=[[("地震時", B)], [("該在哪裡", O), ("掩護", B)]],
            h05=[[("先", B), ("固定", O)], [("會倒下的家具", B)]],
            h06=[[("地震模式", O)], [("離線也能用", B)]],
            h07=[[("隱私", O)], [("優先設計", B)]],
            header=[[("先知道", B), ("該在哪裡掩護", O)]],
            search=[[("找到房間裡的", B), ("避難點", O)]],
        ),
    ),
    "ko": dict(
        lang="Korean", asc="ko", font="a clean modern Korean sans-serif like Apple SD Gothic Neo",
        latin=False, rtl=False, ui=UI_EN,
        rule="Copy every Hangul syllable exactly as written, with spaces only where they are written.",
        m=dict(
            cap1="방을 스캔하고 몸을 보호할 곳과", cap2="떨어질 수 있는 물건을 확인하세요.",
            your_room="내 방", safety_view="안전 보기",
            legend_p="대피 위치", legend_v="확인 필요", legend_a="피하기",
            intensity="진도 VIII · 매우 강함", before="개선 전", after="개선 후",
            privacy_chip="계정 없음. 추적 없음.",
            h02=[[("흔들림 테스트", O)], [("내 방에서 직접", B)]],
            h03=[[("내 방을", B)], [("스캔하세요", O)]],
            h04=[[("몸을 보호할", B)], [("대피 위치", O), ("찾기", B)]],
            h05=[[("넘어질 가구부터", B)], [("고정하세요", O)]],
            h06=[[("지진 모드", O)], [("오프라인에서도 작동", B)]],
            h07=[[("프라이버시", O), ("중심", B)], [("설계", B)]],
            header=[[("흔들리기 전에", B), ("대피 위치", O), ("확인", B)]],
            search=[[("내 방의", B), ("대피 위치", O)]],
        ),
    ),
    "es-MX": dict(
        lang="Mexican Spanish", asc="es-MX", font=LATIN_FONT, latin=True, rtl=False, ui=UI_EN,
        rule="Keep every accent exactly as written (á, é, í, ó, ú, ñ).",
        m=dict(
            cap1="Escanea un cuarto y ve dónde protegerte", cap2="y qué podría caerse en un sismo.",
            your_room="Tu cuarto", safety_view="Vista de seguridad",
            legend_p="Protección", legend_v="Por revisar", legend_a="Evitar",
            intensity="Intensidad VIII · Severa", before="Antes", after="Después",
            privacy_chip="Sin cuenta. Sin rastreo.",
            h02=[[("Simula un sismo", O)], [("en tu cuarto", B)]],
            h03=[[("Escanea", O), ("tu", B)], [("cuarto", B)]],
            h04=[[("Dónde", O)], [("protegerte", B)]],
            h05=[[("Asegura", O), ("primero", B)], [("lo que caería", B)]],
            h06=[[("Modo Sismo", O)], [("sin conexión", B)]],
            h07=[[("Privacidad", O)], [("desde el diseño", B)]],
            header=[[("Ten claro", B), ("dónde protegerte", O)]],
            search=[[("Dónde", O), ("protegerte", B)]],
        ),
    ),
    "fr-FR": dict(
        lang="French", asc="fr-FR", font=LATIN_FONT, latin=True, rtl=False,
        ui=UI_EN,
        rule="Keep every accent and apostrophe exactly as written (é, è, à, ç, ’).",
        m=dict(
            cap1="Scannez une pièce, voyez où vous abriter", cap2="et ce qui peut tomber en cas de séisme.",
            your_room="Votre pièce", safety_view="Vue sécurité",
            legend_p="Protection", legend_v="À vérifier", legend_a="À éviter",
            intensity="Intensité VIII · Très forte", before="Avant", after="Après",
            privacy_chip="Sans compte. Sans pistage.",
            h02=[[("Simulez un séisme", O)], [("dans votre pièce", B)]],
            h03=[[("Scannez", O), ("votre", B)], [("pièce", B)]],
            h04=[[("Où", O), ("vous", B)], [("abriter", B)]],
            h05=[[("Fixez", O), ("d’abord", B)], [("ce qui tombe", B)]],
            h06=[[("Mode Séisme", O)], [("même hors ligne", B)]],
            h07=[[("Confidentialité", O)], [("dès la conception", B)]],
            header=[[("Sachez", B), ("où vous abriter", O)]],
            search=[[("Où", O), ("vous abriter", B)]],
        ),
    ),
    "pt-BR": dict(
        lang="Brazilian Portuguese", asc="pt-BR", font=LATIN_FONT, latin=True,
        rtl=False, ui=UI_EN,
        rule="Keep every accent exactly as written (ã, õ, á, é, ê, ô, ç).",
        m=dict(
            cap1="Escaneie um cômodo, veja onde se proteger", cap2="e o que pode cair em um terremoto.",
            your_room="Seu cômodo", safety_view="Visão de segurança",
            legend_p="Proteção", legend_v="Verificar antes", legend_a="Evitar",
            intensity="Intensidade VIII · Severa", before="Antes", after="Depois",
            privacy_chip="Sem conta. Sem rastreamento.",
            h02=[[("Simule um terremoto", O)], [("no seu cômodo", B)]],
            h03=[[("Escaneie", O), ("seu", B)], [("cômodo", B)]],
            h04=[[("Onde", O), ("se", B)], [("proteger", B)]],
            h05=[[("Fixe", O), ("primeiro", B)], [("o que pode cair", B)]],
            h06=[[("Modo Terremoto", O)], [("funciona offline", B)]],
            h07=[[("Privacidade", O)], [("em primeiro lugar", B)]],
            header=[[("Saiba", B), ("onde se proteger", O)]],
            search=[[("Onde", O), ("se proteger", B)]],
        ),
    ),
    "it": dict(
        lang="Italian", asc="it", font=LATIN_FONT, latin=True, rtl=False, ui=UI_EN,
        rule="Keep every accent exactly as written (à, è, é, ì, ò, ù).",
        m=dict(
            cap1="Scansiona una stanza: scopri dove", cap2="ripararti e cosa può cadere in un sisma.",
            your_room="La tua stanza", safety_view="Vista sicurezza",
            legend_p="Riparo", legend_v="Da verificare", legend_a="Da evitare",
            intensity="Intensità VIII · Molto forte", before="Prima", after="Dopo",
            privacy_chip="Nessun account. Nessun tracciamento.",
            h02=[[("Test Scossa", O)], [("nella tua stanza", B)]],
            h03=[[("Scansiona", O), ("la tua", B)], [("stanza", B)]],
            h04=[[("Dove", O), ("trovare", B)], [("riparo", B)]],
            h05=[[("Fissa", O), ("prima", B)], [("ciò che cade", B)]],
            h06=[[("Modalità Terremoto", O)], [("funziona offline", B)]],
            h07=[[("Privacy", O), ("fin dalla", B)], [("progettazione", B)]],
            header=[[("Scopri", B), ("dove ripararti", O)]],
            search=[[("Dove", O), ("ripararti", B)]],
        ),
    ),
    "el": dict(
        lang="Greek", asc="el", font=LATIN_FONT + " (its Greek letters)", latin=False, rtl=False, ui=UI_EN,
        rule="Use real Greek letters with every accent (tonos) exactly as written; never swap in Latin "
             "look-alike letters.",
        m=dict(
            cap1="Σάρωσε ένα δωμάτιο, δες πού", cap2="θα προφυλαχτείς και τι μπορεί να πέσει.",
            your_room="Το δωμάτιό σου", safety_view="Προβολή ασφάλειας",
            legend_p="Προστασία", legend_v="Προς έλεγχο", legend_a="Προς αποφυγή",
            intensity="Ένταση VIII · Σφοδρή", before="Πριν", after="Μετά",
            privacy_chip="Χωρίς λογαριασμό. Χωρίς παρακολούθηση.",
            h02=[[("Δοκιμή Δόνησης", O)], [("στο δωμάτιό σου", B)]],
            h03=[[("Σάρωσε", O), ("το", B)], [("δωμάτιό σου", B)]],
            h04=[[("Πού", O), ("να", B)], [("προφυλαχτείς", B)]],
            h05=[[("Στερέωσε", O), ("πρώτα", B)], [("ό,τι πέφτει", B)]],
            h06=[[("Λειτουργία Σεισμού", O)], [("χωρίς σύνδεση", B)]],
            h07=[[("Απόρρητο", O)], [("εκ σχεδιασμού", B)]],
            header=[[("Μάθε", B), ("πού θα προφυλαχτείς", O)]],
            search=[[("Πού", O), ("να προφυλαχτείς", B)]],
        ),
    ),
    "id": dict(
        lang="Indonesian", asc="id", font=LATIN_FONT, latin=True, rtl=False, ui=UI_EN,
        rule="Spell every Indonesian word exactly as written.",
        m=dict(
            cap1="Pindai ruangan, lihat tempat berlindung", cap2="dan apa yang bisa jatuh saat gempa.",
            your_room="Ruangan Anda", safety_view="Tampilan keamanan",
            legend_p="Perlindungan", legend_v="Perlu ditinjau", legend_a="Hindari",
            intensity="Intensitas VIII · Sangat kuat", before="Sebelum", after="Sesudah",
            privacy_chip="Tanpa akun. Tanpa pelacakan.",
            h02=[[("Uji Guncangan", O)], [("di ruangan Anda", B)]],
            h03=[[("Pindai", O), ("Ruangan", B)], [("Anda", B)]],
            h04=[[("Di Mana", O), ("Harus", B)], [("Berlindung", B)]],
            h05=[[("Kencangkan", O), ("Dulu", B)], [("yang Bisa Jatuh", B)]],
            h06=[[("Mode Gempa", O)], [("Berfungsi Offline", B)]],
            h07=[[("Dirancang untuk", B)], [("Privasi", O)]],
            header=[[("Ketahui", B), ("tempat berlindung", O)]],
            search=[[("Di mana", O), ("harus berlindung", B)]],
        ),
    ),
    "th": dict(
        lang="Thai", asc="th", font="a clean modern Thai sans-serif like Noto Sans Thai", latin=False,
        rtl=False, ui=UI_EN,
        rule="Keep every Thai vowel and tone mark above and below the line exactly as written. Add no spaces "
             "inside a phrase; the coloured parts of a line join with no space between them.",
        m=dict(
            cap1="สแกนห้อง ดูว่าควรหลบตรงไหน", cap2="และอะไรอาจล้มหรือร่วงเมื่อแผ่นดินไหว",
            your_room="ห้องของคุณ", safety_view="มุมมองความปลอดภัย",
            legend_p="จุดหลบภัย", legend_v="ควรตรวจสอบ", legend_a="ควรหลีกเลี่ยง",
            intensity="ความรุนแรง VIII · รุนแรงมาก", before="ก่อน", after="หลัง",
            privacy_chip="ไม่ต้องมีบัญชี ไม่มีการติดตาม",
            h02=[[("ทดสอบการสั่นไหว", O)], [("ในห้องของคุณเอง", B)]],
            h03=[[("สแกน", O)], [("ห้องของคุณ", B)]],
            h04=[[("รู้ว่าควร", B)], [("หลบตรงไหน", O)]],
            h05=[[("ยึดให้แน่น", O)], [("ก่อนมันจะล้ม", B)]],
            h06=[[("โหมดแผ่นดินไหว", O)], [("ใช้ได้แม้ออฟไลน์", B)]],
            h07=[[("ความเป็นส่วนตัว", O)], [("มาก่อนเสมอ", B)]],
            header=[[("รู้ก่อนว่าจะ", B), ("หลบตรงไหน", O)]],
            search=[[("หาจุดหลบภัย", O), ("ในห้องของคุณ", B)]],
        ),
    ),
    "he": dict(
        lang="Hebrew", asc="he", font="a clean modern Hebrew sans-serif like SF Hebrew", latin=False,
        rtl=True, ui=UI_EN,
        rule="Hebrew reads right to left: set each line right to left with the letters exactly as written, "
             "and \"then\" means the next part to the left. Do not mirror the phone, any Latin text or the "
             "numbers.",
        m=dict(
            cap1="סרקו חדר וגלו איפה לתפוס מחסה", cap2="ומה עלול ליפול ברעידת אדמה.",
            your_room="החדר שלכם", safety_view="תצוגת בטיחות",
            legend_p="מחסה", legend_v="דורש בדיקה", legend_a="להימנע",
            intensity="עוצמה VIII · חזקה מאוד", before="לפני", after="אחרי",
            privacy_chip="בלי חשבון. בלי מעקב.",
            h02=[[("מבחן רעידה", O)], [("בחדר שלכם", B)]],
            h03=[[("סרקו", O), ("את", B)], [("החדר", B)]],
            h04=[[("איפה", O), ("לתפוס", B)], [("מחסה", B)]],
            h05=[[("קבעו", O), ("קודם", B)], [("מה שעלול ליפול", B)]],
            h06=[[("מצב רעידת אדמה", O)], [("עובד גם בלי אינטרנט", B)]],
            h07=[[("פרטיות", O)], [("מובנית", B)]],
            header=[[("דעו מראש", B), ("איפה לתפוס מחסה", O)]],
            search=[[("איפה", O), ("לתפוס מחסה", B)]],
        ),
    ),
    "ar-SA": dict(
        lang="Arabic", asc="ar-SA", font="a clean modern Arabic sans-serif like IBM Plex Sans Arabic",
        latin=False, rtl=True, ui=UI_EN,
        rule="Arabic reads right to left: set each line right to left with the letters properly joined, "
             "exactly as written, including the marks shown, and \"then\" means the next part to the left. "
             "Do not mirror the phone, any Latin text or the numbers.",
        m=dict(
            cap1="امسح غرفتك واعرف أين تحتمي", cap2="وما الذي قد يسقط عند وقوع زلزال.",
            your_room="غرفتك", safety_view="عرض الأمان",
            legend_p="مكان احتماء", legend_v="تحقّق أولًا", legend_a="تجنّبه",
            intensity="الشدة VIII · شديدة جدًا", before="قبل", after="بعد",
            privacy_chip="بلا حساب. بلا تتبّع.",
            h02=[[("اختبار الاهتزاز", O)], [("في غرفتك أنت", B)]],
            h03=[[("امسح", O)], [("غرفتك", B)]],
            h04=[[("أين", O), ("تحتمي", B)], [("عند الزلزال", B)]],
            h05=[[("ثبّت", O), ("أولًا", B)], [("ما قد يسقط", B)]],
            h06=[[("وضع الزلزال", O)], [("يعمل دون إنترنت", B)]],
            h07=[[("الخصوصية", O)], [("في صميم التصميم", B)]],
            header=[[("اعرف", B), ("أين تحتمي", O)]],
            search=[[("أين", O), ("تحتمي في غرفتك", B)]],
        ),
    ),
    "ro": dict(
        lang="Romanian", asc="ro", font=LATIN_FONT, latin=True, rtl=False, ui=UI_EN,
        rule="Keep every Romanian letter exactly as written: ș and ț with a comma below (not a cedilla), and "
             "ă, â, î.",
        m=dict(
            cap1="Scanează o cameră și vezi unde", cap2="să te adăpostești și ce poate cădea.",
            your_room="Camera ta", safety_view="Vizualizare siguranță",
            legend_p="Protecție", legend_v="De verificat", legend_a="De evitat",
            intensity="Intensitate VIII · Severă", before="Înainte", after="După",
            privacy_chip="Fără cont. Fără urmărire.",
            h02=[[("Test Seismic", O)], [("în propria cameră", B)]],
            h03=[[("Scanează-ți", O)], [("camera", B)]],
            h04=[[("Unde", O), ("să te", B)], [("adăpostești", B)]],
            h05=[[("Fixează", O), ("întâi", B)], [("ce poate cădea", B)]],
            h06=[[("Modul Cutremur", O)], [("merge și offline", B)]],
            h07=[[("Confidențialitate", O)], [("pe primul loc", B)]],
            header=[[("Află", B), ("unde să te adăpostești", O)]],
            search=[[("Unde", O), ("să te adăpostești", B)]],
        ),
    ),
    "hr": dict(
        lang="Croatian", asc="hr", font=LATIN_FONT, latin=True, rtl=False, ui=UI_EN,
        rule="Keep every Croatian letter exactly as written, including č, ć, š, ž and đ.",
        m=dict(
            cap1="Skeniraj sobu, vidi gdje se skloniti", cap2="i što bi moglo pasti u potresu.",
            your_room="Tvoja soba", safety_view="Sigurnosni prikaz",
            legend_p="Zaštita", legend_v="Za provjeru", legend_a="Izbjegavaj",
            intensity="Intenzitet VIII · Vrlo jak", before="Prije", after="Poslije",
            privacy_chip="Bez računa. Bez praćenja.",
            h02=[[("Test tresenja", O)], [("u tvojoj sobi", B)]],
            h03=[[("Skeniraj", O), ("svoju", B)], [("sobu", B)]],
            h04=[[("Gdje", O), ("se", B)], [("skloniti", B)]],
            h05=[[("Učvrsti", O), ("prvo", B)], [("ono što pada", B)]],
            h06=[[("Način rada Potres", O)], [("i bez interneta", B)]],
            h07=[[("Privatnost", O)], [("na prvom mjestu", B)]],
            header=[[("Znaj", B), ("gdje se skloniti", O)]],
            search=[[("Gdje", O), ("se skloniti", B)]],
        ),
    ),
}

# --------------------------------------------------------------------------------------
# Shared blocks (word for word the English set)
# --------------------------------------------------------------------------------------
CANVAS = ("Tall portrait App Store screenshot, 1179 x 2556 px. Background: plain pure white (#FFFFFF), "
          "edge to edge, no texture, no gradient.")


def phone(status_white: bool = False) -> str:
    status = "Status bar in white" if status_white else "Status bar"
    return ("Phone: a modern iPhone with a thin black bezel, a dark graphite frame and a Dynamic Island, seen "
            "perfectly straight-on, with no tilt, no perspective, and no reflection or glare on the screen. It is "
            "centred and about 80% of the canvas width. Its top edge is at about 22% of the canvas height, and its "
            "lower part runs off the bottom edge of the canvas. Around the phone's outline, a very soft, wide, "
            "faint orange (#ED6B2B at about 15%) halo, like a coloured shadow, with no rays and no sparkle. "
            f"{status}: \"9:41\", full signal, full battery.")


def parts(line: list[tuple[str, str]], seen: set[str]) -> str:
    out = []
    for text, style in line:
        if style == O:
            out.append(f"\"{text}\" in heavy weight safety orange" + ("" if O in seen else " (#ED6B2B)"))
        else:
            out.append(f"\"{text}\" in regular weight near-black" + ("" if B in seen else " (#141414)"))
        seen.add(style)
    return ", then ".join(out)


def headline_text(lines) -> str:
    seen: set[str] = set()
    if len(lines) == 1:
        return "one line: " + parts(lines[0], seen) + "."
    body = " ".join(f"Line {i}: {parts(line, seen)}." for i, line in enumerate(lines, 1))
    return f"two lines of equal size. {body}"


def screenshot_headline(c, lines) -> str:
    return (f"Headline, centred near the top in {c['font']}, {headline_text(lines)} Cap height about 4.5% of the "
            "canvas height. Top margin about 6% of the canvas height. Spell everything exactly as written.")


def language(c, items: str, *, ui_scope: str | None, shrink: str | None) -> str:
    """The one paragraph that differs between languages. Empty for English."""
    if c is LOCALES["en"]:
        return ""
    s = [f"Language: {items} {c['lang']}, exactly as quoted. {c['rule']}"]
    if shrink:
        s.append(shrink)
    if ui_scope:
        if c["ui"] is UI_TR:
            s.append(f"The text {ui_scope} is Turkish too, exactly as quoted, because the app's interface is "
                     "in Turkish.")
        else:
            s.append(f"All text {ui_scope} stays in English, exactly as quoted, and is not translated: it is "
                     "the app's real interface.")
    return " ".join(s) + "\n\n"


SHRINK_2 = ("If a headline line is too long, make both lines smaller by the same amount so the longest line "
            "fits within 86% of the canvas width; never break a word.")
SHRINK_1 = ("If the headline is too long, make it smaller so it fits within the safe area described above; never "
            "break a word.")

# --------------------------------------------------------------------------------------
# Screenshots 01–07
# --------------------------------------------------------------------------------------


def s01(c) -> str:
    m, rtl = c["m"], c["rtl"]
    plain, overlay = ("right", "left") if rtl else ("left", "right")
    first, last = ("right", "left") if rtl else ("left", "right")
    cap_font = "" if c["latin"] else f", set in {c['font']}"
    return f"""{CANVAS}

Headline, centred near the top in {LATIN_FONT}, one line: "SafeZone" in heavy weight safety orange (#ED6B2B), followed by "AR" in heavy weight near-black (#141414). Cap height about 5% of the canvas height. Top margin about 6% of the canvas height. Under it, a two-line caption in medium weight near-black{cap_font}, about a third of the headline's size, centred: "{m['cap1']}" and "{m['cap2']}" Spell everything exactly as written.

Below the caption, from about 22% of the canvas height down to about 80%, a full-width photograph that fades softly into the white background along its top edge. It shows an ordinary, tidy, lived-in living room in soft daylight, shot at standing eye height with a phone's main camera: a grey fabric sofa on the left, a sturdy rectangular oak dining table with four chairs in the middle, a tall, narrow wooden bookcase full of books against the right wall, and a window with a plain curtain at the back. Natural colours, a little everyday clutter, no dramatic lighting, no LED strips, not a showroom.

A thin vertical white line splits the photo exactly down the middle, with a small round white handle at its centre carrying a left-right arrow icon. The {plain} half is the plain photo. The {overlay} half is the same photo with the app's safety view drawn on top, flat and translucent, like an AR layer:
- the floor under the dining table is filled with translucent green (#058759 at 40%) with a thin solid green edge, and above the table floats a solid green circle with a thin white ring and a white "1";
- the bookcase is wrapped in a translucent red (#C7261F at 30%) box with a thin red edge, with a small red circle badge holding a white bookshelf icon above it;
- the bottom of the window frame is traced with a thin cyan (#2BC4E8) line.
At the top of each half, a small rounded label pill: on the {plain}, dark grey (#3A3A3C) with white text "{m['your_room']}"; on the {overlay}, safety orange (#ED6B2B) with white text "{m['safety_view']}".

Along the bottom of the canvas, overlapping the lower edge of the photo, three rounded-square thumbnail cards side by side. Each has a thick white border and a soft, short shadow, and each is a close crop of the same room. Each has a small white pill label at its bottom with a coloured dot and near-black text:
- {first} card: the oak dining table with its green floor patch, label "{m['legend_p']}" with a green dot;
- middle card: a low wooden side cabinet with an amber (#B36B00 at 35%) floor patch, label "{m['legend_v']}" with an amber dot;
- {last} card: the tall bookcase in its red box, label "{m['legend_a']}" with a red dot.

{language(c, "the caption, the two photo labels and the three card labels are", ui_scope=None, shrink="Keep each caption line on one line, smaller if needed. Do not translate \"SafeZone AR\".")}Only the words in quotes appear in the image. Leave out: phones, hands, people, cracks, rubble, collapsing walls, sparkles, glow, lens flare, confetti, 3D emoji, logos, watermarks, App Store badges, misspelled or invented words."""


def s02(c) -> str:
    m = c["m"]
    inset, chip = ("upper left", "Lower right") if c["rtl"] else ("upper right", "Lower left")
    return f"""{CANVAS}

{screenshot_headline(c, m['h02'])}

The lower 75% of the canvas is filled by a large 3D model of a bedroom, as the app draws it: a cut-away dollhouse view from above at a 45-degree angle, softly modelled, matte, simplified, on a square light-oak floor (#E9D3B0), with translucent off-white walls. The top of the model fades softly into the white background. The room holds a double bed with a white duvet, a chest of drawers with a small TV on it, and a wardrobe. Beside the bed, a tall, narrow oak bookcase, tinted soft red (#C7261F at 35%), is caught mid-fall, tipped about 20 degrees toward the bed, with two or three books sliding off. A very light motion blur appears on the moving pieces only.

In the {inset}, overlapping the top of the model, a rounded-square inset card with a thick white border and a soft, short shadow. It holds an ordinary daylight phone photo of the same real bedroom: the bed, the bookcase beside it, the chest of drawers with the TV. A small dark grey (#3A3A3C) pill with white text "{m['your_room']}" sits on its top edge. A smooth, hand-drawn-looking white arrow with a soft shadow curves from the inset card down into the 3D model.

{chip}, a small white rounded chip with a soft shadow, near-black bold text "{m['intensity']}", and a small red seismograph icon before it.

{language(c, "the headline, the photo label and the chip are", ui_scope=None, shrink=SHRINK_2)}Only the words in quotes appear in the image. Leave out: phones, hands, people, cracks in the walls, rubble, dust clouds, fire, shake lines, sparkles, glow, confetti, logos, watermarks, App Store badges, misspelled or invented words."""


def s03(c) -> str:
    u = c["ui"]
    return f"""{CANVAS}

{screenshot_headline(c, c['m']['h03'])}

{phone()}

On the screen: a live camera view of an ordinary, tidy, lived-in living room in soft daylight, from standing eye height: a grey fabric sofa, a low wooden coffee table, a tall wooden bookcase with books, and a window with a plain curtain. Natural colours, nothing staged. Drawn over the camera image, Apple RoomPlan style: crisp, thin white lines trace where the walls meet the floor and the ceiling, and clean white 3D outline boxes hug the sofa, the coffee table and the bookcase.

App interface over the camera view:
- Top left, a frosted dark capsule button with white text "{u['cancel']}".
- Near the top, a frosted dark rounded panel with three counters side by side, each a white number over a small white label: "4" over "{u['walls']}", "1" over "{u['windows']}", "6" over "{u['objects']}".
- At the bottom, a wide white capsule button with near-black text "{u['finish_scan']}".

{language(c, "the headline is", ui_scope="on the phone screen", shrink=SHRINK_2)}Only the words in quotes appear in the image. Leave out: hands holding the phone, a second phone, people, glowing scan beams, laser grids, point clouds, sparkles, lens flare, confetti, logos, watermarks, App Store badges, misspelled or invented words."""


def s04(c) -> str:
    u = c["ui"]
    return f"""{CANVAS}

{screenshot_headline(c, c['m']['h04'])}

{phone()}

On the screen, a flat, light iOS interface on a warm off-white background (#F4F2EE), with white cards with large rounded corners and near-black text (#141414) in SF Pro:
- Top bar: a round white back-chevron button on the left, a round white "•••" button on the right, and centred between them the title "{u['living_room']}" with the grey subtitle "{u['safety_map']}".
- A card whose top half is tinted pale mint green, fading to white. In it: a pale green capsule with a small green shield-check icon and green text "{u['protection_spot']}"; then a solid green (#058759) circle with a white "1" beside the large bold text "{u['under_table']}"; then a rounded light-grey tile with a simple flat pictogram of a blue figure on hands and knees under a brown table, next to grey text "{u['verdict']}"
- Below it, a white card with a red circle holding a white seismograph icon and the bold text "{u['quake_test']}", a thin red seismograph line, flat on the left and spiking on the right, and a wide deep-red (#B3221C) capsule button with a white play icon and white text "{u['simulate']}".

Breakout: the green protection-spot card is shown enlarged, floating in front of the phone at its own height and reaching a little past both sides of the phone, with a soft drop shadow. The content is the same as on screen.

{language(c, "the headline is", ui_scope="on the phone screen and on the enlarged card", shrink=SHRINK_2)}Only the words in quotes appear in the image. Leave out: people other than the small pictogram figure, hands, cracks, rubble, sparkles, glow, confetti, extra cards, logos, watermarks, App Store badges, misspelled or invented words."""


def s05(c) -> str:
    u, m = c["ui"], c["m"]
    return f"""{CANVAS}

{screenshot_headline(c, m['h05'])}

{phone()}

On the screen, a flat, light iOS interface on a warm off-white background (#F4F2EE), with white cards with large rounded corners and near-black text (#141414) in SF Pro:
- Centred title "{u['fixit']}" with the grey subtitle "{u['fixit_sub']}".
- A white card with a green (#058759) progress ring a quarter full, "{u['pct']}" in its centre, next to the bold text "{u['fixes_done']}" and the grey text "{u['time_left']}".
- A small grey section label "{u['bedroom']}".
- A white card with two small columns joined by a grey right-arrow. Left: grey "{u['now']}" over a pale red capsule badge with a red icon and red text "{u['severe']}". Right: grey "{u['plan_done']}" over a pale green capsule badge with a green icon and green text "{u['low']}".
- Three white rounded task rows, each with a circle checkbox on the left:
  1. empty circle, bold "{u['task1']}", grey bookshelf icon with grey "{u['bookcase']}", then two small grey chips "{u['min15']}" and "{u['low_cost']}";
  2. empty circle, bold "{u['task2']}", grey TV icon with grey "{u['tv']}", then chips "{u['min10']}" and "{u['low_cost']}";
  3. filled green check circle, struck-through grey "{u['task3']}", grey bookshelf icon with grey "{u['bookcase']}".

Breakout: the "{u['now']} → {u['plan_done']}" card is shown enlarged, floating in front of the phone at its own height and reaching a little past both sides of the phone, with a soft drop shadow. A small dark grey (#3A3A3C) pill "{m['before']}" sits over its left half, and a small orange (#ED6B2B) pill "{m['after']}" over its right half, both with white text.

{language(c, "the headline and the two pills are", ui_scope="on the phone screen and on the enlarged card", shrink=SHRINK_2)}Only the words in quotes appear in the image. Leave out: people, hands, tools, drills, screws, cracks, rubble, sparkles, glow, confetti, extra rows, logos, watermarks, App Store badges, misspelled or invented words."""


def s06(c) -> str:
    u = c["ui"]
    return f"""{CANVAS}

{screenshot_headline(c, c['m']['h06'])}

{phone(status_white=True)}

On the screen, the app's Earthquake Mode: a pure black, high-contrast interface.
- Top: a round outlined white "×" button on the left, the white semibold title "{u['quake_mode']}" in the centre, and a round outlined white flashlight button on the right.
- A row of capsule chips: "{u['indoors']}" selected as a white capsule with black text, then "{u['in_bed']}", "{u['wheelchair']}", "{u['outdoors']}" as dark grey capsules with white text.
- Three large stacked rows, each with a simple flat pictogram on the left and a huge, heavy white word on the right:
  1. A person dropping to hands and knees: "{u['drop']}".
  2. The person crawling under a sturdy table: "{u['cover']}".
  3. The person under the table holding one table leg, the other arm over the head and neck: "{u['hold']}".
  The pictograms follow the plain, friendly style of official earthquake-drill posters: a light-blue (#D6E3F5) figure and a warm brown (#B5651D) table, flat shapes, no outlines, no faces.
- Near the bottom, a dark grey rounded card with a small grey all-caps label "{u['saved_spots']}", a small green dot, the white bold text "{u['under_table']}" and the grey text "{u['living_room']}".

{language(c, "the headline is", ui_scope="on the phone screen", shrink=SHRINK_2)}Only the words in quotes appear in the image. Leave out: red flashing, sirens, alarm icons, cracks, rubble, collapsing buildings, people in panic, sparkles, glow, confetti, logos, watermarks, App Store badges, misspelled or invented words."""


def s07(c) -> str:
    u, m = c["ui"], c["m"]
    return f"""{CANVAS}

{screenshot_headline(c, m['h07'])}

{phone()}

On the screen, the app's home screen on a warm off-white background (#F4F2EE), near-black text (#141414) in SF Pro:
- Top: a round white "?" button on the left, a round white gear button on the right, and centred the title "{u['app_title']}" with the grey subtitle "{u['tagline']}".
- A large card with a deep red gradient (#D93A2B to #A3171A) and big rounded corners. Top left, a white warning-triangle icon in a soft circle. Top right, a translucent white capsule "{u['works_offline']}". Across the middle, a thin white seismograph line, flat on the left and spiking on the right. Bottom left, the bold white title "{u['quake_now']}" and the white text "{u['quake_now_sub']}". Bottom right, a white circle with a red diagonal arrow.
- A white card titled "{u['getting_started']}" with an orange progress ring showing "{u['progress']}" and three grey rounded rows: a black check circle with struck-through "{u['gs1']}"; a "2" circle with "{u['gs2']}"; a "3" circle with "{u['gs3']}".
- At the bottom of the visible screen, a floating frosted-glass dock with five icons: a house in a black circle, stacked layers, a large orange (#ED6B2B) circle with a white scan-frame icon in the centre, an open book, and a checklist.

Breakout: a small white rounded chip floating over the phone's upper right edge, with a soft drop shadow, a small grey iPhone icon and near-black text "{m['privacy_chip']}"

{language(c, "the headline and the floating chip are", ui_scope="on the phone screen", shrink=SHRINK_2)}Only the words in quotes appear in the image. Leave out: padlocks, shields, lock icons, sparkles, glow, confetti, people, hands, logos, watermarks, App Store badges, misspelled or invented words."""


# --------------------------------------------------------------------------------------
# New App Store placements (iOS 27): product page header, search results, universal
# Safe areas from Apple's "Creative assets specifications" page.
# --------------------------------------------------------------------------------------

AR_LAYER = """- the floor under the dining table is filled with translucent green (#058759 at 40%) with a thin solid green edge, and above the table floats a solid green circle with a thin white ring and a white "1";
- the bookcase is wrapped in a translucent red (#C7261F at 30%) box with a thin red edge;
- the bottom of the window frame is traced with a thin cyan (#2BC4E8) line."""

ROOM = ("an ordinary, tidy, lived-in living room in soft morning daylight, natural colours, a little everyday "
        "clutter, no dramatic lighting, not a showroom. The back wall is plain warm off-white (#F4F2EE). From left "
        "to right: a window with a plain linen curtain, a grey fabric sofa, a sturdy rectangular oak dining table "
        "with four chairs, a tall, narrow wooden bookcase full of books, and a floor lamp with a plant at the far "
        "right")

LEAVE_OUT_WIDE = ("Leave out: phones, hands, people, cracks, rubble, collapsing walls, warning signs, sirens, "
                  "sparkles, glow, lens flare, confetti, 3D emoji, logos, watermarks, prices, website addresses, "
                  "App Store badges, misspelled or invented words.")


def header(c) -> str:
    return f"""Wide App Store product page header image, 3840 x 1646 px, 21:9 landscape. One photograph fills the whole image, edge to edge, with no border, no frame and no device.

The photograph: {ROOM}. It is shot straight-on from standing eye height with a phone's wide camera, with a level horizon, and the dining table is in the exact centre of the image. A light, low-pile rug lies under the table.

Drawn over the photo, flat and translucent like an AR layer, as the app draws its safety view:
{AR_LAYER}

Headline on the plain wall above the table, centred, in {c['font']}, {headline_text(c['m']['header'])} Cap height about 5.5% of the image height. Spell everything exactly as written.

Safe area (important: the App Store crops this image differently on each device): the headline, the dining table, its green floor patch and the "1" badge all fit inside a centred box from 29% to 71% of the width and from 30% to 70% of the height, with the headline in the top part of that box and the table below it. Everything outside the box is background only (walls, window, sofa, bookcase, lamp and floor), with nothing that has to be seen.

{language(c, "the headline is", ui_scope=None, shrink=SHRINK_1)}Only the words in quotes appear in the image. {LEAVE_OUT_WIDE}"""


def search(c) -> str:
    u = c["ui"]
    side = "left" if c["rtl"] else "right"
    return f"""Landscape App Store search result image, 3840 x 2560 px, 3:2. Background: plain pure white (#FFFFFF), edge to edge, no texture.

Headline, centred, with its top at about 31% of the image height, in {c['font']}, {headline_text(c['m']['search'])} Cap height about 5.5% of the image height. Spell everything exactly as written.

Below the headline, from about 42% of the image height down to the bottom edge, a full-width photograph that fades softly into the white background along its top edge. It shows {ROOM}. It is shot straight-on at standing eye height with a phone's main camera. The dining table is in the horizontal centre, and the table, its green patch and its badge sit between 45% and 68% of the image height.

Drawn over the photo, flat and translucent like an AR layer:
{AR_LAYER}

Breakout: floating in front of the photo, just to the {side} of the table and overlapping its edge, the app's protection-spot card, large enough to read at a glance. It is a white card with large rounded corners and a soft drop shadow, its top half tinted pale mint green fading to white. In it, a pale green capsule with a small green shield-check icon and green text "{u['protection_spot']}", then a solid green (#058759) circle with a white "1" beside the large bold near-black text "{u['under_table']}". Nothing else is on the card.

Safe area (important: the App Store crops this image differently on each device): the headline, the dining table with its green patch and "1" badge, and the protection-spot card all fit inside a centred box from 22% to 78% of the width and from 30% to 70% of the height. Outside the box there is only white space and room background, with nothing that has to be seen.

{language(c, "the headline is", ui_scope="on the protection-spot card", shrink=SHRINK_1)}Only the words in quotes appear in the image. Leave out: phones, hands, people, cracks, rubble, warning signs, sirens, sparkles, glow, confetti, extra cards, logos, watermarks, prices, website addresses, App Store badges, misspelled or invented words."""


def universal() -> str:
    return f"""Wide App Store image, 5244 x 2950 px, 16:9 landscape, used for both the product page header and search results. One photograph fills the whole image, edge to edge, with no text, no border, no frame and no device.

The photograph: {ROOM}. It is shot from slightly above standing eye height, looking a little down, so the floor fills the lower half of the image. The dining table is in the horizontal centre. A light, low-pile rug lies in the foreground.

Drawn over the photo, flat and translucent like an AR layer, as the app draws its safety view:
{AR_LAYER}

Safe area (important: this one image is cropped to a wide strip for the product page and to 3:2 for search results): the dining table, its green floor patch and the "1" badge sit inside a centred box from 37% to 63% of the width and from 23% to 55% of the height, which is above the middle of the image. Everything outside the box is background only. The lower 45% of the image is calm floor and rug.

The only text in the image is the "1" on the badge. Leave out: words, headlines, captions, phones, hands, people, cracks, rubble, collapsing walls, warning signs, sirens, sparkles, glow, lens flare, confetti, 3D emoji, logos, watermarks, prices, website addresses, App Store badges."""


# --------------------------------------------------------------------------------------
# Markdown output
# --------------------------------------------------------------------------------------
SCREENS = [
    ("01", "Hero (no phone)", s01, None),
    ("02", "Full-bleed (no phone)", s02, "h02"),
    ("03", "Phone", s03, "h03"),
    ("04", "Phone", s04, "h04"),
    ("05", "Phone", s05, "h05"),
    ("06", "Phone", s06, "h06"),
    ("07 (optional)", "Phone", s07, "h07"),
]
EN_TITLES = {"h02": "Shake Test your own room", "h03": "Scan Your Room", "h04": "Where to Take Cover",
             "h05": "Fix What Falls First", "h06": "Earthquake Mode Works Offline", "h07": "Private by Design"}


def joined(lines, nospace: bool) -> str:
    sep = "" if nospace else " "
    return " / ".join(sep.join(t for t, _ in line) for line in lines)


def nospace(code: str) -> bool:
    return code in ("ja", "zh-Hant", "th")


def block(text: str) -> str:
    return f"```\n{text}\n```\n"


def render(code: str) -> str:
    c = LOCALES[code]
    m = c["m"]
    ns = nospace(code)
    ui_line = ("Turkish (the app's interface is in Turkish)" if c["ui"] is UI_TR else
               "English (the app's interface is English and Turkish only)")
    if code == "en":
        ui_line = "English"
    out = [f"# SafeZone AR store art prompts: {c['lang']} (`{code}`)\n",
           "Generated by `build_prompts.py`. Edit that file, not this one.\n",
           f"- **App Store Connect localizations:** {c['asc']}",
           f"- **Text drawn in the art:** {c['lang']}",
           f"- **Text on the phone screens:** {ui_line}",
           "- **Sizes:** screenshots 1179 × 2556 · header 3840 × 1646 · search results 3840 × 2560 "
           "(or 1920 × 1280) · universal 5244 × 2950 PNG",
           "- Generator settings, the resize script and the checks before uploading are in "
           "[README.md](README.md).\n"]
    if "not in App Store Connect" in c["asc"]:
        out.append(f"> **Before uploading:** the listing has no `{code}` localization yet. Add it in App Store "
                   "Connect, with its own name, subtitle, keywords and description, or these images have "
                   "nowhere to go.\n")
    out.append("## Screenshots (1179 × 2556)\n")
    for num, kind, fn, key in SCREENS:
        if key is None:
            title = f"SafeZone AR · {m['cap1']} {m['cap2']}"
        else:
            title = joined(m[key], ns)
            if code != "en":
                title += f" ({EN_TITLES[key]})"
        out.append(f"### {num}. {kind}: {title}\n")
        out.append(block(fn(c)))
    out.append("## Product page header (3840 × 1646, 21:9)\n")
    out.append(f"Headline: **{joined(m['header'], ns)}**. To make a text-free header, delete the "
               "headline paragraph and the Language paragraph.\n")
    out.append(block(header(c)))
    out.append("## Search results (3840 × 2560, 3:2)\n")
    out.append(f"Headline: **{joined(m['search'], ns)}**\n")
    out.append(block(search(c)))
    out.append("## Optional: one universal image for both placements (5244 × 2950, 16:9, PNG only)\n")
    out.append("It has no text, so the same image works in every language. Upload it to both slots and "
               "select \"Use header asset in search results\".\n")
    out.append(block(universal()))
    return "\n".join(out)


# --------------------------------------------------------------------------------------
# Checks
# --------------------------------------------------------------------------------------

def check_english() -> list[str]:
    """The generated English screenshot prompts must equal the hand-written English set."""
    blocks = re.findall(r"```\n(.*?)\n```", EN_DOC.read_text(encoding="utf-8"), flags=re.S)
    prompts = [b for b in blocks if b.startswith("Tall portrait App Store screenshot")]
    ours = [fn(LOCALES["en"]) for _, _, fn, _ in SCREENS]
    errors = []
    if len(prompts) != len(ours):
        errors.append(f"English doc has {len(prompts)} screenshot prompts, generator has {len(ours)}")
    for i, (a, b) in enumerate(zip(prompts, ours), 1):
        if a != b:
            pos = next((k for k, (x, y) in enumerate(zip(a, b)) if x != y), min(len(a), len(b)))
            errors.append(f"English prompt {i:02d} differs at char {pos}: doc …{a[max(0, pos - 40):pos + 40]!r} "
                          f"vs generated …{b[max(0, pos - 40):pos + 40]!r}")
    return errors


def check_locales() -> tuple[list[str], list[str]]:
    errors, warnings = [], []
    keys = set(LOCALES["en"]["m"])
    for code, c in LOCALES.items():
        m = c["m"]
        if set(m) != keys:
            errors.append(f"{code}: marketing keys differ: {sorted(set(m) ^ keys)}")
        if set(c["ui"]) != set(UI_EN):
            errors.append(f"{code}: UI keys differ")
        # Rough capacity of one headline line at the prompt's cap height, in Latin characters:
        # portrait screenshots (86% of 1179 px), header safe box (42% of 3840), search safe box (56%).
        capacity = {"header": 23, "search": 19}
        for k, v in m.items():
            lines = v if isinstance(v, list) else [[(v, B)]]
            for line in lines:
                for t, _ in line:
                    if not t.strip() or '"' in t:
                        errors.append(f"{code}.{k}: empty part or straight double quote in {t!r}")
            if isinstance(v, list):
                if not any(s == O for line in v for _, s in line):
                    errors.append(f"{code}.{k}: headline has no orange part")
                longest = max(len(("" if nospace(code) else " ").join(t for t, _ in line)) for line in v)
                wide = 1.9 if code in ("ja", "zh-Hant", "ko") else 1.0  # full-width glyphs
                if longest * wide > capacity.get(k, 17):
                    warnings.append(f"{code}.{k}: longest line is {longest} chars; the prompt tells the "
                                    "generator to shrink it")
        for k in ("cap1", "cap2"):
            n = len(m[k]) * (1.9 if code in ("ja", "zh-Hant", "ko") else 1.0)
            if n > 44:
                warnings.append(f"{code}.{k}: caption line is {len(m[k])} chars")
    return errors, warnings


def main() -> int:
    errors = check_english()
    loc_errors, warnings = check_locales()
    errors += loc_errors
    for w in warnings:
        print("warning:", w)
    if errors:
        for e in errors:
            print("ERROR:", e)
        return 1
    for code in LOCALES:
        (HERE / f"{code}.md").write_text(render(code), encoding="utf-8")
    print(f"English matches {EN_DOC.name} word for word. Wrote {len(LOCALES)} files: "
          + ", ".join(f"{c}.md" for c in LOCALES))
    return 0


if __name__ == "__main__":
    sys.exit(main())
