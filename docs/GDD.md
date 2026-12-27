# GRAND DOMINION — Game Design Document v1.0

> **Shape History. Rule the World.**
>
> Bağımsız bir tarihsel grand strategy / simülasyon oyunu. Windows PC, Godot 4, GDScript, 2D siyasi harita, tek oyunculu. Uzun vadede yayınlanabilir, genişletilebilir ve mod destekli.

## 1. Vizyon ve oyun döngüsü

Oyuncu bir devletin toprakları kadar bütçesini, halkını, diplomasisini, ordusunu ve kurumlarını da yönetecek. Başarı yalnızca fetih değil, sürdürülebilir bir devlet inşa etmektir. Her kararın anlaşılır bir ekonomik, siyasi, diplomatik veya askeri karşılığı olmalı. Yüksek vergi gelir ve hoşnutsuzluk; uzun savaş kaynak kaybı; donanma ticaret ve deniz kontrolü; kötü diplomasi tehdit algısı; zayıf merkez ayrılıkçılık doğurabilir.

Temel döngü: **haritayı incele → bilgi topla → karar ver → zamanı ilerlet → sonucunu gör → planını değiştir.** Oyuncunun kontrolü ve kararların geri bildirimi, tekrarlanabilirliğin merkezindedir. Sadece arayüzde varmış gibi duran özellik eklenmez.

## 2. Dönem ve senaryolar

İlk ana senaryo **1444**. Dönem ilerledikçe ticaret, yönetim, savaş ve teknoloji değişebilir. Antik Çağ, Orta Çağ, 1700, 1800, 1914, 1936 ve 2026 ayrı veri/teknoloji içeren **uzun vadeli** seçeneklerdir; ilk sürümde vaat edilmez. Gelecekte alternatif tarih, rastgele başlangıç, özel senaryo oluşturucu ve kullanıcı modları değerlendirilecek.

## 3. Harita ve eyaletler

2D klasik siyasi harita; devletler, eyaletler, şehirler, başkentler, deniz bölgeleri, nehirler, dağlar, coğrafi sınırlar ve ticaret bölgeleri için genişletilebilir veri modeli. Eyalet sahipliği, nüfus, üretim, istikrar, altyapı, kültür, din, savunma ve coğrafya zaman içinde mekaniklere bağlanacak.

| Basamak | Eyalet hedefi |
| --- | ---: |
| İlk prototip | 30–50 |
| İlk oynanabilir sürüm | 150–250 |
| Genişletilmiş | 500–1.000 |
| Uzun vade | 2.000+ |

Bu sayılar geliştirme hedefi, performans garantisi değildir. Dünya kapsamına geçmeden önce bölgesel bir dilim üzerinde seçme, kaydırma, yakınlaştırma ve veri tutarlılığı doğrulanır. Harita sınırlarının şematik olduğu oyun içinde açıkça belirtilir.

## 4. Devlet, ekonomi ve halk

Devlet profili: ad, bayrak, başkent, yönetim, nüfus, ekonomi, askeri/diplomatik güç, teknoloji ve istikrar. İleride monarşi, cumhuriyet, imparatorluk, teokrasi, feodal, askeri ve oligarşik yönetimler farklı sonuçlar doğuracak.

Gelir kaynakları: vergiler, ticaret, üretim, kaynaklar, gümrükler, savaş tazminatı. Giderler: ordu, donanma, inşaat, yönetim, diplomasi, teknoloji ve altyapı. Enflasyon, borç, iş gücü, üretim kapasitesi ve ticaret hacmi aşamalı geliştirilecek; ekonomi gerçekçi ama anlaşılır kalacak. Tarım, maden, demir, tekstil, silah, liman ve ticaret merkezleri nüfus/altyapıyla ilişkilendirilecek.

Halk memnuniyeti, isyan riski, savaş yorgunluğu, kültürel/dini farklılık ve bölgesel sadakat koşullara bağlı olacak. İsyanlar sebepsiz rastgele olaylar gibi çalışmayacak.

## 5. Savaş, diplomasi, teknoloji ve yapay zekâ

