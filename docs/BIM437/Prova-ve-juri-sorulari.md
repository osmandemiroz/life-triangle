# SafeZone AR için prova ve jüri soruları

Hedef süre 6 dakika 50 saniye. Geçişler ve duraklamalar için 70 saniye kalıyor. Dördüncü slayta 1:50’de, kitaplık sonuçlarına 4:10’da, kapanışa 6:00’da geç. Gecikirsen bileşen adlarını tek tek okumadan iki motorun görevini anlat.

## 1. Açılış (0:00–0:20)

Yatağınızın yanındaki kitaplığı duvara sabitlemekle yerini değiştirmek arasında nasıl karar verirsiniz? Ben Osman Demiröz. SafeZone AR ile bu soruyu odanın kendi ölçülerini kullanarak araştırdım.

## 2. Sorun ve özgün katkı (0:20–1:05)

Soldaki örnekte kullanıcı masanın sağlamlığını doğruluyor. Sağdaki planda ise aynı odanın tehlike alanlarını görüyoruz. Bir masa sağlam olsa bile yanındaki dolap devrildiğinde masanın bulunduğu alana ulaşabilir.

Bu nedenle iki soruyu aynı oda modeliyle ele aldım. Hangi korunma adaylarını elemek gerekir? Bir eşyayı sabitlersek ya da taşırsak sonuç nasıl değişir? Uygulamanın özgün katkısı, bu iki değerlendirmeyi aynı ölçülerle yapabilmesi.

## 3. Proje yönetimi (1:05–1:50)

Projeyi üç teslimat üzerinden yönettim. İlk hedef, taramayı tekrar kullanılabilir bir oda modeline dönüştürmekti. Örnek odalar sayesinde her denemede yeniden tarama yapmadan çalışabildim.

İkinci adımda geometri kontrolleriyle hareket simülasyonunu ayırdım. Son aşamada yazılım testleri ve senaryo karşılaştırmalarını ayrı değerlendirdim. Raporda 12 Ekim tarihli koşuda 56 birim testi geçti. Bu sayı, mobilyanın gerçek bir depremde nasıl davranacağını doğrulamıyor.

## 4. C4 bağlam ve konteynerler (1:50–2:35)

Üstteki sistem bağlamında kullanıcı, evindeki tehlikeleri değerlendirmek isteyen kişi. Alt diyagramda sistemin içine bakıyoruz. Oda taraması ve hesaplamalar iOS uygulamasında gerçekleşiyor. SwiftData, oda bilgilerini ve kullanıcı doğrulamalarını cihazda saklıyor.

Bu tasarımın iki nedeni var. Ev planı gibi özel verileri bir sunucuya göndermek gerekmiyor. Ayrıca kullanıcı bağlantı olmadan da kayıtlı odasını inceleyebiliyor. Buradaki kapsam tezdeki oda analizi.

## 5. C4 bileşenleri (2:35–3:15)

Şemayı soldan sağa okuyalım. RoomPlan taramasını ve kullanıcının verdiği bilgileri ortak bir oda modeline dönüştürüyorum. Üstteki motor, tehlike alanıyla kesişen korunma adaylarını eliyor. Alttaki motor ise eşyalara hareket uygulayıp sonuçları puanlıyor.

İkisi de kullanıcı arayüzünden bağımsız çalışıyor. Böylece aynı odayı tekrar girdi olarak kullanabiliyor ve bir motoru değiştirirken diğerini ayrı sınayabiliyorum.

## 6. Yöntem (3:15–4:10)

Solda şiddeti seçiyoruz. Buradaki Roma rakamları, odadaki sarsıntı şiddetini gösteriyor. Depremin büyüklüğünü göstermiyor. Her senaryoda yirmi farklı yapay hareket kaydı kullanıyorum. Model eşyanın kaymasını, sallanmasını veya devrilmesini hesaplıyor.

Aynı girdiyle aynı sonucu alabilmek için rastgele sayıların başlangıç değerlerini sabitliyorum. Puan hem olayın kaç kez gerçekleştiğine hem de olası zarara bağlı. Örneğin kitaplığı taşıdığımda devrilme davranışı benzer kalsa bile yatağa ulaşma ihtimali değişebilir.

## 7. Deney sonuçları (4:10–5:10)

Başta sorduğum soruya dönelim. Altı katlı bir binanın üçüncü katındaki örnek yatak odasında, dokuz şiddetindeki yirmi denemenin on dokuzunda kitaplık devrildi. Başlangıç puanı 73 oldu.

