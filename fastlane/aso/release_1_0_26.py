"""What's New and Promotional Text for version 1.0.26 (Earthquake Mode rebuilt).

Writes fastlane/metadata/<locale>/release_notes.txt and promotional_text.txt.
Feature names match the app's own strings in each language (Localizable.xcstrings).
Run: python3 fastlane/aso/release_1_0_26.py
"""

from pathlib import Path

METADATA = Path(__file__).resolve().parent.parent / "metadata"

EN_NOTES = """Earthquake Mode, rebuilt:
• During Shaking and After Shaking tabs: Drop, Cover, Hold On first, then clear steps once the shaking stops.
• I'm Safe and I Need Help write a text to your emergency contacts in one tap, with your location if you choose. You check it and send it from Messages.
• Emergency Plan: up to 5 contacts and two meeting points, kept only on your iPhone.
• New places to pick: high-rise and near the coast.
• An after-shaking checklist, from injuries to gas, and how to call emergency services with your iPhone's buttons.
• Trapped? A loud sound signal and an SOS light help others find you."""

EN_PROMO = "New in Earthquake Mode: tell family you're safe in one tap, follow clear steps after the shaking and signal if trapped. Scan your room to find where to take cover."

NOTES = {
    "en-US": EN_NOTES,
    "en-GB": EN_NOTES,
    "en-AU": EN_NOTES,
    "tr": """Deprem Modu yenilendi:
• Sarsıntı Sırasında ve Sarsıntıdan Sonra sekmeleri: önce Çök, Kapan, Tutun; sarsıntı durunca da adım adım ne yapacağınız.
• “Güvendeyim” ve “Yardıma İhtiyacım Var”, acil durum kişilerinize tek dokunuşla bir mesaj yazar; isterseniz konumunuzu da ekler. Mesajı kontrol edip Mesajlar'dan siz gönderirsiniz.
• Acil Durum Planı: en fazla 5 kişi ve iki buluşma noktası, yalnızca iPhone'unuzda saklanır.
• Yeni seçenekler: yüksek bina ve kıyıya yakın.
• Sarsıntıdan sonrası için yaralanmalardan gaza kadar bir kontrol listesi ve iPhone'unuzun düğmeleriyle acil yardımı nasıl arayacağınız.
• Enkaz altında mısınız? Yüksek sesli bir sinyal ve SOS ışığı, sizi bulmalarına yardımcı olur.""",
    "es-MX": """El Modo Sismo, renovado:
• Pestañas Durante el sismo y Después del sismo: primero Agáchate, Cúbrete y Sujétate; luego, pasos claros cuando deje de temblar.
• “Estoy a salvo” y “Necesito ayuda” escriben un mensaje a tus contactos de emergencia con un toque, con tu ubicación si quieres. Tú lo revisas y lo envías desde Mensajes.
• Plan de emergencia: hasta 5 contactos y dos puntos de encuentro, guardados solo en tu iPhone.
• Nuevas opciones: edificio alto y cerca de la costa.
• Una lista para después del sismo, de las heridas al gas, y cómo llamar a emergencias con los botones de tu iPhone.
• Bajo escombros: un sonido fuerte y una luz SOS ayudan a que te encuentren.""",
    "fr-FR": """Le Mode Séisme, repensé :
• Onglets Pendant les secousses et Après les secousses : d'abord Baissez-vous, Abritez-vous, Agrippez-vous, puis des étapes claires une fois les secousses terminées.
• « Je vais bien » et « Besoin d'aide » rédigent un message à vos contacts d'urgence en un geste, avec votre position si vous le souhaitez. Vous le vérifiez et l'envoyez depuis Messages.
• Plan d'urgence : jusqu'à 5 contacts et deux points de rendez-vous, conservés uniquement sur votre iPhone.
• Nouveaux lieux : immeuble et près de la côte.
• Une liste à suivre après les secousses, des blessures au gaz, et comment appeler les secours avec les boutons de votre iPhone.
• Sous des décombres : un signal sonore puissant et une lumière SOS aident les secours à vous trouver.""",
    "pt-BR": """Modo Terremoto renovado:
• Abas Durante o tremor e Depois do tremor: primeiro Abaixe-se, Proteja-se e Segure-se; depois, passos claros quando o tremor parar.
• “Estou bem” e “Preciso de ajuda” escrevem uma mensagem para seus contatos de emergência com um toque, com sua localização se você quiser. Você confere e envia pelo Mensagens.
• Plano de emergência: até 5 contatos e dois pontos de encontro, salvos só no seu iPhone.
• Novos locais: prédio alto e perto do litoral.
• Uma lista para depois do tremor, dos ferimentos ao gás, e como ligar para a emergência com os botões do seu iPhone.
• Sob escombros? Um sinal sonoro forte e uma luz SOS ajudam a encontrar você.""",
    "it": """Modalità Terremoto rinnovata:
• Schede Durante la scossa e Dopo la scossa: prima Abbassati, Riparati, Reggiti; poi passi chiari quando la scossa finisce.
• “Sto bene” e “Mi serve aiuto” scrivono con un tocco un messaggio ai tuoi contatti di emergenza, con la tua posizione se vuoi. Tu lo controlli e lo invii da Messaggi.
• Piano di emergenza: fino a 5 contatti e due punti di ritrovo, salvati solo sul tuo iPhone.
• Nuovi luoghi: edificio alto e vicino alla costa.
• Una lista per dopo la scossa, dalle ferite al gas, e come chiamare i soccorsi con i tasti del tuo iPhone.
• Sotto le macerie? Un segnale acustico forte e una luce SOS aiutano a trovarti.""",
    "el": """Η Λειτουργία Σεισμού ανανεώθηκε:
• Καρτέλες Κατά τη δόνηση και Μετά τη δόνηση: πρώτα Σκύψε, Καλύψου, Κρατήσου· μετά, σαφή βήματα όταν σταματήσει η δόνηση.
• Τα «Είμαι ασφαλής» και «Χρειάζομαι βοήθεια» γράφουν με ένα άγγιγμα μήνυμα στις επαφές έκτακτης ανάγκης, με την τοποθεσία σου αν θέλεις. Το ελέγχεις και το στέλνεις από τα Μηνύματα.
• Σχέδιο έκτακτης ανάγκης: έως 5 επαφές και δύο σημεία συνάντησης, αποθηκευμένα μόνο στο iPhone σου.
• Νέες επιλογές: πολυώροφο κτίριο και κοντά στην ακτή.
• Λίστα για μετά τη δόνηση, από τους τραυματισμούς ως το γκάζι, και πώς καλείς βοήθεια με τα κουμπιά του iPhone.
• Κάτω από συντρίμμια; Ένα δυνατό ηχητικό σήμα και ένα φως SOS βοηθούν να σε βρουν.""",
    "id": """Mode Gempa diperbarui:
• Tab Saat Guncangan dan Setelah Guncangan: Merunduk, Berlindung, Bertahan dulu, lalu langkah yang jelas setelah guncangan berhenti.
• Saya Selamat dan Butuh Bantuan menulis pesan ke kontak darurat Anda dengan sekali ketuk, beserta lokasi Anda jika mau. Anda memeriksanya lalu mengirimnya dari Pesan.
• Rencana Darurat: hingga 5 kontak dan dua titik kumpul, hanya disimpan di iPhone Anda.
• Pilihan baru: gedung tinggi dan dekat pantai.
• Daftar periksa setelah guncangan, dari cedera hingga gas, dan cara menghubungi layanan darurat dengan tombol iPhone.
• Tertimbun reruntuhan? Sinyal suara yang keras dan lampu SOS membantu orang menemukan Anda.""",
    "ja": """地震モードを一新しました：
• 「揺れている間」「揺れが収まったら」の2つのタブ。まず「まず低く・頭を守り・動かない」、揺れが収まったら次にやることを順番に案内します。
• 「無事です」「助けが必要」をタップすると、緊急連絡先へのメッセージを作成します。現在地も追加できます。内容を確認して、メッセージAppから送信します。
• 緊急時プラン：連絡先は最大5人、集合場所は2か所。このiPhoneにだけ保存されます。
• 新しい場所：高層ビル、海岸の近く。
• 揺れが収まった後のチェックリスト（けがの確認からガスまで）と、iPhoneのボタンで緊急通報する方法。
• がれきの下にいるときは、大きな音の合図とSOSライトで居場所を知らせられます。""",
    "ko": """지진 모드가 새로워졌어요:
• '흔들릴 때'와 '흔들림이 멈춘 뒤' 탭: 먼저 엎드리고, 가리고, 붙잡고, 흔들림이 멈추면 할 일을 차례로 안내해요.
• '안전해요'와 '도움이 필요해요'를 누르면 비상 연락처에 보낼 문자가 작성돼요. 원하면 위치도 넣을 수 있어요. 확인한 뒤 메시지 앱에서 보내세요.
• 비상 계획: 연락처 최대 5명과 만날 장소 2곳, 이 iPhone에만 저장돼요.
• 새 장소: 고층 건물, 해안 근처.
• 흔들림이 멈춘 뒤 체크리스트(부상 확인부터 가스까지)와 iPhone 버튼으로 긴급 구조를 요청하는 방법.
• 잔해에 갇혔다면 큰 소리 신호와 SOS 불빛으로 위치를 알릴 수 있어요.""",
    "zh-Hant": """地震模式全新改版：
•「搖晃時」和「搖晃停止後」兩個分頁：先趴下、掩護、穩住，搖晃停止後再依清楚的步驟行動。
•「我平安」和「我需要幫助」一點就為緊急聯絡人寫好訊息，也可附上你的位置。你確認後，再從「訊息」傳送。
• 緊急計畫：最多 5 位聯絡人和 2 個集合地點，只保存在你的 iPhone 上。
• 新增情境：高樓、靠近海岸。
• 搖晃停止後的檢查清單（從傷勢到瓦斯），以及如何用 iPhone 按鈕撥打緊急求助電話。
• 受困瓦礫下？響亮的聲音訊號和 SOS 燈號能幫助別人找到你。""",
    "th": """โหมดแผ่นดินไหวโฉมใหม่:
• แท็บ "ขณะสั่น" และ "หลังหยุดสั่น": หมอบ ป้อง เกาะ ก่อน แล้วทำตามขั้นตอนที่ชัดเจนเมื่อหยุดสั่น
• "ฉันปลอดภัย" และ "ต้องการความช่วยเหลือ" เขียนข้อความถึงผู้ติดต่อฉุกเฉินให้ในแตะเดียว และใส่ตำแหน่งของคุณได้ถ้าต้องการ คุณตรวจดูแล้วส่งจากแอปข้อความเอง
• แผนฉุกเฉิน: ผู้ติดต่อสูงสุด 5 คนและจุดนัดพบ 2 แห่ง เก็บไว้ใน iPhone ของคุณเท่านั้น
• สถานที่ใหม่: อาคารสูง และใกล้ชายฝั่ง
• รายการตรวจสอบหลังหยุดสั่น ตั้งแต่การบาดเจ็บไปจนถึงแก๊ส และวิธีโทรหาหน่วยฉุกเฉินด้วยปุ่มของ iPhone
• ติดอยู่ใต้ซากอาคาร? เสียงสัญญาณดังและไฟ SOS ช่วยให้คนอื่นหาคุณเจอ""",
    "he": """מצב רעידת אדמה בגרסה חדשה:
• לשוניות "בזמן הרעידה" ו"אחרי הרעידה": קודם התכופפו, תפסו מחסה, היאחזו, ואחר כך צעדים ברורים כשהרעידה נגמרת.
• "אני בסדר" ו"דרושה עזרה" כותבים הודעה לאנשי הקשר לחירום בהקשה אחת, עם המיקום שלכם אם תרצו. אתם בודקים אותה ושולחים מאפליקציית ההודעות.
• תוכנית חירום: עד 5 אנשי קשר ושתי נקודות מפגש, שנשמרים רק ב-iPhone שלכם.
• מקומות חדשים: בניין רב-קומות וליד החוף.
• רשימת בדיקה לאחר הרעידה, מפציעות ועד גז, ואיך להתקשר לשירותי החירום בעזרת הכפתורים של ה-iPhone.
• לכודים מתחת להריסות? אות קולי חזק ואור SOS עוזרים למצוא אתכם.""",
    "ar-SA": """وضع الزلزال بحلّة جديدة:
• تبويبا «أثناء الاهتزاز» و«بعد الاهتزاز»: انخفض، احتمِ، تمسّك أولًا، ثم خطوات واضحة عندما يتوقف الاهتزاز.
• يكتب زرّا «أنا بأمان» و«أحتاج مساعدة» رسالة إلى جهات اتصال الطوارئ بنقرة واحدة، مع موقعك إن أردت. تراجعها ثم ترسلها من تطبيق الرسائل.
• خطة الطوارئ: حتى 5 جهات اتصال ونقطتا التقاء، محفوظة على الـiPhone فقط.
• أماكن جديدة: مبنى مرتفع وقرب الساحل.
• قائمة تحقق لما بعد الاهتزاز، من الإصابات إلى الغاز، وطريقة الاتصال بخدمات الطوارئ بأزرار الـiPhone.
• عالق تحت الأنقاض؟ إشارة صوتية عالية وضوء SOS يساعدان الآخرين في العثور عليك.""",
    "ro": """Modul Cutremur, refăcut:
• File În timpul seismului și După seism: întâi Apleacă-te, Adăpostește-te, Ține-te, apoi pași clari după ce se oprește seismul.
• „Sunt bine” și „Am nevoie de ajutor” scriu cu o atingere un mesaj contactelor de urgență, cu locația ta dacă vrei. Tu îl verifici și îl trimiți din Mesaje.
• Plan de urgență: până la 5 contacte și două puncte de întâlnire, păstrate doar pe iPhone-ul tău.
• Locuri noi: bloc înalt și lângă coastă.
• O listă pentru după seism, de la răni la gaz, și cum suni la urgențe cu butoanele iPhone-ului.
• Sub dărâmături? Un semnal sonor puternic și o lumină SOS îi ajută pe alții să te găsească.""",
    "hr": """Način rada Potres, obnovljen:
• Kartice Tijekom potresa i Nakon potresa: najprije sagni se, pokrij se, drži se, a zatim jasni koraci kad se tlo smiri.
• „Na sigurnom sam” i „Trebam pomoć” jednim dodirom pišu poruku tvojim kontaktima za hitne slučajeve, s tvojom lokacijom ako želiš. Ti je provjeriš i pošalješ iz aplikacije Poruke.
• Plan za hitne slučajeve: do 5 kontakata i dva mjesta okupljanja, spremljeni samo na tvom iPhoneu.
• Nova mjesta: visoka zgrada i blizu obale.
• Popis za nakon potresa, od ozljeda do plina, i kako nazvati hitne službe tipkama iPhonea.
• Ispod ruševina? Glasan zvučni signal i SOS svjetlo pomažu da te pronađu.""",
}

