"""Store text for version 1.0.27 (SafeZone Pro plans: subscriptions and lifetime, for one person or a family).

- description.txt: the SafeZone Pro paragraph no longer calls Pro a one-time purchase. It names the
  plans, the free trial and the auto-renewal terms. Prices are never written here: the App Store shows
  each storefront's own prices.
- release_notes.txt (What's New) and promotional_text.txt (max 170 characters).

The path to the plans uses the app's own "Settings" string in each language (Localizable.xcstrings).
Run: python3 fastlane/aso/release_1_0_27.py
"""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
METADATA = ROOT / "fastlane" / "metadata"
CATALOG = ROOT / "life-triangle" / "Resources" / "Localizable.xcstrings"

# Store locale -> app language in the string catalog.
APP_LANG = {
    "en-US": "en", "en-GB": "en", "en-AU": "en", "tr": "tr", "es-MX": "es", "fr-FR": "fr", "ja": "ja",
    "ko": "ko", "zh-Hant": "zh-Hant", "ar-SA": "ar", "he": "he", "el": "el", "hr": "hr", "id": "id",
    "it": "it", "pt-BR": "pt-BR", "ro": "ro", "th": "th",
}

# The sentence each description used to end its SafeZone Pro paragraph with, and its replacement.
PRO_SENTENCE = {
    "en": (
        "SafeZone Pro is a one-time purchase that brings them to every room in your home, shared with your Apple family.",
        "SafeZone Pro brings them to every room: a monthly or yearly subscription (yearly starts with a 7-day trial for new subscribers) or a one-time lifetime purchase, for you alone or your whole family through Family Sharing. Subscriptions renew automatically until canceled in your Apple Account settings.",
    ),
    "tr": (
        "SafeZone Pro, bunları evinizdeki tüm odalara getiren tek seferlik bir satın almadır ve Aile Paylaşımı ile Apple ailenizle paylaşılır.",
        "SafeZone Pro bunları tüm odalara getirir: aylık veya yıllık abonelik (yıllık plan yeni aboneler için 7 günlük denemeyle başlar) ya da tek seferlik ömür boyu satın alma; yalnızca sizin için veya Aile Paylaşımı ile tüm aileniz için. Abonelikler, Apple Hesabı ayarlarınızdan iptal edilene kadar otomatik olarak yenilenir.",
    ),
    "es-MX": (
        "SafeZone Pro es una compra única que los lleva a todos los cuartos de tu casa y se comparte con tu familia a través de En familia.",
        "SafeZone Pro los lleva a todos los cuartos: una suscripción mensual o anual (la anual empieza con una prueba de 7 días para nuevos suscriptores) o una compra única de por vida, para ti o para toda tu familia con En familia. Las suscripciones se renuevan automáticamente hasta que las canceles en la configuración de tu Cuenta de Apple.",
    ),
    "fr-FR": (
        "SafeZone Pro est un achat unique qui les étend à toutes les pièces de votre logement, et il est partagé via le Partage familial.",
        "SafeZone Pro les étend à toute la maison : abonnement mensuel ou annuel (l'annuel commence par 7 jours d'essai) ou achat unique à vie, pour vous ou votre famille via le Partage familial. Renouvellement automatique jusqu'à résiliation dans votre compte Apple.",
    ),
    "ja": (
        "SafeZone Proは買い切りの購入で、これらの機能を家中のすべての部屋で利用でき、ファミリー共有で家族とも共有できます。",
        "SafeZone Proなら、これらの機能を家中のすべての部屋で使えます。月額・年額のサブスクリプション（年額プランは新規登録者向けに7日間のトライアル付き）か買い切りから選べ、自分だけでもファミリー共有で家族全員でも利用できます。サブスクリプションはApple Accountの設定でキャンセルするまで自動更新されます。",
    ),
    "ko": (
        "SafeZone Pro는 한 번만 구매하면 집 안의 모든 방에서 이 기능을 쓸 수 있고, 가족 공유로 가족과 함께 사용할 수 있어요.",
        "SafeZone Pro로 집 안의 모든 방에서 이 기능을 쓸 수 있어요. 월간·연간 구독(연간 플랜은 신규 구독자에게 7일 체험 제공) 또는 평생 이용권 1회 구매 중에서 고를 수 있고, 나만 쓰거나 가족 공유로 가족 모두와 함께 쓸 수 있어요. 구독은 Apple 계정 설정에서 취소할 때까지 자동으로 갱신돼요.",
    ),
    "zh-Hant": (
        "SafeZone Pro 為一次性購買，可將這些功能延伸到家中每個房間，並透過「家人共享」與家人共用。",
        "SafeZone Pro 可將這些功能延伸到家中每個房間：可選月繳或年繳訂閱（年繳方案為新訂閱者提供 7 天試用），或一次付清的終身方案，自己使用或透過「家人共享」與家人共用皆可。訂閱會自動續訂，直到你在 Apple 帳號設定中取消。",
    ),
    "ar-SA": (
        "SafeZone Pro عملية شراء لمرة واحدة توفّر هذه الميزات لكل غرف منزلك، وتُشارَك مع عائلتك عبر المشاركة العائلية.",
        "ويوفّر SafeZone Pro هذه الميزات لكل غرف منزلك: اشتراك شهري أو سنوي (تبدأ الخطة السنوية بفترة تجربة 7 أيام للمشتركين الجدد) أو شراء لمرة واحدة مدى الحياة، لك وحدك أو لعائلتك كلها عبر المشاركة العائلية. تتجدد الاشتراكات تلقائيًا حتى تلغيها من إعدادات حساب Apple.",
    ),
    "he": (
        "SafeZone Pro היא רכישה חד-פעמית שמרחיבה אותם לכל החדרים בבית, ומשותפת עם המשפחה דרך שיתוף משפחתי.",
        "SafeZone Pro מרחיבה אותם לכל החדרים בבית: מינוי חודשי או שנתי (המסלול השנתי מתחיל בתקופת ניסיון של 7 ימים למנויים חדשים) או רכישה חד-פעמית לכל החיים, רק בשבילכם או לכל המשפחה דרך שיתוף משפחתי. המינויים מתחדשים אוטומטית עד שמבטלים אותם בהגדרות חשבון Apple.",
    ),
    "el": (
        "Το SafeZone Pro είναι μια εφάπαξ αγορά που τα φέρνει σε κάθε δωμάτιο του σπιτιού σου και μοιράζεται με την οικογένειά σου μέσω της Οικογενειακής κοινής χρήσης.",
        "Το SafeZone Pro τα φέρνει σε κάθε δωμάτιο: μηνιαία ή ετήσια συνδρομή (η ετήσια ξεκινά με δοκιμή 7 ημερών) ή εφάπαξ αγορά εφ' όρου ζωής, για σένα ή όλη την οικογένεια μέσω της Οικογενειακής κοινής χρήσης. Αυτόματη ανανέωση έως την ακύρωση από τον λογαριασμό Apple.",
    ),
    "hr": (
        "SafeZone Pro jednokratna je kupnja koja ih donosi u svaku sobu tvog doma, a s obitelji se dijeli putem značajke Dijeljenje s obitelji.",
        "SafeZone Pro ih donosi u svaku sobu: mjesečna ili godišnja pretplata (godišnja počinje 7-dnevnom probom za nove pretplatnike) ili jednokratna doživotna kupnja, za tebe ili cijelu obitelj putem značajke Dijeljenje s obitelji. Pretplate se automatski obnavljaju dok ih ne otkažeš u postavkama Apple računa.",
    ),
    "id": (
        "SafeZone Pro adalah pembelian satu kali yang menghadirkan semuanya ke setiap ruangan di rumah Anda dan dapat dibagikan melalui Berbagi Keluarga.",
        "SafeZone Pro menghadirkan semuanya ke setiap ruangan: langganan bulanan atau tahunan (paket tahunan dimulai dengan uji coba 7 hari) atau pembelian seumur hidup satu kali, untuk Anda atau seluruh keluarga melalui Berbagi Keluarga. Langganan diperpanjang otomatis hingga dibatalkan di pengaturan Akun Apple.",
    ),
    "it": (
        "SafeZone Pro è un acquisto una tantum che li estende a tutte le stanze di casa e si condivide con In famiglia.",
        "SafeZone Pro li estende a tutte le stanze: abbonamento mensile o annuale (l'annuale inizia con una prova di 7 giorni per i nuovi abbonati) o acquisto a vita una tantum, per te o per tutta la famiglia con In famiglia. Gli abbonamenti si rinnovano automaticamente finché non li disdici nelle impostazioni dell'Account Apple.",
    ),
    "pt-BR": (
        "O SafeZone Pro é uma compra única que leva tudo isso a todos os cômodos da sua casa, compartilhada pelo Compartilhamento Familiar.",
        "O SafeZone Pro leva tudo isso a todos os cômodos: assinatura mensal ou anual (a anual começa com um teste de 7 dias para novos assinantes) ou compra vitalícia única, para você ou toda a família pelo Compartilhamento Familiar. As assinaturas são renovadas automaticamente até serem canceladas nos ajustes da Conta Apple.",
    ),
    "ro": (
        "SafeZone Pro este o achiziție unică ce le aduce în fiecare cameră din casa ta și se partajează cu familia prin Partajare familială.",
        "SafeZone Pro le aduce în fiecare cameră: abonament lunar sau anual (cel anual începe cu o probă de 7 zile) ori achiziție unică pe viață, pentru tine sau toată familia prin Partajare familială. Abonamentele se reînnoiesc automat până le anulezi din setările contului Apple.",
    ),
    "th": (
        "SafeZone Pro เป็นการซื้อครั้งเดียวที่เปิดใช้ฟีเจอร์เหล่านี้กับทุกห้องในบ้าน และแชร์กับครอบครัวผ่านการแชร์กันในครอบครัว",
        "SafeZone Pro เปิดใช้ฟีเจอร์เหล่านี้กับทุกห้อง เลือกได้ทั้งสมาชิกรายเดือนหรือรายปี (แพ็กเกจรายปีเริ่มด้วยช่วงทดลองใช้ 7 วันสำหรับสมาชิกใหม่) หรือซื้อครั้งเดียวแบบตลอดชีพ ใช้คนเดียวหรือทั้งครอบครัวผ่านการแชร์กันในครอบครัว การสมัครสมาชิกจะต่ออายุอัตโนมัติจนกว่าจะยกเลิกในการตั้งค่าบัญชี Apple",
    ),
}

