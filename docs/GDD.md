# GRAND DOMINION — Game Design Document v1.1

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

Bu sayılar geliştirme hedefi, performans garantisi değildir. Varsayılan seferden ayrı seçilebilen küçük **kaynaklı Boğazlar referans dilimi**, yalnız 11 modern ADM1–dönemsel siyasi yayılım kesişim hücresi ve 2 ülke içerir; tam dünya/1444 idari eyalet haritası yerine geçmez. Kaynak ve güven düzeyi [Historical World Foundation](HISTORICAL-WORLD-FOUNDATION.md) belgesindedir. Mevcut 50 büyük eyaletteki 100 şehir **eyalet sayısına eklenmez**; şehirler kent nüfusu ve pazar taşıyan noktalar, eyaletler ise siyasi/savaş poligonlarıdır. Dünya kapsamına geçmeden önce bölgesel dilimde seçme, kaydırma, yakınlaştırma ve veri tutarlılığı doğrulanır. Harita sınırlarının ve şehir nüfusu tahminlerinin şematik olduğu oyun içinde açıkça belirtilir.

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

Harita ana etkileşim alanı: tarih/hazine/nüfus üstte, **isteğe bağlı** devlet bütçesi solda, seçilen eyalet/şehir/ordu/diplomasi tek bir sekmeli çekmecede sağda, zaman ve olay bildirimi altta. Şehirler kent noktası ve veri paneli olarak görünür; eyaleti gizleyen sabit merkez komuta kartları kullanılmaz. Planlanan ama henüz olmayan menüler: ayrıntılı istatistik, nüfus sınıfları, kültür/din, kapsamlı tarihsel olay ağacı ve ayarlar. Ayrı kaynaklı dilimdeki iki karar açıkça kurgusal örnek simülasyondur; tarihsel olay ağacı değildir. Tamamlanmayan menüler çalışıyormuş gibi gösterilmez.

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

## 9. Mevcut varsayılan uygulama: 1444 şematik strateji dilimi

Aşağıdaki özellikler **çalışan kod ve başsız testlerle** doğrulanan bölümüdür. Tam matematik, ücretler, bekleme süreleri, AI zamanlaması ve kayıt şeması için [STRATEGY.md](STRATEGY.md) kullanılır; yalnız yol haritasındaki tasarım başlıkları tamamlanmış özellik sayılmaz.

- **Bölge/harita:** 23 seçilebilir devlet, 50 şematik Batı Avrasya eyaleti, eyalet başına iki adlandırılmış yerleşimden **100 şehir noktası**, elle tanımlı 72 kara yolu ve üç boğaz, siyasi/huzursuzluk renk katmanları. Tek CanvasItem çizimi; yakın planda eyalet adları ve tıklanabilir şehirler, sürükleme/yakınlaştırma. Şehir noktaları yeni siyasi poligonlar veya ayrı kuşatma hedefleri değildir.
- **Ekonomi/siyaset:** Aylık vergi + komşu ticareti + **kent pazarı** − yönetim/ordu/kale giderleri; vergi, istikrar, altyapı, huzursuzluk ve savaş yorgunluğu bütçeyi birbirine bağlar. Kent nüfusu eyalet toplamının içindedir; büyüme/asker toplama/yerel ayaklanmayla değişir. Kent pazarı 0–3 seviyede ücretle yükselir, liman/ticaret kenti rolü kazancı etkiler. Üç kademeli askerî/ticaret/idare araştırması, üç maliyetli politika, kale ve eyalete yardım gerçek sayıları değiştirir. 75 huzursuzlukta nüfus/altyapı/istikrar kaybıyla sonuçlanan **yerel** ayaklanma vardır, ancak bağımsız isyancı ordu yoktur.
- **Diplomasi/savaş:** Ülke çiftleri için ilişki puanı, ücretli elçi, sınır/ilişki koşullu çift taraflı ticaret (360 gün), savaşta anlaşmanın bozulması ve istikrar bedeli; ateşkes ve barış. Ordu hareketi gün sürer. İkmal, arazi, kale, askerî araştırma ve savaş yorgunluğu deterministik güç hesabını etkiler. Savaş puanı, fetih, çekilme ve barış çalışır. **Kuşatma ve birlik türleri yoktur.** Barış teklifi 14 günün ardından otomatik kabul edilir; tam pazarlık yoktur.
- **Yapay zekâ:** Oyuncuyla savaşta haftalık cephe hamlesi ve aylık asker toplama; barış zamanında da aylık araştırma, vergi, politika, yardım, altyapı ve uygun olduğunda **şehir pazarı**, komşu devletlerle karşılıklı maliyetli ticaret. Yeterli kaynak varsa savaş sınırına kale kurulabilir. AI **oyuncuya veya başka bir AI'a kendiliğinden savaş ilan etmez**; anlaşma/ittifak talebinde bulunmaz.
- **Arayüz ve kayıt:** 1280×720 ve 1366×768 harita-öncelikli yerleşim; üstte canlı bilanço ve bilgi, soldaki bütçe isteğe bağlı, sağdaki tek çekmecede `EYALETLER / ŞEHİRLER / ORDU / DİPLOMASİ / EKONOMİ`. Dinamik ortak kenarlarla ayrı ülke sınırları ve yakınlaştırmaya göre başkent/devlet/eyalet işaretleri görünür; gerçek 1444 sınırları değildir. Eyalet yerel gelir/kaleler/huzur, şehirler nüfus/pazar artışı/bedeli, ordu komşu yollarını ve emirlerini gösterir; Divan ve iki harita katmanı ayrıca erişilebilir. Değişen alanları saklayan doğrulamalı **v5** kayıt; v1–v4 geçişleri, geçerli önceki yedek ve kısmi uygulamanın reddi. Bu varsayılan seferin beş regresyon testi ve ayrı kaynak diliminin altıncı testi; 23 ülkenin UI yerleşimi, 100 şehir işaretçisi, 3+ yıllık JSON kayıt/devamı ve her devlet için ikişer yıllık savaş/AI taraması sınanır.

**Gerçek sınır ve sonraki çalışma:** 150+ eyaletli/tüm dünyalı veya tarihsel doğruluğu yüksek atlas, çoklu dönem ve kültür/din, kaynak–iş gücü piyasası/borç/enflasyon, kuşatma/abluka/donanma/birim türleri, ittifak/vasallık/tehdit değerlendirmesi ve pazarlıklı barış, bağımsız isyancı ordular, geniş olay zincirleri, otomatik/çok slotlu kayıt, eğitim/ses ve gerçek cihaz performans ölçümü henüz yapılmadı. Bölgesel prototip bunları varmış gibi göstermemelidir. Boğaz geçişi gemi simülasyonu değildir. CI'da Windows başsız export/smoke testi geçse bile gerçek Windows 10 düşük donanımında grafik FPS/RAM hedefini doğrulamaz.
