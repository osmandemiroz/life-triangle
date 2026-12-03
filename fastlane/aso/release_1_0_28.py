"""Store text for version 1.0.28 (new app icon).

The only change in the 1.0.28 binary is the app icon: build 5 (1.0.27) already shipped every string
and feature. So What's New says exactly that, then repeats the 1.0.27 line about what never needs a
purchase (already reviewed in every language). Promotional Text (max 170 characters) goes back to the
core promise, built from each description's own tagline and simulator wording.

Description, keywords, name and subtitle are unchanged.
Run: python3 fastlane/aso/release_1_0_28.py
"""

from pathlib import Path

from release_1_0_27 import APP_LANG, NOTES as NOTES_1_0_27, text_key

ROOT = Path(__file__).resolve().parent.parent.parent
METADATA = ROOT / "fastlane" / "metadata"

ICON_LINE = {
    "en": "New app icon: a cozy room with the safe spot marked under a sturdy table, the kind of spot SafeZone AR helps you find at home.",
    "tr": "Yeni uygulama simgesi: sağlam bir masanın altında korunma noktası işaretlenmiş sıcak bir oda; tıpkı SafeZone AR'ın evinizde bulmanıza yardım ettiği noktalar gibi.",
    "es-MX": "Nuevo ícono de la app: un cuarto acogedor con el punto de protección marcado bajo una mesa firme, como los que SafeZone AR te ayuda a encontrar en casa.",
    "fr-FR": "Nouvelle icône : une pièce accueillante avec le point de protection marqué sous une table solide, comme ceux que SafeZone AR vous aide à trouver chez vous.",
    "ja": "新しいアプリアイコン：頑丈なテーブルの下に身を守る場所が示された、くつろげる部屋。SafeZone ARがあなたの家で見つける場所と同じです。",
    "ko": "새로운 앱 아이콘: 튼튼한 테이블 아래에 대피 위치가 표시된 아늑한 방이에요. SafeZone AR이 우리 집에서 찾아 주는 바로 그 위치예요.",
    "zh-Hant": "全新 App 圖像：溫馨的房間裡，堅固的桌子下方標出了避難點，就像 SafeZone AR 幫你在家中找到的位置。",
    "ar-SA": "أيقونة جديدة للتطبيق: غرفة دافئة يظهر فيها مكان الاحتماء تحت طاولة متينة، مثل الأماكن التي يساعدك SafeZone AR على إيجادها في منزلك.",
    "he": "אייקון חדש לאפליקציה: חדר נעים שבו נקודת המחסה מסומנת מתחת לשולחן יציב, בדיוק כמו הנקודות ש-SafeZone AR עוזרת לכם למצוא בבית.",
    "el": "Νέο εικονίδιο εφαρμογής: ένα ζεστό δωμάτιο με το σημείο προστασίας σημειωμένο κάτω από ένα γερό τραπέζι, όπως τα σημεία που σε βοηθά να βρεις το SafeZone AR στο σπίτι σου.",
    "hr": "Nova ikona aplikacije: ugodna soba s označenim mjestom zaštite ispod čvrstog stola, baš kao mjesta koja ti SafeZone AR pomaže pronaći u tvom domu.",
    "id": "Ikon aplikasi baru: ruangan yang nyaman dengan titik perlindungan ditandai di bawah meja yang kokoh, seperti titik yang SafeZone AR bantu temukan di rumah Anda.",
    "it": "Nuova icona dell'app: una stanza accogliente con il punto di riparo segnato sotto un tavolo robusto, come quelli che SafeZone AR ti aiuta a trovare in casa.",
    "pt-BR": "Novo ícone do app: um cômodo aconchegante com o ponto de proteção marcado embaixo de uma mesa firme, como os que o SafeZone AR ajuda você a encontrar em casa.",
    "ro": "Pictogramă nouă: o cameră primitoare cu locul de protecție marcat sub o masă solidă, ca locurile pe care SafeZone AR te ajută să le găsești acasă.",
    "th": "ไอคอนแอปใหม่: ห้องอบอุ่นที่มีจุดหลบภัยทำเครื่องหมายไว้ใต้โต๊ะที่แข็งแรง เหมือนจุดที่ SafeZone AR ช่วยคุณหาในบ้าน",
}

