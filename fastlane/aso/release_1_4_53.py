"""Store text for version 1.4.53 (growth release: new SafeZone Pro screen, trial reminder, demo → own room).

What's New names what changed, in the order people meet it: the step from a demo to their own room, the
New Year event (event_new_year_2027.py), the clearer SafeZone Pro screen, the optional reminder before a trial ends, then the 1.0.27 line on what never
needs a purchase (already reviewed in every language).
Promotional Text (max 170 characters) sells the outcome: see what falls first, then fix the worst things.

Name, subtitle and keywords changed for English and Turkish only; see keyword_plan.py and ASO-strategy.md.
The description is unchanged.
Run: python3 fastlane/aso/release_1_4_53.py
"""

from pathlib import Path

from event_new_year_2027 import whats_new_line
from release_1_0_27 import APP_LANG, NOTES as NOTES_1_0_27, text_key

ROOT = Path(__file__).resolve().parent.parent.parent
METADATA = ROOT / "fastlane" / "metadata"

OWN_ROOM = {
    "en": "From demo to your own room: after a demo quake, one tap starts your own room, so you can test your real furniture.",
    "tr": "Örnek odadan kendi odanıza: örnek depremin ardından tek dokunuşla kendi odanıza geçin ve gerçek eşyalarınızı test edin.",
    "es-MX": "Del cuarto de muestra al tuyo: después de un sismo de prueba, con un toque empiezas con tu propio cuarto y pruebas tus muebles reales.",
    "fr-FR": "De la démo à votre pièce : après un séisme de démonstration, un toucher suffit pour passer à votre propre pièce et tester vos vrais meubles.",
    "ja": "デモから自分の部屋へ：デモの地震を見たあと、タップするだけで自分の部屋を追加し、実際の家具でテストできます。",
    "ko": "데모에서 내 방으로: 데모 지진을 본 뒤 한 번만 탭하면 내 방을 추가해서 실제 가구로 테스트할 수 있어요.",
    "zh-Hant": "從示範房間到自己的房間：看完示範地震後，點一下即可加入自己的房間，用真實的家具來測試。",
    "ar": "من الغرفة التجريبية إلى غرفتك: بعد مشاهدة الزلزال التجريبي، تكفي لمسة واحدة لتبدأ بغرفتك وتختبر أثاثك الحقيقي.",
    "he": "מחדר לדוגמה לחדר שלכם: אחרי רעידת הדגמה, הקשה אחת מתחילה את החדר שלכם, ואפשר לבדוק את הרהיטים האמיתיים.",
    "el": "Από την επίδειξη στο δικό σου δωμάτιο: μετά τον σεισμό επίδειξης, ένα άγγιγμα ξεκινά το δικό σου δωμάτιο για να δοκιμάσεις τα πραγματικά σου έπιπλα.",
    "hr": "Od demo sobe do tvoje: nakon demo potresa jednim dodirom započni vlastitu sobu i testiraj svoj pravi namještaj.",
    "id": "Dari demo ke ruangan Anda sendiri: setelah gempa demo, sekali ketuk untuk memulai ruangan Anda dan menguji perabot yang sebenarnya.",
    "it": "Dalla demo alla tua stanza: dopo un terremoto dimostrativo basta un tocco per passare alla tua stanza e testare i tuoi veri mobili.",
    "pt-BR": "Da demonstração ao seu cômodo: depois de um terremoto de demonstração, um toque leva ao seu próprio cômodo para testar seus móveis de verdade.",
    "ro": "De la demo la camera ta: după un cutremur demo, o singură atingere pornește propria cameră, ca să îți testezi mobila adevărată.",
    "th": "จากห้องตัวอย่างสู่ห้องของคุณ: หลังดูแผ่นดินไหวจำลอง แตะครั้งเดียวก็เริ่มห้องของคุณเองและทดสอบเฟอร์นิเจอร์จริงได้",
}

