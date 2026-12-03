"""Store text for version 1.0.29 (store refresh: app preview videos back on the product page).

The 1.0.29 binary is the 1.0.28 code with a new version number, so What's New claims no new feature.
It brings people back into the app instead: a home check-up (re-shake a scanned room in the
earthquake simulator), a tip for the Earthquake Check-In widget (shipped in 1.0.27), then the
1.0.27 line on what never needs a purchase (already reviewed in every language).
Promotional Text (max 170 characters) leads with the simulator, the moment the preview video shows.

Feature names use the app's own strings: "Earthquake simulator", "I'm Safe" and "I Need Help" from
Localizable.xcstrings, the widget name "Earthquake Check-In" from SafeZoneWidgets/Localizable.xcstrings.
Description, keywords, name and subtitle are unchanged.
Run: python3 fastlane/aso/release_1_0_29.py
"""

from pathlib import Path

from release_1_0_27 import APP_LANG, NOTES as NOTES_1_0_27, text_key

ROOT = Path(__file__).resolve().parent.parent.parent
METADATA = ROOT / "fastlane" / "metadata"

CHECKUP_LINE = {
    "en": "A quick home check-up: furniture moves and shelves fill up over time. Open a room you've scanned and shake it again in the earthquake simulator to see what could fall now.",
    "tr": "Evinizi kısaca kontrol etme zamanı: eşyaların yeri değişir, raflar zamanla dolar. Taradığınız bir odayı açın ve şimdi nelerin düşebileceğini görmek için deprem simülatöründe yeniden sallayın.",
    "es-MX": "Una revisión rápida de tu casa: los muebles cambian de lugar y los estantes se llenan con el tiempo. Abre un cuarto que ya escaneaste y vuelve a sacudirlo en el simulador de sismos para ver qué podría caer ahora.",
    "fr-FR": "Un petit bilan de votre logement : les meubles bougent et les étagères se remplissent avec le temps. Ouvrez une pièce déjà scannée et faites-la de nouveau trembler dans le simulateur de séisme pour voir ce qui pourrait tomber aujourd'hui.",
    "ja": "おうちの点検タイム：家具の配置は変わり、棚の物も増えていきます。スキャン済みの部屋を開いて地震シミュレーターでもう一度揺らし、今どんな物が倒れそうか確かめましょう。",
    "ko": "우리 집 점검 시간이에요. 가구 위치는 바뀌고 선반 위 물건은 늘어나죠. 스캔한 방을 열고 지진 시뮬레이터로 다시 흔들어서 지금 넘어질 수 있는 물건을 확인해 보세요.",
    "zh-Hant": "來做個居家檢查吧：家具會移動，架上的東西也會越放越多。打開已掃描的房間，在地震模擬器中再搖一次，看看現在有哪些東西可能倒下。",
    "ar-SA": "حان وقت فحص سريع لمنزلك: يتغيّر مكان الأثاث وتمتلئ الرفوف مع الوقت. افتح غرفة سبق أن مسحتها وهزّها من جديد في محاكي الزلازل لترى ما قد يسقط الآن.",
    "he": "זמן לבדיקה קצרה של הבית: רהיטים זזים ומדפים מתמלאים עם הזמן. פתחו חדר שסרקתם וטלטלו אותו שוב בסימולטור רעידות האדמה כדי לראות מה עלול ליפול עכשיו.",
    "el": "Ώρα για έναν γρήγορο έλεγχο στο σπίτι: τα έπιπλα αλλάζουν θέση και τα ράφια γεμίζουν με τον καιρό. Άνοιξε ένα δωμάτιο που έχεις σαρώσει και ταρακούνησέ το ξανά στον προσομοιωτή σεισμού για να δεις τι θα μπορούσε να πέσει τώρα.",
    "hr": "Vrijeme je za kratku provjeru doma: namještaj se premješta, a police se s vremenom pune. Otvori skeniranu sobu i ponovno je protresi u simulatoru potresa da vidiš što bi sada moglo pasti.",
    "id": "Saatnya cek rumah sebentar: perabot berpindah dan rak makin penuh seiring waktu. Buka ruangan yang sudah Anda pindai dan guncang lagi di simulator gempa untuk melihat apa yang bisa jatuh sekarang.",
    "it": "È il momento di un rapido controllo della casa: i mobili si spostano e gli scaffali si riempiono col tempo. Apri una stanza già scansionata e scuotila di nuovo nel simulatore sismico per vedere cosa potrebbe cadere adesso.",
    "pt-BR": "Hora de uma revisão rápida da casa: os móveis mudam de lugar e as prateleiras enchem com o tempo. Abra um cômodo que você já escaneou e faça-o tremer de novo no simulador de terremoto para ver o que pode cair agora.",
    "ro": "E timpul pentru o verificare rapidă a casei: mobila se mută, iar rafturile se umplu în timp. Deschide o cameră scanată și zguduie-o din nou în simulatorul de cutremur ca să vezi ce ar putea cădea acum.",
    "th": "ได้เวลาเช็กบ้านกันสักหน่อย เฟอร์นิเจอร์ย้ายที่และชั้นวางของก็เต็มขึ้นเรื่อยๆ เปิดห้องที่คุณเคยสแกนไว้ แล้วเขย่าอีกครั้งด้วยตัวจำลองแผ่นดินไหว เพื่อดูว่าตอนนี้มีอะไรที่อาจล้มลงมาบ้าง",
}

