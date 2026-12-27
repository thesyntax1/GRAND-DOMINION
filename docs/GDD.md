# GRAND DOMINION — Game Design Document v1.3 (Living World & AI Diplomacy v1)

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

- **Askerî (v1 çalışan):** piyade/süvari/topçu bileşimi, moral, disiplin, eğitimle gelişen komutan manevra/hücum/kuşatma becerisi, ikmal/arazi/askerî araştırma ile deterministik muharebe; kale savunması ve erzak/ekipman/moral/abluka temelli kuşatma; kadırga/taşıma, ayrı deniz grafı, filo savaşı, abluka ve kalesiz limana çıkarma. **Gelecek tasarım:** okçu alt türü, ayrıntılı tecrübe, diğer kuşatma birimleri ve sonraki dönemlerde tank/hava; çalışan özellik diye sunulmaz.
- **Diplomasi (bölgesel v1 çalışan):** süreli ittifak, saldırmazlık, ticaret, ilişki geliştirme, savaş/barış, vasallık/bağımsızlık ve koalisyon; savaş kilidi, gerçek savunma savaşı/ücretli yardım ve haraç. **Gelecek tasarım:** müzakereyle çok taraflı toprak/tazminat talebi ve nesiller boyu kapsamlı diplomatik model. [Mevcut kurallar ve 20/50 yıllık kanıt](LIVING-WORLD-V1.md).
- **Teknoloji:** askeri, ekonomi, yönetim, denizcilik, tarım, bilim. Döneme uygun ağaçlar üretim, birlikler, verim ve ticaret üzerinde ölçülebilir sonuçlar yaratacak.
- **Yapay zekâ (bölgesel v1 çalışan):** altı veri tabanlı eğilim canlı sınır/güç/tehdit/bütçe/yorgunluk durumuyla birleşir; 91 günlük diplomatik/stratejik plan, haftalık gerçek kara/deniz emirleri ve aylık ücretli ekonomi. Oyuncu adına gönüllü sözleşme otomatik imzalanmaz; ilk 50 yıldaki boşluk ve servet birikimi [rapordadır](LIVING-WORLD-V1.md).

## 6. Arayüz ve zaman

Harita ana etkileşim alanı: tarih/hazine/nüfus üstte, **isteğe bağlı** devlet bütçesi solda, `EYALET / ŞEHİR / ORDU / FİLO / DİPLO / BÜTÇE` tek sekmeli çekmecede sağda, zaman ve olay bildirimi altta. Liman/filo/kuşatma işaretleri aynı harita CanvasItem içinde, gemi/asker başına yeni Node olmadan görünür. Şehirler kent noktası ve veri paneli olarak kalır; eyaleti gizleyen sabit komuta kartları kullanılmaz. Henüz olmayan ayrıntılı istatistik, nüfus sınıfı, kültür/din, kapsamlı tarihsel olay ağı ve ayarlar varmış gibi gösterilmez. Ayrı kaynaklı dilimdeki iki karar açıkça kurgusal örnek simülasyondur.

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

Aşağıdaki özellikler **çalışan kod ve başsız testlerle** doğrulanan bölümüdür. Eski ekonomi/mekanik matematiği için [STRATEGY.md](STRATEGY.md); yeni diplomasi ücretleri, süreleri, AI, 20/50 yıllık ham kanıt ve sınırlar için [LIVING-WORLD-V1.md](LIVING-WORLD-V1.md) kullanılır. Yol haritasındaki tasarım başlıkları tamamlanmış özellik sayılmaz.