PRO_SCREEN = {
    "en": "A clearer SafeZone Pro screen: your own rooms, what is included without a purchase, what Pro adds, and the exact dates of a trial.",
    "tr": "Daha anlaşılır SafeZone Pro ekranı: kendi odalarınız, satın almadan neler kullanabildiğiniz, Pro'nun neler eklediği ve denemenin kesin tarihleri.",
    "es-MX": "Una pantalla de SafeZone Pro más clara: tus propios cuartos, lo que incluye la app sin comprar nada, lo que agrega Pro y las fechas exactas de la prueba.",
    "fr-FR": "Un écran SafeZone Pro plus clair : vos propres pièces, ce qui est inclus sans achat, ce que Pro ajoute et les dates exactes de l'essai.",
    "ja": "SafeZone Proの画面がわかりやすくなりました：自分の部屋、購入なしで使える機能、Proで増える機能、トライアルの日程をひと目で確認できます。",
    "ko": "더 알기 쉬워진 SafeZone Pro 화면: 내 방, 구매 없이 쓸 수 있는 기능, Pro가 더해 주는 기능, 체험 기간의 정확한 날짜를 한눈에 볼 수 있어요.",
    "zh-Hant": "更清楚的 SafeZone Pro 畫面：顯示你自己的房間、不需購買即可使用的功能、Pro 增加的功能，以及試用的確切日期。",
    "ar": "شاشة SafeZone Pro أوضح: غرفك أنت، وما هو متاح دون شراء، وما يضيفه Pro، والتواريخ الدقيقة للفترة التجريبية.",
    "he": "מסך SafeZone Pro ברור יותר: החדרים שלכם, מה כלול ללא רכישה, מה Pro מוסיף והתאריכים המדויקים של תקופת הניסיון.",
    "el": "Πιο ξεκάθαρη οθόνη SafeZone Pro: τα δικά σου δωμάτια, τι περιλαμβάνεται χωρίς αγορά, τι προσθέτει το Pro και οι ακριβείς ημερομηνίες της δοκιμής.",
    "hr": "Jasniji zaslon SafeZone Pro: tvoje sobe, što je uključeno bez kupnje, što Pro dodaje i točni datumi probnog razdoblja.",
    "id": "Layar SafeZone Pro yang lebih jelas: ruangan Anda sendiri, apa saja yang tersedia tanpa pembelian, apa yang ditambahkan Pro, dan tanggal pasti masa uji coba.",
    "it": "Una schermata SafeZone Pro più chiara: le tue stanze, cosa è incluso senza acquisti, cosa aggiunge Pro e le date esatte della prova.",
    "pt-BR": "Uma tela do SafeZone Pro mais clara: seus próprios cômodos, o que está incluído sem compra, o que o Pro acrescenta e as datas exatas do teste.",
    "ro": "Un ecran SafeZone Pro mai clar: camerele tale, ce este inclus fără achiziție, ce adaugă Pro și datele exacte ale perioadei de probă.",
    "th": "หน้าจอ SafeZone Pro ที่เข้าใจง่ายขึ้น: ห้องของคุณเอง สิ่งที่ใช้ได้โดยไม่ต้องซื้อ สิ่งที่ Pro เพิ่มให้ และวันที่ที่แน่นอนของช่วงทดลองใช้",
}

REMINDER = {
    "en": "New: turn on a reminder and your iPhone notifies you two days before a trial ends.",
    "tr": "Yeni: hatırlatmayı açın, iPhone'unuz deneme bitmeden iki gün önce size bildirim göndersin.",
    "es-MX": "Nuevo: activa un recordatorio y tu iPhone te avisa dos días antes de que termine la prueba.",
    "fr-FR": "Nouveau : activez un rappel et votre iPhone vous prévient deux jours avant la fin de l'essai.",
    "ja": "新機能：通知をオンにすると、トライアル終了の2日前にiPhoneでお知らせします。",
    "ko": "새 기능: 알림을 켜면 체험이 끝나기 이틀 전에 iPhone이 알려 줘요.",
    "zh-Hant": "新功能：開啟提醒後，iPhone 會在試用結束前兩天通知你。",
    "ar": "جديد: فعّل التذكير وسينبّهك iPhone قبل يومين من انتهاء الفترة التجريبية.",
    "he": "חדש: הפעילו תזכורת וה-iPhone יודיע לכם יומיים לפני סיום תקופת הניסיון.",
    "el": "Νέο: ενεργοποίησε μια υπενθύμιση και το iPhone σου θα σε ειδοποιήσει δύο ημέρες πριν λήξει η δοκιμή.",
    "hr": "Novo: uključi podsjetnik i iPhone će te obavijestiti dva dana prije kraja probnog razdoblja.",
    "id": "Baru: aktifkan pengingat dan iPhone Anda akan memberi tahu dua hari sebelum masa uji coba berakhir.",
    "it": "Novità: attiva un promemoria e il tuo iPhone ti avvisa due giorni prima della fine della prova.",
    "pt-BR": "Novo: ative um lembrete e seu iPhone avisa você dois dias antes de o teste acabar.",
    "ro": "Nou: activează un memento și iPhone-ul te anunță cu două zile înainte de sfârșitul perioadei de probă.",
    "th": "ใหม่: เปิดการเตือน แล้ว iPhone จะแจ้งคุณสองวันก่อนช่วงทดลองใช้สิ้นสุด",
}