WIDGET_TIP = {
    "en": "Tip: add the Earthquake Check-In widget to your Home Screen. One tap writes an I'm Safe or I Need Help text for your emergency contacts, ready for you to check and send.",
    "tr": "İpucu: Deprem Sonrası Durum Bildirimi widget'ını Ana Ekran'a ekleyin. Tek dokunuşla acil durum kişileriniz için “Güvendeyim” ya da “Yardıma İhtiyacım Var” mesajı yazılır; kontrol edip siz gönderirsiniz.",
    "es-MX": "Consejo: agrega el widget Aviso tras un sismo a tu pantalla de inicio. Con un toque se escribe un mensaje de “Estoy a salvo” o “Necesito ayuda” para tus contactos de emergencia, listo para que lo revises y lo envíes.",
    "fr-FR": "Astuce : ajoutez le widget Nouvelles après un séisme à votre écran d'accueil. D'un toucher, un message « Je vais bien » ou « Besoin d'aide » est rédigé pour vos contacts d'urgence, prêt à être vérifié et envoyé.",
    "ja": "ヒント：「地震後の安否連絡」ウィジェットをホーム画面に追加しましょう。タップするだけで緊急連絡先あての「無事です」または「助けが必要」のメッセージが用意され、確認してから送信できます。",
    "ko": "팁: '지진 후 안부 알리기' 위젯을 홈 화면에 추가해 보세요. 한 번 탭하면 비상 연락처에 보낼 '안전해요' 또는 '도움이 필요해요' 메시지가 준비되고, 확인한 뒤 직접 보내면 돼요.",
    "zh-Hant": "小提示：把「地震後通知家人」小工具加入主畫面。只要點一下，就會為緊急聯絡人寫好「我平安」或「我需要幫助」訊息，確認後即可傳送。",
    "ar-SA": "نصيحة: أضف أداة «الاطمئنان بعد الزلزال» إلى الشاشة الرئيسية. بلمسة واحدة تُكتب رسالة «أنا بأمان» أو «أحتاج مساعدة» لجهات اتصال الطوارئ، جاهزة لتراجعها وترسلها.",
    "he": "טיפ: הוסיפו את הווידג'ט \"עדכון אחרי רעידת אדמה\" למסך הבית. בהקשה אחת נכתבת הודעת \"אני בסדר\" או \"דרושה עזרה\" לאנשי הקשר לשעת חירום, מוכנה לבדיקה ולשליחה.",
    "el": "Συμβουλή: πρόσθεσε το widget «Ενημέρωση μετά τον σεισμό» στην οθόνη Αφετηρίας. Με ένα άγγιγμα γράφεται ένα μήνυμα «Είμαι ασφαλής» ή «Χρειάζομαι βοήθεια» για τις επαφές έκτακτης ανάγκης, έτοιμο να το ελέγξεις και να το στείλεις.",
    "hr": "Savjet: dodaj widget Javljanje nakon potresa na početni zaslon. Jednim dodirom piše se poruka „Na sigurnom sam” ili „Trebam pomoć” za tvoje kontakte za hitne slučajeve, spremna da je provjeriš i pošalješ.",
    "id": "Tips: tambahkan widget Kabar Setelah Gempa ke Layar Utama. Sekali ketuk, pesan “Saya Selamat” atau “Butuh Bantuan” untuk kontak darurat Anda langsung tertulis, siap Anda periksa dan kirim.",
    "it": "Suggerimento: aggiungi il widget Avviso dopo il terremoto alla schermata Home. Con un tocco viene scritto un messaggio “Sto bene” o “Mi serve aiuto” per i tuoi contatti di emergenza, pronto da controllare e inviare.",
    "pt-BR": "Dica: adicione o widget Aviso após o terremoto à Tela de Início. Com um toque, uma mensagem “Estou bem” ou “Preciso de ajuda” é escrita para seus contatos de emergência, pronta para você conferir e enviar.",
    "ro": "Sfat: adaugă widgetul Anunț după cutremur pe ecranul principal. Cu o atingere se scrie un mesaj „Sunt bine” sau „Am nevoie de ajutor” pentru contactele tale de urgență, gata să îl verifici și să îl trimiți.",
    "th": "เคล็ดลับ: เพิ่มวิดเจ็ต “แจ้งสถานะหลังแผ่นดินไหว” ไว้ที่หน้าจอโฮม แตะครั้งเดียวก็ได้ข้อความ “ฉันปลอดภัย” หรือ “ต้องการความช่วยเหลือ” ถึงผู้ติดต่อฉุกเฉินของคุณ พร้อมให้ตรวจดูและส่ง",
}