PROMO = {
    "en": "Know where to take cover before the ground shakes. Scan a room, shake a 3D copy in the quake simulator and fix what could fall. Earthquake Mode needs no purchase.",
    "tr": "Yer sarsılmadan önce nerede korunacağınızı bilin. Odayı tarayın, 3D kopyasını deprem simülatöründe sallayın, düşebilecekleri düzeltin. Deprem Modu satın alma gerektirmez.",
    "es-MX": "Antes de que tiemble, ten claro dónde protegerte. Escanea un cuarto, sacude su copia 3D en el simulador de sismos y corrige lo que podría caer.",
    "fr-FR": "Sachez où vous abriter avant que la terre ne tremble. Scannez une pièce, faites trembler sa copie 3D dans le simulateur de séisme et corrigez ce qui pourrait tomber.",
    "ja": "揺れが来る前に、身を守る場所を知っておきましょう。部屋をスキャンし、地震シミュレーターで3Dコピーを揺らして、倒れそうな物を対策。地震モードは購入不要です。",
    "ko": "땅이 흔들리기 전에, 어디서 몸을 보호할지 미리 알아 두세요. 방을 스캔하고 지진 시뮬레이터로 3D 사본을 흔들어 넘어질 물건을 바로잡으세요. 지진 모드는 구매 없이 쓸 수 있어요.",
    "zh-Hant": "在地震來臨前，先知道該在哪裡掩護。掃描房間、在地震模擬器中搖晃 3D 複本，改善可能倒下的物品。地震模式無須購買即可使用。",
    "ar-SA": "اعرف أين تحتمي قبل أن تهتز الأرض. امسح غرفتك، وهزّ نسختها 3D في محاكي الزلازل، وعالج ما قد يسقط. ولا يتطلب وضع الزلزال أي شراء.",
    "he": "דעו מראש איפה לתפוס מחסה, עוד לפני שהאדמה רועדת. סרקו חדר, טלטלו עותק 3D שלו בסימולטור ותקנו את מה שעלול ליפול. מצב רעידת אדמה לא דורש רכישה.",
    "el": "Μάθε πού θα προφυλαχτείς πριν σειστεί η γη. Σάρωσε ένα δωμάτιο, ταρακούνησε το 3D αντίγραφό του στον προσομοιωτή σεισμού και διόρθωσε ό,τι μπορεί να πέσει.",
    "hr": "Znaj gdje ćeš se skloniti prije nego što se tlo zatrese. Skeniraj sobu, protresi njezinu 3D kopiju u simulatoru potresa i učvrsti ono što bi moglo pasti.",
    "id": "Ketahui tempat berlindung sebelum gempa mengguncang. Pindai ruangan, guncang salinan 3D-nya di simulator gempa, dan perbaiki yang bisa jatuh. Mode Gempa tanpa pembelian.",
    "it": "Scopri dove ripararti prima che la terra tremi. Scansiona una stanza, scuoti la sua copia 3D nel simulatore sismico e sistema ciò che potrebbe cadere.",
    "pt-BR": "Saiba onde se proteger antes que a terra trema. Escaneie um cômodo, faça a cópia 3D tremer no simulador de terremoto e corrija o que pode cair.",
    "ro": "Află unde să te adăpostești înainte să se zguduie pământul. Scanează o cameră, zguduie copia ei 3D în simulatorul de cutremur și remediază ce ar putea cădea.",
    "th": "รู้ก่อนว่าจะหลบตรงไหน ก่อนแผ่นดินจะไหว สแกนห้อง เขย่าห้องแบบ 3D ด้วยตัวจำลองแผ่นดินไหว แล้วแก้ไขสิ่งที่อาจล้ม โหมดแผ่นดินไหวใช้ได้โดยไม่ต้องซื้อ",
}


def main():
    problems = []
    for locale in APP_LANG:
        key = text_key(locale)
        folder = METADATA / locale
        never_buy = NOTES_1_0_27[key].split("\n")[-1]
        notes = f"{ICON_LINE[key]}\n{never_buy}"
        promo = PROMO[key]
        if len(promo) > 170:
            problems.append(f"{locale}: promotional text is {len(promo)} characters (max 170)")
        for field in (notes, promo):
            if any(sign in field for sign in "$₺€£¥"):
                problems.append(f"{locale}: a price slipped into the store text")
        (folder / "release_notes.txt").write_text(notes + "\n", encoding="utf-8")
        (folder / "promotional_text.txt").write_text(promo + "\n", encoding="utf-8")
        print(f"{locale:8} promo {len(promo):3}  notes {len(notes):4}")
    if problems:
        raise SystemExit("\n".join(problems))


if __name__ == "__main__":
    main()