PROMO = {
    "en": "See what falls before it happens. Shake your own room in the 3D earthquake simulator, fix the worst hazard first, and practice Drop, Cover, and Hold On.",
    "tr": "Olmadan önce neyin düşeceğini görün. Odanızı 3D deprem simülatöründe sarsın, önce en büyük tehlikeyi giderin ve Çök-Kapan-Tutun tatbikatı yapın.",
    "es-MX": "Mira qué se cae antes de que pase. Sacude tu cuarto en el simulador de sismos 3D, arregla primero lo más peligroso y practica Agáchate, Cúbrete y Sujétate.",
    "fr-FR": "Voyez ce qui tombe avant que cela n'arrive. Secouez votre pièce dans le simulateur de séisme 3D, corrigez d'abord le pire danger et entraînez-vous.",
    "ja": "起きる前に、何が落ちるかを確かめましょう。自分の部屋を3D地震シミュレーターで揺らし、いちばん危険な物から対策。身を守る訓練もできます。",
    "ko": "지진이 일어나기 전에 무엇이 떨어질지 확인하세요. 3D 지진 시뮬레이터로 내 방을 흔들어 보고, 가장 위험한 것부터 고치고, 몸을 보호하는 훈련도 해 보세요.",
    "zh-Hant": "在地震發生前，先看看什麼會掉下來。用 3D 地震模擬器搖晃自己的房間，先改善最危險的地方，並演練趴下、掩護、穩住。",
    "ar": "اعرف ما قد يسقط قبل أن يحدث. هزّ غرفتك في محاكي الزلازل 3D، وأصلح أخطر شيء أولًا، وتدرّب على حماية نفسك.",
    "he": "ראו מה נופל לפני שזה קורה. הרעידו את החדר שלכם בסימולטור 3D, תקנו קודם את הסכנה החמורה ביותר ותרגלו איך להגן על עצמכם.",
    "el": "Δες τι πέφτει πριν συμβεί. Κούνησε το δωμάτιό σου στον 3D προσομοιωτή σεισμού, διόρθωσε πρώτα τον χειρότερο κίνδυνο και κάνε άσκηση προστασίας.",
    "hr": "Vidi što pada prije nego što se dogodi. Protresi svoju sobu u 3D simulatoru potresa, prvo riješi najveću opasnost i uvježbaj kako se zaštititi.",
    "id": "Lihat apa yang jatuh sebelum terjadi. Guncangkan ruangan Anda di simulator gempa 3D, perbaiki bahaya terburuk dulu, dan berlatih melindungi diri.",
    "it": "Guarda cosa cade prima che succeda. Scuoti la tua stanza nel simulatore sismico 3D, sistema prima il pericolo peggiore ed esercitati a proteggerti.",
    "pt-BR": "Veja o que cai antes que aconteça. Sacuda seu cômodo no simulador de terremoto 3D, corrija primeiro o pior perigo e treine como se proteger.",
    "ro": "Vezi ce cade înainte să se întâmple. Zguduie-ți camera în simulatorul de cutremur 3D, rezolvă întâi cel mai mare pericol și exersează cum să te protejezi.",
    "th": "ดูว่าอะไรจะร่วงก่อนเกิดเหตุจริง เขย่าห้องของคุณในตัวจำลองแผ่นดินไหว 3D แก้อันตรายที่สุดก่อน แล้วฝึกซ้อมป้องกันตัว",
}


def main():
    problems = []
    for locale in APP_LANG:
        notes_key = text_key(locale)
        key = next(k for k in (notes_key, locale, APP_LANG[locale]) if k in PROMO)
        folder = METADATA / locale
        never_buy = NOTES_1_0_27[notes_key].split("\n")[-1]
        notes = "\n".join([OWN_ROOM[key], whats_new_line(locale), PRO_SCREEN[key], REMINDER[key], never_buy])
        promo = PROMO[key]
        if len(promo) > 170:
            problems.append(f"{locale}: promotional text is {len(promo)} characters (max 170)")
        if len(notes) > 4000:
            problems.append(f"{locale}: What's New is {len(notes)} characters (max 4000)")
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