- **Bölge/harita:** 23 seçilebilir devlet, 50 şematik Batı Avrasya eyaleti, eyalet başına iki adlandırılmış yerleşimden **100 şehir noktası**, elle tanımlı 72 kara yolu ve üç boğaz, siyasi/huzursuzluk renk katmanları. Tek CanvasItem çizimi; yakın planda eyalet adları ve tıklanabilir şehirler, sürükleme/yakınlaştırma. Şehir noktaları yeni siyasi poligonlar veya ayrı kuşatma hedefleri değildir.
- **Ekonomi/siyaset:** Aylık vergi + komşu ticareti + kent pazarı − yönetim/ordu/kale/**liman/filo** giderleri; düşman ablukası kıyı ticaretini baskılar. Kent nüfusu eyalet toplamına dahildir; büyüme/asker toplama/yerel ayaklanmayla değişir. Pazar, askerî/ticaret/idare araştırması, politika, kale ve eyalet yardımı gerçek sayıları değiştirir. 75 huzursuzlukta nüfus/altyapı/istikrar kaybıyla sonuçlanan yerel ayaklanma vardır, bağımsız isyancı ordu yoktur.
- **Diplomasi/savaş:** İlişki ve ücretli elçi/ticaret (360 gün) yanında süreli saldırmazlık, ittifak, koalisyon, vasallık/bağımsızlık, erken fesih bedeli ve vade bulunur. Bu bağlar saldırıyı kısıtlar; gerçek sınırdaki savunmacı savaşa katılır, uzakta ücretli yardım gönderir veya fazla gelirden karşılıklı haraç aktarır. Ordu bileşimi, moral/disiplin/komutan, ikmal, arazi, askerî araştırma ve savaş yorgunluğu deterministik çarpışmayı etkiler. Kaleli hedefin meydan zaferi teslim değil kuşatma başlatır; erzak, ekipman, savunma morali ve abluka ilerlemeyi değiştirir. Ayrı deniz grafında filo hareketi, çatışma, düşman ticaret ablukası, taşıma ve kalesiz kıyıya çıkarma çalışır; eski boğaz kara geçitleri ayrı kalır. Fetih ve 14 gün sonra oyuncu barışı çalışır; tam pazarlık yoktur.
- **Yapay zekâ:** Altı başlangıç eğilimi canlı güce, bütçeye, sınır tehdidine, ilişkiye, ittifak/koalisyon caydırıcılığına, stratejik eyalete ve yorgunluğa göre hedefi değiştirir. Haftalık cephe/kuşatma/filo kararları, aylık kaynaklı yatırım/asker/gemi ve 28 günlük sınır hazırlığı, 91 günde bir savaş **veya** gerçek barış/savunma taahhüdü kararı. AI oyuncu adına gönüllü anlaşma imzalamaz; oyuncunun verdiği emir aynı kural ve bedelden geçer.
- **Arayüz ve kayıt:** 1280×720 / 1366×768 harita-öncelikli yerleşim; `EYALET / ŞEHİR / ORDU / FİLO / DİPLO / BÜTÇE` paneli ve uygulanabilir sözleşme/ihlal geri bildirimi. Yakınlaşınca şehirler, haritada seçilen filo/liman/kuşatma göstergeleri görünür; geometri gerçek 1444 idari sınırları değildir. Doğrulamalı **v7** kayıt, eski v1–v6 kayıtları göç eder; sağlam yedek tutulur, bozuk veri kısmen uygulanmaz. **10** Godot paketi, iki çözünürlükte UI, 23 devlette kontrol, iki senaryoda 750 günlük AI/kayıt devamı ve **beş rol × 20/50 yıllık** önce/sonra ham audit. Gerçek grafik kareleri [raporda](LIVING-WORLD-V1.md).

**Gerçek sınır ve sonraki çalışma:** 150+ eyaletli/tüm dünyalı veya doğruluğu teyit edilmiş 1444 idari atlası, 1444→2026 ve çoklu dönem/kültür/din; kaynak/iş gücü piyasası, borç/enflasyon; nesiller boyu diplomasi ve pazarlıklı çok taraflı barış/toprak iadesi; bağımsız isyancı ordusu; geniş olay zinciri; otomatik/çok slotlu kayıt; eğitim/ses ve hedef cihaz FPS/RAM ölçümü **henüz yapılmadı**. Batı Avrasya liman/deniz zonları şematik, Boğazlar limanları tarihsel envanter değil stratejik seçimdir. Yeni pasif 50 yılda bağımsızlık çıkmaması, bazı koşullarda 20. yıldan sonra savaş durması ve çok büyük hazineler **açık risklerdir**. CI Windows başsız export/smoke testi 4 GB Windows 10 cihazında grafik FPS/RAM değerini doğrulamaz. Açıklamalar için [Living World raporu](LIVING-WORLD-V1.md).