- **Askeri:** piyade, süvari, okçu, topçu, kuşatma ve donanma; sonraki dönemlerde tank/hava. Ordu sayısı, moral, disiplin, tecrübe, komutan, ikmal ve hareket savaş sonuçlarına etki edecek. Arazi, savunma, teknoloji, savaş yorgunluğu ve kuşatmada erzak/yıpranma hesaba katılacak.
- **Diplomasi:** ittifak, saldırmazlık, ticaret, ilişki geliştirme, savaş/barış, toprak ve tazminat talepleri, vasallık, bağımsızlık. Devletler tehdit, çıkar, güç dengesi ve geçmiş savaşları değerlendirecek.
- **Teknoloji:** askeri, ekonomi, yönetim, denizcilik, tarım, bilim. Döneme uygun ağaçlar üretim, birlikler, verim ve ticaret üzerinde ölçülebilir sonuçlar yaratacak.
- **Yapay zekâ:** yayılmacı, ticaret odaklı, savunmacı, diplomatik eğilimler. Ağır hesaplar her gün tekrarlanmaz: günlük acil/askeri, haftalık strateji/diplomasi, aylık ekonomi/planlama. Yapay zekâ yalnızca gerçekten davranış ürettiği zaman arayüzde özellik olarak gösterilir.

## 6. Arayüz ve zaman

Harita merkezde, tarih/bütçe/nüfus üstte, devlet yönetimi solda, seçilen eyalet sağda, zaman kontrolleri altta. Planlanan menüler: World Map, Country, Economy, Military, Diplomacy, Technology, Population, Statistics, Events, Settings. Tamamlanmayan menüler çalışıyormuş gibi gösterilmez.

Zaman denetimi: duraklat, **1x / 2x / 3x / 5x**. Gün/hafta/ay iş yükü ayrılır. Kayıt sistemi manuel, otomatik ve birden çok slotla genişletilebilir; kayıtlar yalnız değişen verileri ve sürümünü taşır, sabit harita geometrisini değil.

## 7. Teknik ve donanım ilkeleri

Godot 4.x, GDScript, Compatibility renderer, 2D, veri odaklı harita. Gereksiz Node ve her eyalet için ayrı sahne yok; görünmeyen detay çizilmez; ağır yapay zekâ iş yükü zamana yayılır; gereksiz veri kopyaları ve büyük kayıtlar önlenir. Statik senaryolar/modlar JSON ile yüklenebilir olacak; içerik doğrulaması ve sürüm geçişleri gerekir.

**Asgari test hedefi:** AMD A9-9420, Radeon R5, 4 GB RAM, Windows 10 64-bit. **Hedef:** 1280×720, 30 FPS, mümkünse 1 GB altında oyun RAM kullanımı ve makul CPU yükü. Taşınabilir Windows x64 ZIP paketleme akışı ile başsız Windows testleri başarıyla çalışsa bile, bu hedef donanımda grafik performans testiyle aynı şey değildir. Bu hedefler henüz gerçek hedef cihazda ölçülmüş sonuçlar değil; profil çıkarılmadan başarı sayılmaz.

## 8. Yol haritası ve çıkış kriterleri

1. **Foundation:** Godot projesi, ana menü, oyun ekranı, harita prototipi, kaydırma/yakınlaştırma, eyalet/devlet seçimi. Çıkış: ülkeler haritada görülebilir ve seçilebilir.
2. **World Simulation:** tarih, zaman hızları, devlet/eyalet sahipliği, başkent ve nüfus. Çıkış: dünya zaman ilerledikçe tutarlı çalışır.
3. **Economy:** vergiler, gelir/gider, üretim, büyüme ve inşaat. Çıkış: ülkelerin ekonomisi kararlarla değişir.
4. **Military:** ordu, hareket, savaş, kuşatma, fetih. Çıkış: iki ülke arasında baştan sona oynanabilir savaş.
5. **Diplomacy & AI:** ilişkiler, ittifak, barış, ülke hedefleri. Çıkış: oyuncu olmadan da ülkeler tutarlı kararlar alır.
6. **Complete Systems:** teknoloji, iç siyaset, isyanlar, olaylar, gelişmiş kayıt ve istatistikler.
7. **Polish & Release:** performans ölçümü/optimizasyon, test, UI/ses/eğitim/ayarlar, Windows dağıtımı. Çıkış: oyun baştan sona oynanır, kaydedilir ve test edilir.

İlk oynanabilir sürüm hedefi: 1444, 20–30 ülke, yaklaşık 150 eyalet, harita, seçim, tarih, basit ekonomi/diplomasi/savaş/AI ve kayıt. Bütün oyunu bitirmek değil, sağlam bir oyun döngüsünü kanıtlamak amaçtır.

## 9. Mevcut uygulamanın sınırı (ilk bölgesel prototip)