# What's New. {settings} is the app's "Settings" screen name in that language.
NOTES = {
    "en": """SafeZone Pro now comes in plans:
• Just for you, or for your whole family: a Family plan is shared with up to 5 family members through Family Sharing.
• Pay monthly, yearly or once. Yearly plans start with a 7-day trial for new subscribers.
• See your plan, and manage or cancel a subscription, in {settings} > SafeZone Pro.
• Already bought SafeZone Pro? It stays yours. There's nothing to do.
Earthquake Mode, protection spots, the drill and the guides never need a purchase.""",
    "tr": """SafeZone Pro artık planlarla geliyor:
• Yalnızca sizin için ya da tüm aileniz için: Aile planı, Aile Paylaşımı ile en fazla 5 aile üyesiyle paylaşılır.
• Aylık, yıllık ya da tek seferlik ödeyin. Yıllık planlar yeni aboneler için 7 günlük denemeyle başlar.
• Planınızı görmek, aboneliğinizi yönetmek veya iptal etmek için: {settings} > SafeZone Pro.
• SafeZone Pro'yu daha önce satın aldınız mı? Sizde kalır, hiçbir şey yapmanız gerekmez.
Deprem Modu, korunma noktaları, tatbikat ve rehberler hiçbir zaman satın alma gerektirmez.""",
    "es-MX": """SafeZone Pro ahora tiene planes:
• Solo para ti o para toda tu familia: el plan Familia se comparte con hasta 5 familiares a través de En familia.
• Paga cada mes, cada año o una sola vez. Los planes anuales empiezan con una prueba de 7 días para nuevos suscriptores.
• Consulta tu plan y gestiona o cancela tu suscripción en {settings} > SafeZone Pro.
• ¿Ya compraste SafeZone Pro? Sigue siendo tuyo, no tienes que hacer nada.
El Modo Sismo, los puntos de protección, el simulacro y las guías nunca requieren una compra.""",
    "fr-FR": """SafeZone Pro se décline désormais en formules :
• Pour vous seul ou pour toute votre famille : la formule Famille est partagée avec jusqu'à 5 membres de votre famille grâce au Partage familial.
• Payez chaque mois, chaque année ou une seule fois. Les formules annuelles commencent par 7 jours d'essai pour les nouveaux abonnés.
• Consultez votre formule, gérez ou résiliez votre abonnement dans {settings} > SafeZone Pro.
• Vous avez déjà acheté SafeZone Pro ? Il reste à vous, sans rien à faire.
Le Mode Séisme, les points de protection, l'exercice et les guides ne demandent jamais d'achat.""",
    "ja": """SafeZone Proにプランが登場しました：
• 自分だけでも、家族みんなでも。ファミリープランはファミリー共有で最大5人の家族と共有できます。
• 月額・年額・買い切りから選べます。年額プランは新規登録者向けに7日間のトライアル付きです。
• プランの確認、サブスクリプションの管理やキャンセルは「{settings}」>「SafeZone Pro」から行えます。
• すでにSafeZone Proを購入済みの方は、そのままお使いいただけます。手続きは不要です。
地震モード、身を守る場所、訓練、ガイドは引き続き購入なしで使えます。""",
    "ko": """SafeZone Pro에 플랜이 생겼어요:
• 나만 쓰거나 가족 모두와 함께: 가족 플랜은 가족 공유로 최대 5명의 가족과 공유돼요.
• 월간, 연간 또는 1회 결제 중에서 고르세요. 연간 플랜은 신규 구독자에게 7일 체험으로 시작돼요.
• 플랜 확인과 구독 관리·취소는 {settings} > SafeZone Pro에서 할 수 있어요.
• 이미 SafeZone Pro를 구매하셨나요? 그대로 계속 쓸 수 있고, 따로 할 일은 없어요.
지진 모드, 대피 위치, 훈련, 가이드는 계속 구매 없이 쓸 수 있어요.""",
    "zh-Hant": """SafeZone Pro 推出多種方案：
• 自己使用或全家共用：家庭方案可透過「家人共享」與最多 5 位家人共用。
• 可選擇月繳、年繳或一次付清。年繳方案為新訂閱者提供 7 天試用。
• 在「{settings}」>「SafeZone Pro」查看方案、管理或取消訂閱。
• 已經購買過 SafeZone Pro？你可以繼續使用，不需要做任何事。
地震模式、避難點、演練與指南依然無須購買即可使用。""",
    "ar-SA": """يتوفر SafeZone Pro الآن بخطط مختلفة:
• لك وحدك أو لعائلتك كلها: تُشارَك الخطة العائلية مع ما يصل إلى 5 من أفراد العائلة عبر المشاركة العائلية.
• ادفع شهريًا أو سنويًا أو مرة واحدة. تبدأ الخطط السنوية بفترة تجربة لمدة 7 أيام للمشتركين الجدد.
• اعرض خطتك وأدِر اشتراكك أو ألغِه من {settings} > SafeZone Pro.
• اشتريت SafeZone Pro من قبل؟ يبقى لك، ولا داعي لأي إجراء.
ولا يتطلب وضع الزلزال وأماكن الاحتماء والتمرين والأدلة أي شراء.""",
    "he": """ל-SafeZone Pro יש עכשיו מסלולים:
• רק בשבילכם או לכל המשפחה: המסלול המשפחתי משותף עם עד 5 בני משפחה דרך שיתוף משפחתי.
• משלמים חודשי, שנתי או פעם אחת. המסלולים השנתיים מתחילים בתקופת ניסיון של 7 ימים למנויים חדשים.
• אפשר לראות את המסלול, לנהל או לבטל מינוי ב{settings} > SafeZone Pro.
• כבר קניתם את SafeZone Pro? הוא נשאר שלכם, ואין צורך לעשות דבר.
מצב רעידת אדמה, נקודות המחסה, התרגיל והמדריכים לא דורשים רכישה.""",
    "el": """Το SafeZone Pro έχει πλέον προγράμματα:
• Μόνο για σένα ή για όλη την οικογένεια: το Οικογενειακό πρόγραμμα μοιράζεται με έως 5 μέλη της οικογένειας μέσω της Οικογενειακής κοινής χρήσης.
• Πλήρωσε μηνιαία, ετήσια ή μία φορά. Τα ετήσια προγράμματα ξεκινούν με δοκιμή 7 ημερών για νέους συνδρομητές.
• Δες το πρόγραμμά σου και διαχειρίσου ή ακύρωσε τη συνδρομή στις {settings} > SafeZone Pro.
• Έχεις ήδη αγοράσει το SafeZone Pro; Παραμένει δικό σου, χωρίς να χρειάζεται να κάνεις κάτι.
Η Λειτουργία Σεισμού, τα σημεία προστασίας, η άσκηση και οι οδηγοί δεν απαιτούν ποτέ αγορά.""",
    "hr": """SafeZone Pro sada dolazi u planovima:
• Samo za tebe ili za cijelu obitelj: obiteljski plan dijeli se s do 5 članova obitelji putem značajke Dijeljenje s obitelji.
• Plaćaj mjesečno, godišnje ili jednokratno. Godišnji planovi počinju 7-dnevnom probom za nove pretplatnike.
• Plan vidiš, a pretplatom upravljaš ili je otkazuješ ovdje: {settings} > SafeZone Pro.
• Već imaš SafeZone Pro? Ostaje tvoj i ne trebaš ništa poduzimati.
Način rada Potres, mjesta zaštite, vježba i vodiči nikad ne zahtijevaju kupnju.""",
    "id": """SafeZone Pro kini hadir dalam beberapa paket:
• Untuk Anda sendiri atau seluruh keluarga: paket Keluarga dibagikan ke hingga 5 anggota keluarga melalui Berbagi Keluarga.
• Bayar bulanan, tahunan, atau sekali saja. Paket tahunan dimulai dengan uji coba 7 hari untuk pelanggan baru.
• Lihat paket Anda, kelola, atau batalkan langganan di {settings} > SafeZone Pro.
• Sudah membeli SafeZone Pro? Tetap milik Anda, tidak perlu melakukan apa pun.
Mode Gempa, titik perlindungan, latihan, dan panduan tidak pernah memerlukan pembelian.""",
    "it": """SafeZone Pro ora ha diversi piani:
• Solo per te o per tutta la famiglia: il piano Famiglia si condivide con un massimo di 5 familiari tramite In famiglia.
• Paga ogni mese, ogni anno o una volta sola. I piani annuali iniziano con una prova di 7 giorni per i nuovi abbonati.
• Vedi il tuo piano e gestisci o disdici l'abbonamento in {settings} > SafeZone Pro.
• Hai già acquistato SafeZone Pro? Resta tuo, senza fare nulla.
Modalità Terremoto, punti di riparo, esercitazione e guide non richiedono mai un acquisto.""",
    "pt-BR": """O SafeZone Pro agora tem planos:
• Só para você ou para toda a família: o plano Família é compartilhado com até 5 familiares pelo Compartilhamento Familiar.
• Pague por mês, por ano ou uma única vez. Os planos anuais começam com um teste de 7 dias para novos assinantes.
• Veja seu plano e gerencie ou cancele a assinatura em {settings} > SafeZone Pro.
• Já comprou o SafeZone Pro? Ele continua seu, sem precisar fazer nada.
O Modo Terremoto, os pontos de proteção, o treino e os guias nunca exigem compra.""",
    "ro": """SafeZone Pro vine acum cu planuri:
• Doar pentru tine sau pentru toată familia: planul Familie se partajează cu până la 5 membri ai familiei prin Partajare familială.
• Plătești lunar, anual sau o singură dată. Planurile anuale încep cu o perioadă de probă de 7 zile pentru abonații noi.
• Îți vezi planul și îți gestionezi sau anulezi abonamentul din {settings} > SafeZone Pro.
• Ai cumpărat deja SafeZone Pro? Rămâne al tău, fără să faci nimic.
Modul Cutremur, locurile de protecție, exercițiul și ghidurile nu necesită niciodată o achiziție.""",
    "th": """SafeZone Pro มีแพ็กเกจให้เลือกแล้ว:
• ใช้คนเดียวหรือใช้ทั้งครอบครัว: แพ็กเกจครอบครัวแชร์กับสมาชิกครอบครัวได้สูงสุด 5 คนผ่านการแชร์กันในครอบครัว
• จ่ายรายเดือน รายปี หรือครั้งเดียว แพ็กเกจรายปีเริ่มด้วยช่วงทดลองใช้ 7 วันสำหรับสมาชิกใหม่
• ดูแพ็กเกจของคุณ จัดการหรือยกเลิกการสมัครสมาชิกได้ที่ {settings} > SafeZone Pro
• เคยซื้อ SafeZone Pro แล้วใช่ไหม ยังเป็นของคุณเหมือนเดิม ไม่ต้องทำอะไรเพิ่ม
โหมดแผ่นดินไหว จุดหลบภัย การฝึกซ้อม และคู่มือ ใช้ได้โดยไม่ต้องซื้อ""",
}

