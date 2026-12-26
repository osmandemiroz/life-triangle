#!/usr/bin/env python3
"""The "Earthquake-Ready New Year" In-App Event: every App Store text, its dates, and its settings.

`python3 event_new_year_2027.py` checks the texts against Apple's limits. The dates and the link must
match `SeasonalEvent.newYear2027` in the app (its unit tests hold the same values).

Rules from developer.apple.com/app-store/in-app-events: the name is the event's own name in title case,
not a call to action, and doesn't repeat the badge ("Challenge"); no prices, no "best" or "#1"; the text
is about the event, not the app.
"""

LIMITS = {"name": 30, "shortDescription": 50, "longDescription": 120}

EVENT = {
    "referenceName": "Earthquake-Ready New Year 2027",
    "badge": "CHALLENGE",
    "deepLink": "safezonear://event/new-year-2027",
    "purchaseRequirement": "NO_COST_ASSOCIATED",
    "primaryLocale": "en-US",
    "priority": "HIGH",
    "purpose": "ATTRACT_NEW_USERS",
}
SCHEDULE = {
    "publishStart": "2027-01-01T08:00:00Z",
    "eventStart": "2027-01-04T08:00:00Z",
    "eventEnd": "2027-02-01T08:00:00Z",
}

# locale: (name, short description, long description)
TEXT = {
    "en-US": ("Earthquake-Ready New Year",
              "Shake-test a room, fix a hazard, run a drill",
              "Four weeks, three steps: test your room in the simulator, secure what could fall, and practice Drop, Cover, Hold On."),
    "en-GB": ("Earthquake-Ready New Year",
              "Shake-test a room, fix a hazard, run a drill",
              "Four weeks, three steps: test your room in the simulator, secure what could fall, and practise Drop, Cover, Hold On."),
    "en-AU": ("Earthquake-Ready New Year",
              "Shake-test a room, fix a hazard, run a drill",
              "Four weeks, three steps: test your room in the simulator, secure what could fall, and practise Drop, Cover, Hold On."),
    "tr": ("Depreme Hazır Yeni Yıl",
           "Odanızı test edin, eşya sabitleyin, tatbikat yapın",
           "Dört hafta, üç adım: odanızı simülatörde sarsın, düşebilecek bir eşyayı sabitleyin, Çök-Kapan-Tutun tatbikatı yapın."),
    "ja": ("地震にそなえる新年の防災",
           "部屋の揺れテスト、家具の固定、訓練に挑戦",
           "4週間で3ステップ：自分の部屋をシミュレーターで揺らし、倒れそうな物を固定し、「まず低く・頭を守り・動かない」を練習しましょう。"),
    "es-MX": ("Año Nuevo Listo para un Sismo",
              "Prueba tu cuarto, asegura algo y haz el simulacro",
              "Cuatro semanas, tres pasos: sacude tu cuarto en el simulador, asegura algo que pueda caer y haz el simulacro."),
    "it": ("Anno Nuovo Pronti al Terremoto",
           "Testa una stanza, fissa un mobile, esercitati",
           "Quattro settimane, tre passi: scuoti la tua stanza nel simulatore, fissa ciò che può cadere e fai l'esercitazione."),
    "el": ("Νέα Χρονιά Έτοιμοι για Σεισμό",
           "Δοκίμασε δωμάτιο, στερέωσε έπιπλα, κάνε άσκηση",
           "Τέσσερις εβδομάδες, τρία βήματα: δοκίμασε το δωμάτιό σου στον προσομοιωτή, στερέωσε έπιπλα, κάνε την άσκηση."),
    "id": ("Tahun Baru Siaga Gempa",
           "Uji ruangan, amankan perabot, lakukan latihan",
           "Empat minggu, tiga langkah: guncang ruangan Anda di simulator, amankan benda yang bisa jatuh, lalu lakukan latihan."),
    "zh-Hant": ("新年居家防震準備",
                "測試房間、固定家具、完成一次地震演練",
                "四週三步驟：在模擬器中搖晃自己的房間、固定可能掉落的物品，並練習趴下、掩護、穩住。"),
    "ro": ("An Nou Pregătit de Cutremur",
           "Testează o cameră, fixează mobila, fă exercițiul",
           "Patru săptămâni, trei pași: testează-ți camera în simulator, fixează ce ar putea cădea și fă exercițiul."),
    "hr": ("Nova godina, spremni za potres",
           "Testiraj sobu, osiguraj namještaj, vježbaj",
           "Četiri tjedna, tri koraka: protresi svoju sobu u simulatoru, osiguraj ono što bi moglo pasti i napravi vježbu."),
    "ko": ("지진에 대비하는 새해",
           "방을 테스트하고, 가구를 고정하고, 훈련해 보세요",
           "4주 동안 세 단계: 시뮬레이터로 내 방을 흔들어 보고, 떨어질 수 있는 물건을 고정하고, 엎드리기·가리기·붙잡기를 연습하세요."),
    "th": ("ปีใหม่พร้อมรับแผ่นดินไหว",
           "ทดสอบห้อง ยึดเฟอร์นิเจอร์ แล้วฝึกซ้อม",
           "สี่สัปดาห์ สามขั้นตอน: เขย่าห้องของคุณในเครื่องจำลอง ยึดของที่อาจตกหล่น และฝึกหมอบ ป้อง เกาะ"),
    "he": ("שנה חדשה, מוכנים לרעידת אדמה",
           "בדקו חדר, קבעו רהיט ובצעו תרגיל",
           "ארבעה שבועות, שלושה צעדים: הרעידו את החדר שלכם בסימולטור, קבעו מה שעלול ליפול ובצעו את התרגיל."),
    "ar-SA": ("عام جديد مستعد للزلازل",
              "اختبر غرفة، وثبّت الأثاث، ونفّذ التمرين",
              "أربعة أسابيع وثلاث خطوات: هزّ غرفتك في المحاكي، وثبّت ما قد يسقط، وتدرّب على انخفض، احتمِ، تمسّك."),
    "fr-FR": ("Nouvel An paré aux séismes",
              "Testez une pièce, fixez un meuble, exercez-vous",
              "Quatre semaines, trois étapes : secouez votre pièce dans le simulateur, fixez ce qui peut tomber et exercez-vous."),
    "pt-BR": ("Ano Novo Pronto para Terremoto",
              "Teste um cômodo, prenda um móvel e treine",
              "Quatro semanas, três passos: balance seu cômodo no simulador, prenda o que pode cair e faça o treino."),
}