- 1444 için **23 seçilebilir devlet, 50 şematik eyalet**, Batı Avrasya tiyatrosu. Natural Earth kıyıları üzerinde özgün, şematik iç sınırlar; tarihsel sınır/nüfus iddiası yoktur.
- Tek CanvasItem haritası, seçim, yakınlaştırma ve kaydırma; devlet ve eyalet paneli; takvim ve çalışan hızlar.
- Aylık bütçe, vergi–istikrar dengesi, nüfus artışı ve altyapı yatırımı gerçekten veriye etki eder. Şimdiki prototip formülü: gelir = Σ [üretim × (1 + altyapı × 0,18)] × vergi/100 × max(0,4; istikrar/100); gider = 1,5 + eyalet başına 0,8 + ordu başına (asker/1.000 × 0,8). Topraksız kalan devletin geliri ve gideri sıfırlanır. Yüksek vergi istikrarı azaltır; düşük vergi artırır. Dengeler daha sonra test edilerek ayarlanacaktır.
- **İlk askerî dilim:** Senaryoda elle tanımlanan, çift yönlü 72 kara yolu ve 3 boğaz geçidi. Her devlet başlangıçta bir orduya sahiptir; oyuncu kendi eyaletinde 1.000 nüfus ve 20 duka ödeyerek 1.000 asker toplayabilir. Tek eyaletteki ordular birleşir. Komşu eyalete yürüyüş/saldırı birkaç gün sürer; varışta deterministik güç karşılaştırması (saldıran asker × kaynak eyaletin ikmali × geçiş katsayısı; [savunan asker × ikmal + yerel savunma] × arazi/altyapı) ve zayiat uygulanır. Kazanılan eyalet anında el değiştirir; sağ kalan savunucu, komşu dost eyalete çekilebilir. Başkent bağlantısı, yerel ikmal kapasitesi ve hazinenin eksiye düşmesi ikmali etkiler; yetersiz ikmal aylık asker kaybı yaratır. Fetih harita rengini ve sonraki gelirleri değiştirir. Yerel savunma şu an kalıcı garnizon kaynağı değil, her çatışmada nüfus/altyapıdan hesaplanan soyut kuvvettir.
- **Savaş/diplomasi/AI ilk dilimi:** Oyuncu yalnız sınır komşusuna savaş ilan edebilir; yabancı eyalete emir ancak aktif savaşta verilir. Rakipler kendiliğinden savaş başlatmaz. Oyuncuyla savaşan devletler haftada en fazla bir ordu emri seçer: yeterli kuvvetle saldırır ya da sahip olduğu eyaletlerden cepheye yürür; bütçe/nüfus uygunsa ayda bir asker toplar. Fetih +20 (başkent +10), savunulan saldırı 3 savaş puanı etkiler. Savaşın 14. gününden sonra oyuncu barış yapabilir: mevcut fetihler kalır, 90 gün ateşkes başlar, gerideyse azami 20 duka ve 5 istikrar kaybeder. Son eyaletini kaybeden devletin savaşı sona erer. Barışta düşman eyaletine giden emirler iptal edilir.
- Sürüm kontrollü tek kayıt/geri yükleme slotu; sabit harita ve yol grafı kayda yazılmaz. v3 kayıtlar ordu/hareket, eyalet sahibi, savaş ve ateşkesi saklar. v1 kayıtlar başlangıç kuvvetleriyle; v2 kayıtlar sürmekte olan saldırıları yeni savaş durumuna dönüştürerek açılır. Bir önceki geçerli kayıt yedek olarak tutulur. Manuel ve menüye dönerken kayıt çalışır.
- **Henüz yok / 4–5. aşamalar tamamlanmadı:** kuşatma, donanma/açık deniz seferi, birlik türleri, ittifak/ilişki/tazminat pazarlığı ve toprak iadesi, rakiplerin kendi savaş ilanları ve barış pazarlıkları, savaş dışı AI hedefleri, ticaret, teknoloji, isyan, tarihsel doğruluk, dünya çapında harita, Windows donanım/perf ölçümü. Barış teklifi şimdilik 14 gün sonra otomatik kabul edilir; bu tam diplomasi değildir. Boğaz geçitleri gemi simülasyonu değildir; şematik yol grafı tarihsel güzergâh iddiası taşımaz. Bunlar arayüzde yapılmış gibi sunulmaz.

Her sistem için uygun birim, entegrasyon, simülasyon ve performans testleri eklenecek. Ölçülmeyen özellik tamamlandı sayılmaz.