PROMO = {
    "en": "SafeZone Pro now has plans for you or your whole family: monthly, yearly with a 7-day trial, or lifetime. Earthquake Mode and protection spots never need a purchase.",
    "tr": "SafeZone Pro'da artık siz veya tüm aileniz için planlar var: aylık, 7 günlük denemeli yıllık ya da ömür boyu. Deprem Modu ve korunma noktaları satın alma gerektirmez.",
    "es-MX": "SafeZone Pro ahora tiene planes para ti o tu familia: mensual, anual con prueba de 7 días o de por vida. El Modo Sismo y los puntos de protección no requieren compra.",
    "fr-FR": "SafeZone Pro existe en formules pour vous ou votre famille : mensuelle, annuelle avec 7 jours d'essai, ou à vie. Le Mode Séisme ne demande aucun achat.",
    "ja": "SafeZone Proに自分用と家族用のプランが登場。月額、7日間トライアル付きの年額、買い切りから選べます。地震モードと身を守る場所は購入不要です。",
    "ko": "SafeZone Pro에 나를 위한 플랜과 가족 플랜이 생겼어요. 월간, 7일 체험이 있는 연간, 평생 이용권 중에서 고르세요. 지진 모드와 대피 위치는 구매 없이 쓸 수 있어요.",
    "zh-Hant": "SafeZone Pro 推出個人與家庭方案：月繳、附 7 天試用的年繳，或終身方案。地震模式與避難點無須購買即可使用。",
    "ar-SA": "يتوفر SafeZone Pro الآن بخطط لك أو لعائلتك: شهرية، أو سنوية مع فترة تجربة 7 أيام، أو مدى الحياة. ولا يتطلب وضع الزلزال وأماكن الاحتماء أي شراء.",
    "he": "ל-SafeZone Pro יש עכשיו מסלולים בשבילכם או לכל המשפחה: חודשי, שנתי עם ניסיון של 7 ימים, או לכל החיים. מצב רעידת אדמה ונקודות המחסה לא דורשים רכישה.",
    "el": "Το SafeZone Pro έχει προγράμματα για σένα ή όλη την οικογένεια: μηνιαίο, ετήσιο με δοκιμή 7 ημερών ή εφ' όρου ζωής. Η Λειτουργία Σεισμού δεν απαιτεί αγορά.",
    "hr": "SafeZone Pro sada ima planove za tebe ili cijelu obitelj: mjesečni, godišnji sa 7 dana probe ili doživotni. Način rada Potres ne zahtijeva kupnju.",
    "id": "SafeZone Pro kini punya paket untuk Anda atau keluarga: bulanan, tahunan dengan uji coba 7 hari, atau seumur hidup. Mode Gempa dan titik perlindungan tanpa pembelian.",
    "it": "SafeZone Pro ora ha piani per te o la tua famiglia: mensile, annuale con prova di 7 giorni o a vita. Modalità Terremoto e punti di riparo non richiedono acquisti.",
    "pt-BR": "O SafeZone Pro agora tem planos para você ou sua família: mensal, anual com teste de 7 dias ou vitalício. O Modo Terremoto e os pontos de proteção não exigem compra.",
    "ro": "SafeZone Pro are acum planuri pentru tine sau familie: lunar, anual cu 7 zile de probă sau pe viață. Modul Cutremur și locurile de protecție nu necesită achiziție.",
    "th": "SafeZone Pro มีแพ็กเกจสำหรับคุณหรือทั้งครอบครัว: รายเดือน รายปีพร้อมช่วงทดลองใช้ 7 วัน หรือตลอดชีพ โหมดแผ่นดินไหวและจุดหลบภัยใช้ได้โดยไม่ต้องซื้อ",
}