PROMO = {
    "en-US": EN_PROMO,
    "en-GB": EN_PROMO,
    "en-AU": EN_PROMO,
    "tr": "Deprem Modu'nda yeni: yakınlarınıza tek dokunuşla haber verin, sarsıntıdan sonra adım adım ne yapacağınızı görün, mahsur kalırsanız sinyal verin. Odanızı tarayın.",
    "es-MX": "Nuevo en el Modo Sismo: avisa a los tuyos con un toque, sigue pasos claros después del sismo y emite señales si no puedes salir. Escanea tu cuarto y ve dónde protegerte.",
    "fr-FR": "Nouveau dans le Mode Séisme : prévenez vos proches d'un geste, suivez des étapes claires après les secousses et signalez-vous sous des décombres. Scannez votre pièce.",
    "pt-BR": "Novo no Modo Terremoto: avise os seus com um toque, siga passos claros depois do tremor e emita sinais se não conseguir sair. Escaneie o cômodo e ache onde se proteger.",
    "it": "Novità nella Modalità Terremoto: avvisa i tuoi cari con un tocco, segui passi chiari dopo la scossa e lancia un segnale se non riesci a uscire. Scansiona la stanza.",
    "el": "Νέο στη Λειτουργία Σεισμού: ενημέρωσε τους δικούς σου με ένα άγγιγμα, ακολούθησε σαφή βήματα μετά τη δόνηση και δώσε σήμα αν εγκλωβιστείς. Σάρωσε το δωμάτιό σου.",
    "id": "Baru di Mode Gempa: kabari keluarga dengan sekali ketuk, ikuti langkah jelas setelah guncangan, dan beri sinyal jika terjebak. Pindai ruangan, temukan tempat berlindung.",
    "ja": "地震モードが進化。ワンタップで家族に無事を知らせ、揺れが収まった後の行動を順番に確認し、閉じ込められたら音と光で合図できます。部屋をスキャンして身を守る場所も見つけましょう。",
    "ko": "지진 모드가 새로워졌어요. 한 번의 탭으로 가족에게 안전을 알리고, 흔들림이 멈춘 뒤 할 일을 차례로 확인하고, 갇혔을 땐 소리와 불빛으로 신호를 보내세요. 방을 스캔해 몸을 보호할 곳도 찾아 두세요.",
    "zh-Hant": "地震模式全新升級：一點就向家人報平安，搖晃停止後依步驟行動，受困時用聲音和燈光發出訊號。也能掃描房間，找出可以掩護的位置。",
    "th": "ใหม่ในโหมดแผ่นดินไหว: แจ้งครอบครัวว่าปลอดภัยในแตะเดียว ทำตามขั้นตอนหลังหยุดสั่น และส่งสัญญาณหากติดอยู่ สแกนห้องเพื่อหาที่หลบภัย",
    "he": "חדש במצב רעידת אדמה: עדכנו את הקרובים בהקשה אחת, עקבו אחרי צעדים ברורים אחרי הרעידה ואותתו אם נלכדתם. סרקו את החדר ומצאו היכן לתפוס מחסה.",
    "ar-SA": "جديد في وضع الزلزال: طمئن أحبّاءك بنقرة واحدة، واتبع خطوات واضحة بعد الاهتزاز، وأرسل إشارة إن كنت عالقًا. امسح غرفتك لتعرف أين تحتمي.",
    "ro": "Nou în Modul Cutremur: anunță-ți apropiații cu o atingere, urmează pași clari după seism și semnalizează dacă nu poți ieși. Scanează camera și află unde te adăpostești.",
    "hr": "Novo u načinu rada Potres: javi svojima jednim dodirom, prati jasne korake nakon potresa i daj signal ako ne možeš van. Skeniraj sobu i pronađi gdje se zaštititi.",
}

PROMO_LIMIT = 170
NOTES_LIMIT = 4000


def main() -> None:
    locales = sorted(p.name for p in METADATA.iterdir() if p.is_dir())
    assert set(locales) == set(NOTES) == set(PROMO), (set(locales) ^ set(NOTES), set(locales) ^ set(PROMO))
    for locale in locales:
        notes, promo = NOTES[locale].strip(), PROMO[locale].strip()
        assert len(promo) <= PROMO_LIMIT, (locale, len(promo))
        assert len(notes) <= NOTES_LIMIT, (locale, len(notes))
        (METADATA / locale / "release_notes.txt").write_text(notes + "\n", encoding="utf-8")
        (METADATA / locale / "promotional_text.txt").write_text(promo + "\n", encoding="utf-8")
        print(f"{locale:8} promo {len(promo):3}/170  notes {len(notes):4}/4000")


if __name__ == "__main__":
    main()