Ağır eşyaları alt raflara almak puanı 59’a, kitaplığı yataktan uzağa taşımak 52’ye düşürdü. En büyük düşüşü duvara sabitleme sağladı. Puan 16’ya indi ve tehlike sınıfı çok yüksekten düşüğe geçti.

Bu değerler yalnızca bu oda ve varsayımlar için geçerli. On dokuz bölü yirmiyi gerçek hayattaki bir devrilme olasılığı olarak yorumlayamayız.

## 8. Riskler ve kısıtlar (5:10–6:00)

Üç temel risk var. Birincisi, tarama bir masayı tanısa bile sağlamlığını ölçemiyor. Kullanıcının doğrulamadığı bir masayı korunma adayı olarak önermiyorum. Canlı tarama için de LiDAR destekli cihaz gerekiyor.

İkincisi, gerçek mobilya esneyebilir ve içindekiler hareket edebilir. Model bu ayrıntıları tam karşılamıyor. Sonuçları sarsma tablası verileriyle karşılaştırmak gerekiyor. Üçüncüsü, yanlış güven hissi. Uygulamanın kapsamı görünür eşyalarla sınırlı. Binanın dayanımı konusunda karar vermiyor.

## 9. Yaygın etki ve kapanış (6:00–6:50)

Projenin katkısı, evde hangi önleme öncelik verileceğini somut bir örnek üzerinden tartışabilmek. Kitaplık örneğinde üç seçenek arasında sabitleme öne çıktı. Başka bir odada aynı sıralamayı varsaymıyorum.

Birleşmiş Milletlerin 11.5 hedefi afet kaynaklı can kayıplarını, etkilenen kişi sayısını ve ekonomik kayıpları azaltmayı amaçlıyor. Projem bu hedefe evde hazırlık açısından katkı sunmayı amaçlıyor. Etkiyi ölçmek için ailelerin önerilen önlemlerden kaçını gerçekten uyguladığını bir takip çalışmasında incelemek isterim. Teşekkür ederim, sorularınızı alabilirim.

## Jürinin sorabileceği sorular
     
**Neden 20 deneme?** Tek hareket kaydı, devrilmenin sarsıntıya duyarlılığını göstermez. Yirmi deneme, bu prototipte farklı girdileri karşılaştırmak için seçildi. Sayının yeterli olduğunu göstermek için daha büyük örneklemlerde sonuçların kararlılığını incelemek gerekir.

**73 puan ne anlama geliyor?** Tezdeki formül 100 × √(olay sıklığı) × sonuç katsayısı. Sıklık, simülasyondaki olaylara dayanıyor. Sonuç katsayısı ise olası zararı temsil ediyor. 73 puan yüzde 73 yaralanma olasılığı anlamına gelmiyor.

**Şiddet IX, 9 büyüklüğünde deprem mi?** Hayır. Burada Modified Mercalli ölçeğiyle belirli bir konumdaki sarsıntı şiddetini ifade ediyorum. Büyüklük, depremin kaynağıyla ilgili farklı bir ölçü.

**Masa nasıl eleniyor?** Kullanıcının sağlamlığını doğruladığı masanın kapladığı alanı, yakındaki tehlike alanlarıyla karşılaştırıyorum. Ayırıcı Eksen Teoremi ile kesişme kontrolü yapıyorum. Alanlar çakışıyorsa aday eleniyor.

**Neden LiDAR gerekiyor?** RoomPlan ile oda ve eşya geometrisini elde etmek için kullanıyorum. Örnek odalar analizi göstermeye yarıyor. Donanım doğrulaması için farklı gerçek odalarda ölçüleri karşılaştırmak gerekiyor.

**56 testin tamamı geçtiyse eksik olan ne?** Rapordaki sonuç yazılım birim testlerine ait. Simülasyon için örnek senaryolar çalıştırıldı. Fiziksel geçerlilik için aynı eşya, zemin ve hareket kaydıyla sarsma tablası sonuçlarını karşılaştırmak gerekir.

**Özgün katkıyı nasıl ölçersin?** Bir gruba standart kontrol listesi, diğerine oda bazlı analiz sunarak hangi tehlikeleri fark ettiklerini ve daha sonra hangi önlemleri uyguladıklarını karşılaştırırım. Bu, önerilen takip çalışmasıdır.

**Neden C4’ün üç seviyesini gösterdin?** Bağlam kullanıcıyı, konteynerler uygulama ve yerel depoyu, bileşenler ise analiz sorumluluklarını açıklıyor. Veri sınıflarıyla ilgili soru gelirse raporun 2.8 bölümündeki Şekil 8’de ScannedSpace ilişkilerini gösterebilirim.