# One line about the new widgets (first shipped in 1.0.27). Names come from the widget's own catalog.
WIDGET_CATALOG = ROOT / "SafeZoneWidgets" / "Localizable.xcstrings"
WIDGET_LINE = {
    "en": "• New widgets: “{checkin}” on the Home Screen starts an “{safe}” or “{help}” text to your emergency contacts, and a Lock Screen widget opens {mode} in one tap.",
    "tr": "• Yeni widget'lar: Ana Ekran'daki “{checkin}”, acil durum kişilerinize “{safe}” veya “{help}” mesajı yazmayı başlatır; Kilit Ekranı widget'ı {mode}'nu tek dokunuşla açar.",
    "es-MX": "• Nuevos widgets: “{checkin}” en la pantalla de inicio prepara un mensaje de “{safe}” o “{help}” para tus contactos de emergencia, y un widget de la pantalla bloqueada abre el {mode} con un toque.",
    "fr-FR": "• Nouveaux widgets : « {checkin} » sur l'écran d'accueil prépare un message « {safe} » ou « {help} » pour vos contacts d'urgence, et un widget de l'écran verrouillé ouvre le {mode} d'un geste.",
    "ja": "• 新しいウィジェット：ホーム画面の「{checkin}」から緊急連絡先への「{safe}」「{help}」メッセージを作成でき、ロック画面のウィジェットから{mode}をワンタップで開けます。",
    "ko": "• 새로운 위젯: 홈 화면의 '{checkin}'으로 비상 연락처에 보낼 '{safe}' 또는 '{help}' 메시지를 바로 쓸 수 있고, 잠금 화면 위젯으로 {mode}를 한 번에 열 수 있어요.",
    "zh-Hant": "• 全新小工具：主畫面的「{checkin}」可直接撰寫給緊急聯絡人的「{safe}」或「{help}」訊息，鎖定畫面小工具則能一點開啟{mode}。",
    "ar-SA": "• أدوات جديدة: تبدأ أداة «{checkin}» على الشاشة الرئيسية رسالة «{safe}» أو «{help}» إلى جهات اتصال الطوارئ، وتفتح أداة شاشة القفل {mode} بنقرة واحدة.",
    "he": "• ווידג'טים חדשים: „{checkin}” במסך הבית מתחיל הודעת „{safe}” או „{help}” לאנשי הקשר לחירום, ווידג'ט במסך הנעילה פותח את {mode} בהקשה אחת.",
    "el": "• Νέα widget: το «{checkin}» στην οθόνη Αφετηρίας ξεκινά ένα μήνυμα «{safe}» ή «{help}» προς τις επαφές έκτακτης ανάγκης, και ένα widget στην οθόνη κλειδώματος ανοίγει τη {mode} με ένα άγγιγμα.",
    "hr": "• Novi widgeti: „{checkin}” na početnom zaslonu pokreće poruku „{safe}” ili „{help}” za tvoje kontakte za hitne slučajeve, a widget na zaključanom zaslonu otvara {mode} jednim dodirom.",
    "id": "• Widget baru: “{checkin}” di Layar Utama memulai pesan “{safe}” atau “{help}” ke kontak darurat Anda, dan widget Layar Terkunci membuka {mode} dengan sekali ketuk.",
    "it": "• Nuovi widget: “{checkin}” nella schermata Home prepara un messaggio “{safe}” o “{help}” per i tuoi contatti di emergenza, e un widget nella schermata di blocco apre la {mode} con un tocco.",
    "pt-BR": "• Novos widgets: “{checkin}” na Tela de Início inicia uma mensagem “{safe}” ou “{help}” para seus contatos de emergência, e um widget na Tela Bloqueada abre o {mode} com um toque.",
    "ro": "• Widgeturi noi: „{checkin}” de pe ecranul principal pornește un mesaj „{safe}” sau „{help}” către contactele de urgență, iar un widget pe ecranul de blocare deschide {mode} cu o atingere.",
    "th": "• วิดเจ็ตใหม่: “{checkin}” บนหน้าจอโฮมช่วยเริ่มข้อความ “{safe}” หรือ “{help}” ถึงผู้ติดต่อฉุกเฉิน และวิดเจ็ตบนหน้าจอล็อกเปิด{mode}ได้ในแตะเดียว",
}