# The days people read, for What's New (App Store Connect holds the exact hours in SCHEDULE).
DAYS = {
    "en-US": "January 4–31", "en-GB": "4–31 January", "en-AU": "4–31 January", "tr": "4–31 Ocak",
    "ja": "1月4日〜31日", "es-MX": "4–31 de enero", "it": "4–31 gennaio", "el": "4–31 Ιανουαρίου",
    "id": "4–31 Januari", "zh-Hant": "1月4日至31日", "ro": "4–31 ianuarie", "hr": "4. – 31. siječnja",
    "ko": "1월 4일~31일", "th": "4–31 มกราคม", "he": "4–31 בינואר", "ar-SA": "4–31 يناير",
    "fr-FR": "4–31 janvier", "pt-BR": "4–31 de janeiro",
}


def whats_new_line(locale):
    """The event as one line of What's New: name (days): what it is."""
    name, short, _ = TEXT[locale]
    wide = locale in ("ja", "zh-Hant")
    colon = "：" if wide else " : " if locale == "fr-FR" else ": "
    days = f"（{DAYS[locale]}）" if wide else f" ({DAYS[locale]})"
    first = short if wide else short[0].lower() + short[1:]
    return f"{name}{days}{colon}{first}{'。' if wide else '' if locale == 'th' else '.'}"


def localization(locale):
    return dict(zip(LIMITS, TEXT[locale]))


def problems():
    found = []
    for locale in TEXT:
        for field, text in localization(locale).items():
            if len(text) > LIMITS[field]:
                found.append(f"{locale} {field}: {len(text)}/{LIMITS[field]}")
            if text != text.strip() or "  " in text or "!" in text or text.isupper():
                found.append(f"{locale} {field}: spacing, exclamation mark, or all capitals")
    return found


if __name__ == "__main__":
    for locale in TEXT:
        print(f"{locale:8}", *(f"{len(t):3}/{m}" for t, m in zip(TEXT[locale], LIMITS.values())), "", TEXT[locale][0])
    bad = problems()
    print(*bad, sep="\n") if bad else print(f"{len(TEXT)} locales, all within Apple's limits")
    raise SystemExit(bool(bad))