PROMO = {
    "en": "Watch your own room shake before a real quake does. Scan it, see what could fall in the 3D earthquake simulator and find the safest spot to take cover.",
    "tr": "Gerçek bir deprem gelmeden odanızın sallandığını görün. Odayı tarayın, 3D deprem simülatöründe nelerin düşebileceğini izleyin, korunmak için en güvenli noktayı bulun.",
    "es-MX": "Mira tu cuarto temblar antes de que llegue un sismo real. Escanéalo, ve qué podría caer en el simulador de sismos 3D y encuentra el lugar más seguro para protegerte.",
    "fr-FR": "Voyez votre pièce trembler avant un vrai séisme. Scannez-la, découvrez ce qui pourrait tomber dans le simulateur 3D et trouvez l'endroit le plus sûr où vous abriter.",
    "ja": "本当の地震が来る前に、自分の部屋が揺れる様子を見てみましょう。部屋をスキャンし、3D地震シミュレーターで倒れそうな物を確かめて、いちばん安全な場所を見つけられます。",
    "ko": "실제 지진이 오기 전에 우리 방이 흔들리는 모습을 미리 보세요. 방을 스캔하고 3D 지진 시뮬레이터로 넘어질 물건을 확인한 뒤, 몸을 보호할 가장 안전한 위치를 찾아요.",
    "zh-Hant": "在真正的地震來臨前，先看看自己的房間搖晃起來的樣子。掃描房間，在 3D 地震模擬器中看哪些東西可能倒下，找出最安全的掩護位置。",
    "ar-SA": "شاهد غرفتك تهتز قبل أن يحدث زلزال حقيقي. امسحها، واعرف ما قد يسقط في محاكي الزلازل 3D، وجِد أكثر مكان آمن للاحتماء.",
    "he": "ראו את החדר שלכם רועד עוד לפני רעידת אדמה אמיתית. סרקו אותו, גלו מה עלול ליפול בסימולטור 3D ומצאו את המקום הבטוח ביותר לתפוס בו מחסה.",
    "el": "Δες το δωμάτιό σου να σείεται πριν από πραγματικό σεισμό. Σάρωσέ το, δες τι μπορεί να πέσει στον 3D προσομοιωτή σεισμού και βρες το πιο ασφαλές σημείο προστασίας.",
    "hr": "Pogledaj kako se tvoja soba trese prije pravog potresa. Skeniraj je, u 3D simulatoru potresa vidi što bi moglo pasti i pronađi najsigurnije mjesto za zaklon.",
    "id": "Lihat ruangan Anda berguncang sebelum gempa sungguhan datang. Pindai, lihat apa yang bisa jatuh di simulator gempa 3D, dan temukan tempat paling aman untuk berlindung.",
    "it": "Guarda la tua stanza tremare prima di un vero terremoto. Scansionala, scopri cosa potrebbe cadere nel simulatore sismico 3D e trova il punto più sicuro dove ripararti.",
    "pt-BR": "Veja seu cômodo tremer antes de um terremoto de verdade. Escaneie, descubra o que pode cair no simulador de terremoto 3D e encontre o lugar mais seguro para se proteger.",
    "ro": "Privește-ți camera cum se zguduie înaintea unui cutremur real. Scaneaz-o, vezi ce ar putea cădea în simulatorul de cutremur 3D și găsește cel mai sigur loc de adăpost.",
    "th": "ดูห้องของคุณสั่นไหวก่อนแผ่นดินไหวจริงจะมา สแกนห้อง ดูว่าอะไรอาจล้มลงด้วยตัวจำลองแผ่นดินไหว 3D แล้วหาจุดที่ปลอดภัยที่สุดสำหรับหลบภัย",
}


def main():
    problems = []
    for locale in APP_LANG:
        key = text_key(locale)
        folder = METADATA / locale
        never_buy = NOTES_1_0_27[key].split("\n")[-1]
        notes = f"{CHECKUP_LINE[key]}\n{WIDGET_TIP[key]}\n{never_buy}"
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