# Where a description was already at Apple's 4000-character limit, a line is shortened to make room.
TRIMS = {
    "fr-FR": [
        ("Le scan d'une pièce nécessite un iPhone ou un iPad doté d'un scanner LiDAR, comme les modèles iPhone Pro et les modèles iPad Pro récents. Sur les autres iPhone et iPad, dessinez votre pièce à la main en deux minutes environ : mêmes points de protection, repérage des dangers et simulateur de séisme.",
         "Le scan d'une pièce nécessite un scanner LiDAR (iPhone Pro, iPad Pro récents). Ailleurs, dessinez votre pièce à la main en deux minutes environ : mêmes points de protection, repérage des dangers et simulateur de séisme."),
        ("• « Triangle de vie ou Baissez-vous, Abritez-vous, Agrippez-vous ? » : un guide sur l'idée du triangle de vie et sur les raisons pour lesquelles les services de secours enseignent Baissez-vous, Abritez-vous, Agrippez-vous",
         "• « Triangle de vie ou Baissez-vous, Abritez-vous, Agrippez-vous ? » : l'idée du triangle de vie, et pourquoi les secours enseignent Baissez-vous, Abritez-vous, Agrippez-vous"),
    ],
    "el": [
        ("Η σάρωση δωματίου απαιτεί iPhone ή iPad με σαρωτή LiDAR, όπως τα μοντέλα iPhone Pro και τα πρόσφατα μοντέλα iPad Pro. Σε άλλα iPhone και iPad σχεδίασε το δωμάτιό σου με το χέρι σε περίπου δύο λεπτά και πάρε τα ίδια σημεία προστασίας, τον έλεγχο κινδύνων και τον προσομοιωτή σεισμού.",
         "Η σάρωση απαιτεί σαρωτή LiDAR (iPhone Pro, πρόσφατα iPad Pro). Αλλιώς σχεδίασέ το με το χέρι σε δύο λεπτά και πάρε τα ίδια σημεία προστασίας, τον έλεγχο κινδύνων και τον προσομοιωτή σεισμού."),
    ],
    "ro": [
        ("Scanarea camerelor necesită un iPhone sau iPad cu scaner LiDAR, cum ar fi modelele iPhone Pro și modelele iPad Pro recente. Pe alte iPhone-uri și iPad-uri, desenează camera de mână în aproximativ două minute și primești aceleași locuri de protecție, verificarea pericolelor și simulatorul de cutremur.",
         "Scanarea necesită un scaner LiDAR (iPhone Pro, iPad Pro recente). Pe alte dispozitive, desenează camera de mână în circa două minute și primești aceleași locuri de protecție, verificarea pericolelor și simulatorul de cutremur."),
    ],
    "id": [
        ("Pemindaian ruangan memerlukan iPhone atau iPad dengan pemindai LiDAR, seperti model iPhone Pro dan model iPad Pro terbaru. Di iPhone dan iPad lain, gambar ruangan Anda secara manual dalam sekitar dua menit dan dapatkan titik perlindungan, pemeriksaan bahaya, dan simulator gempa yang sama.",
         "Pemindaian ruangan memerlukan pemindai LiDAR (iPhone Pro, iPad Pro terbaru). Di perangkat lain, gambar ruangan secara manual dalam sekitar dua menit dan dapatkan titik perlindungan, pemeriksaan bahaya, dan simulator gempa yang sama."),
    ],
}


def text_key(locale):
    return "en" if locale.startswith("en-") else locale


def main():
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))["strings"]
    settings = catalog["Settings"]["localizations"]
    widget_strings = json.loads(WIDGET_CATALOG.read_text(encoding="utf-8"))["strings"]
    problems = []
    for locale, lang in APP_LANG.items():
        key = text_key(locale)
        folder = METADATA / locale

        description = folder / "description.txt"
        text = description.read_text(encoding="utf-8")
        old, new = PRO_SENTENCE[key]
        for before, after in [(old, new)] + TRIMS.get(locale, []):
            if text.count(before) == 1:
                text = text.replace(before, after)
            elif after not in text:
                problems.append(f"{locale}: text to replace not found: {before[:40]}")
        description.write_text(text, encoding="utf-8")

        label = settings[lang]["stringUnit"]["value"]
        notes = NOTES[key].format(settings=label)
        names = {
            name: widget_strings[source]["localizations"][lang]["stringUnit"]["value"]
            for name, source in (("checkin", "Earthquake Check-In"), ("safe", "I'm Safe"), ("help", "I Need Help"), ("mode", "Earthquake Mode"))
        }
        lines = notes.split("\n")
        notes = "\n".join(lines[:-1] + [WIDGET_LINE[key].format(**names), lines[-1]])
        promo = PROMO[key]
        if len(promo) > 170:
            problems.append(f"{locale}: promotional text is {len(promo)} characters (max 170)")
        if len(notes) > 4000 or len(description.read_text(encoding="utf-8")) > 4000:
            problems.append(f"{locale}: over 4000 characters")
        for field in (notes, promo, new):
            if "$" in field or "₺" in field or "€" in field:
                problems.append(f"{locale}: a price slipped into the store text")
        (folder / "release_notes.txt").write_text(notes + "\n", encoding="utf-8")
        (folder / "promotional_text.txt").write_text(promo + "\n", encoding="utf-8")
        print(f"{locale:8} promo {len(promo):3}  notes {len(notes):4}  description {len(description.read_text(encoding='utf-8')):4}")
    if problems:
        raise SystemExit("\n".join(problems))


if __name__ == "__main__":
    main()
