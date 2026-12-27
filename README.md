# GRAND DOMINION

**Shape History. Rule the World.**

Godot 4.8 / GDScript ile geliştirilen, veri odaklı 2D strateji oyunu. **Varsayılan 1444 Batı Avrasya seferi** 23 devlet, 50 şematik eyalet ve 100 temsili yerleşimle korunur. Sefer seçicisinde ayrıca **11 referans hücreli, kaynaklı ama tarihsel kesinlik iddiası taşımayan Boğazlar dilimi** vardır. [Historical World Foundation mimarisi, kaynakları ve sınırları](docs/HISTORICAL-WORLD-FOUNDATION.md) ile [tasarım](docs/GDD.md) ayrıntıları açıklar. Eski iki seferde sayısal oyun değerleri tarihsel nüfus sayımı değildir. Üçüncü, isteğe bağlı **1444 Britanya ana ada siyasi pilotu** yaklaşık İngiltere–İskoçya yayılımını, tarihsel rolü ayrıca kaynaklı Londra/Edinburgh başkentlerini ve Southampton/Dundee limanlarını içerir. **İki oyun eyaleti 1444 county/idari bölge değildir**; veri boşluğu boyanmaz, liman seviyesi/ordu/nüfus oyun dengesidir. Bu tamamlanmış dünya haritası değildir. [Kaynak, lisans ve mimari planı](docs/HISTORICAL-CAMPAIGN-PLAN.md) · [tekrar üretilebilir GIS oluşturma](tools/historical/README.md).

[![Godot'tan alınmış yeni 1280×720 sefer ekranı](docs/screenshots/after-game-1280.png)](docs/VISUAL-REDESIGN.md)

**Living World & AI Diplomacy v1:** [20/50 yıllık önce/sonra verileri, savaş/antlaşma kanıtı ve dürüst sınırlar](docs/LIVING-WORLD-V1.md) · [önce yazılan mimari plan](docs/LIVING-WORLD-PLAN.md) · [gerçek Godot ittifak karesi](docs/screenshots/living-west-1280.png) · [oyuncu antlaşmaları](docs/screenshots/living-marmara-1366.png) · [20. yıl bütçesi](docs/screenshots/living-budget-1366.png).

[Military & Naval Expansion v1: önceki aşamanın emir/test/görüntü kanıtı](docs/MILITARY-NAVAL-EXPANSION.md) · [gerçek filo görüntüsü](docs/screenshots/expansion-marmara-naval-1366.png) · [ablukalı kuşatma (%23)](docs/screenshots/expansion-marmara-siege-1366.png) · [önceki görsel dönüşüm](docs/VISUAL-REDESIGN.md)

**Britanya siyasi pilotu (yeni):** menüden *Britanya ana ada · 1444 siyasi pilot* seç. Cliopatria v0.2.2'nin dönemsel (İngiltere 1440–1449, İskoçya 1344–1474) yayılımları, Natural Earth 10m modern ana ada kıyısıyla kesilir; iki **oyun** eyaleti ve dört modern konumlu kent noktası vardır, 1444 idari eyaletleri yoktur. Tarihsel rol atıfları ve doğruluk notları eyalet/şehir/başkent/liman panellerinde, boş/çakışan alanların işlemi [plan](docs/HISTORICAL-CAMPAIGN-PLAN.md) ve [uygulama raporunda](docs/HISTORICAL-CAMPAIGN-REPORT.md) kayıtlıdır. **Eski Windows artifact'ı bu üçüncü senaryoyu içermez; yeni CI teslimatı raporda doğrulanana kadar kaynak kodundan derle.**

**Önceki kaynak dilimi:** menüdeki senaryo seçicisinden *Boğazlar · kaynak dilimi* seç. Yalnız Osmanlı/Bizans'ın 1444'ü kapsayan **yaklaşık dönemsel** Cliopatria poligonları, modern Natural Earth kıyı/ADM1 hücreleriyle kesiştirilmiştir; örnek olaylar açıkça **kurgusal alternatif simülasyon** olarak işaretlidir. Kaynak boşluklarına oyunda sahiplik **atanmaz**; bu, tarihsel sahipsizlik iddiası değildir. Boğaz otomatik kara yolu değildir. Bu veri **Seshat Global History Databank / Cliopatria contributors, v0.2.2, CC BY 4.0** kaynaklı kesilmiş/sadeleştirilmiş türevdir ([kaynak](https://github.com/Seshat-Global-History-Databank/cliopatria), [lisans](https://creativecommons.org/licenses/by/4.0/), [türetme ve sınırlar](tools/historical/README.md)); modern Natural Earth Vector kamu malıdır. Kayıtlar varsayılan seferinkinden ayrı tutulur.

[Boğazlar gerçek Godot görüntüsü: 1280×720](docs/screenshots/historical-game-1280.png) · [1366×768](docs/screenshots/historical-game-1366.png) · [önce/sonra kadraj karşılaştırması ve testler](docs/HISTORICAL-WORLD-FOUNDATION.md)

## Oynanabilir sistemler

- **Devlet ve zaman:** 23 devletten biriyle başla; siyasi haritayı sürükle/kaydır, eyaletleri incele, zamanı duraklat veya 1x/2x/3x/5x çalıştır. Günlük hareket; aylık ekonomi, demografi ve iç politika; haftalık savaş AI'ı vardır.
- **Harita ve şehirler:** Harita açık kalır; üst çubukta ülke, tarih, hazine, aylık gelir/gider, nüfus ve bilgi görünür. Ülke bütçesi `DEVLET` ile açılır; sağdaki `EYALET / ŞEHİR / ORDU / FİLO / DİPLO / BÜTÇE` sekmeleri seçime göre kullanılır. İnce eyalet çizgilerinden farklı, fetihte güncellenen ülke sınırları, başkent işaretleri ve yakınlaştırmaya göre değişen adlar vardır. Yakın planda eyalet adları ve tıklanabilir şehir noktaları görünür. Her eyalette iki adlandırılmış yerleşimin nüfusu **eyalet toplamının içindedir**; aylık büyüme, asker toplama ve ayaklanmayla birlikte değişir. Şehir pazarına gerçek hazine harcayıp aylık ticareti artırabilirsin; zengin AI da pazar geliştirebilir. Şehirler ayrı fethedilebilir poligonlar **değildir**.
- **Bütçe ve ticaret:** Vergi, komşu barışçıl devletlerle ticaret, kent pazarları, istikrar, huzursuzluk, altyapı, savaş yorgunluğu, ordu **ve filo bakımı** aynı aylık bütçeyi etkiler. `DEVLET` ve `BÜTÇE` defterleri aynı aylık bilanço ve ayarlanabilir vergiyi gösterir; eyalet panelinde yaklaşık yerel vergi/ticaret ayrıca görünür. Altyapı üretimi ve ticareti artırır; kaleler savunmayı artırır ama sürekli bakım ister. Düşman ablukası kıyı ticaretini düşürür; hazinenin eksiye düşmesi ikmali zayıflatır.
- **Araştırma ve siyaset:** Ülke nüfusu aylık bilgi üretir. `DİVAN` (`F`) penceresinde üç seviyeye kadar **askerî** (savaş ve ikmal), **ticaret** (gelir), **idare** (huzur ve nüfus) araştırması yap. **Dengeli, ticaret odaklı veya halk desteği** politikaları arasında maliyet/90 gün beklemeyle geç; gelir–istikrar–huzur ödünleşmelerini gör.
- **Halk ve eyalet:** Vergi, istikrar, yorgunluk, ordu varlığı, idare araştırması ve politika eyalet huzursuzluğunu değiştirir. Yüksek huzursuzluk vergi ve büyümeyi baskılar; 75'e ulaşınca **yerel ayaklanma** nüfusu, altyapıyı ve istikrarı düşürür (bağımsız isyancı ordusu **yoktur**). Kendi eyaletinde maliyetle yardım gönder veya kale kur. `HUZUR HARİTASI` (`M`) risk seviyesini renklerle gösterir.
- **Diplomasi ve savaş:** Yabancı eyaleti seç; 15 dukalık elçi, koşullu **360 günlük ücretli ticaret**, 1.095 günlük saldırmazlık veya 1.825 günlük ittifak/himaye; tehdide karşı koalisyon, himayeden barışçıl/silahlı bağımsızlık ve maliyetli fesih `DİPLO` panelindedir. Bağlar savaş ilanını engeller, gerçek erişilebilir savunma savaşına katılır veya hazineden savunma yardımı aktarır; bağımlı devlet pozitif fazlasından haraç öder. [Kesin koşullar ve pasif 50 yıllık kanıt](docs/LIVING-WORLD-V1.md#kapsam-karar-ve-etkiler). Kara komşusuna veya **gerçek taşıma filosu ve erişilebilir çıkarmayla** deniz komşusuna savaş açabilirsin. Ticaret savaşla bozulursa saldırgan −5 istikrar öder. Savaşta gerçek yürüyüş/saldırı emri ver; varsayılan 72 kara ve üç eski boğaz geçidi korunur. İkmal, arazi, birlik bileşimi, moral, disiplin, komutan, askerî araştırma ve yorgunluk çatışmayı etkiler. 14 gün sonra fetihleri koruyarak barış yap; gerideysen en çok 20 duka/5 istikrar bedeli, ardından 90 gün ateşkes vardır.
- **Ordu ve kuşatma:** Kendi eyaletinde piyade (1.000), süvari (500), askerî araştırma ≥1 ise topçu (200) topla; maliyet ve nüfus gerçekten düşer. Komutanın manevra, hücum ve kuşatma yeteneğini ücretle eğit. Savunucunun kalesi varsa meydan zaferi eyaleti hemen vermez: yakın ordu erzak, ekipman, savunma morali ve üç günlük kuşatma ilerlemesiyle teslim alır. İkmal kesilirse kuşatma sona erebilir; `ORDU` ve `EYALET` sekmeleri güncel durumu gösterir.
- **Donanma:** Seçilmiş limanda kadırga/taşıma inşa et, limanı geliştir, `FİLO` sekmesinden komşu deniz zonuna seyret, kendi veya savaşta olduğun limana yanaş. Her taşıma 2.500 askeri taşır; yüklenen ordu denizde ayrı kara ordusu gibi görünmez. Açık denizde çatışma ve kadırgayla abluka ticareti ve kuşatma süresini etkiler; uzun ikmalsiz seferler gemileri yıpratır. Karaya çıkarma **kalesiz** düşman limanıyla sınırlı; limanlar tarihsel envanter değil oynanış noktalarıdır.
- **AI:** Altı veri tabanlı eğilim; canlı güç, sınır, ilişkiler, müttefik ve koalisyonlar, stratejik eyalet, maliye, yorgunluk ve savaş belleği 91 günlük hedefi şekillendirir. Aylık ücretli ekonomi/araştırma/asker/gemi tercihleri; haftalık cephe ve filo emirleri vardır. AI–AI devletleri ticaret, ittifak, saldırmazlık, himaye ve koalisyon kurabilir; gerçek savunma savaşına girer veya kaynak ayırır. AI **oyuncu adına** gönüllü sözleşme imzalamaz; oyuncu aynı şartlarla kendi düğmelerinden imzalar. İki AI'nın skorlu savaşı 14 gün sonra erken barışla bitebilir; oyuncu savaşı otomatik bitmez. [Kanıt ve uzun dönem eksikler](docs/LIVING-WORLD-V1.md).
- **Kayıt:** `KAYDET` / `Kaydı Sürdür` tarih, üçlü ordu bileşimi/komutanı, filolar, kuşatmalar, savaşlar, şehirler, araştırma, politika, ticaret, süreli antlaşmalar, tehdit ve AI hedeflerini **v7** şemasıyla saklar. Önceki sağlam kayıt yedek tutulur. v1–v6 kayıtları göç edilerek açılır; bozuk v7 antlaşma ilişkisi canlı kampanyayı kısmen değiştirmeden reddedilir. Eski gerçek kullanıcı v6 dosyasıyla Windows saha testi henüz yapılmadı.

**Dürüst sınır:** Varsayılan seferdeki 72 kara/üç boğaz geçidi **şematiktir**; kaynaklı Boğazlar diliminde 10 geometrik kara komşuluğu ve ayrı, karadan **geçilemeyen** üç `sea_links` bulunur. Filolar bunları kara yoluna çevirmeden kendi deniz grafında hareket eder: kaynaklı dilimde fiziksel zon/komşuluk/kıyı yakınlığı kontrol edildi, Batı Avrasya'da bağlantılar şematik ve tarihsel kıyı envanteri **değildir**. Tam dünya/1444 idari sınırı, 1444→2026 yaşayan dünya, pazarlıklı çok taraflı barış ve toprak iadesi, bağımsız isyancı ordusu, kaynak/iş gücü piyasası ve kapsamlı olay ağı **yoktur**. Bağımsızlık pasif 20/50 yıllık koşularda **hiç gerçekleşmedi**, yalnız mekanik fikstürlerde var; 5 yıllık paktlar yeniden imzalanabilir ama nesiller boyu kesintisiz sadakat doğrulanmadı. Barış teklifi 14 gün sonra otomatik kabul edilir. 30 FPS ve 1 GB altı RAM yalnız **hedef**; 4 GB RAM'li Windows hedef cihazda ölçülmedi. Önceki [Balance v1](docs/SIMULATION-BALANCE-V1.md) borcu azalttı; güncel [Living World v1](docs/LIVING-WORLD-V1.md) Batı'da gerçek savunma savaşı üretti ama bazı gözlemlerde uzun barış ve çok büyük hazine hâlâ açık sorun.

## Nasıl oynanır?

1. Oyunu başlatıp bir devlet seç. Fare ile haritayı sürükle/tekerle yakınlaş; oklar/WASD ile kaydır. Bir eyalete tıkla, yakından şehir noktasına tıklarsan `ŞEHİRLER` sekmesi açılır. `Boşluk` duraklatır; `1`, `2`, `3`, `5` hızları değiştirir.
2. Üstten `DEVLET` bütçesini açıp vergiyi ayarla. Sağdaki `BÜTÇE` sekmesinde gelir/gideri; `EYALET` sekmesinde altyapı/kale/yardımı; `ŞEHİR` sekmesinde kent nüfusu/pazarını; `ORDU` sekmesinde birlik bileşimi, asker toplama ve komutanı gör. `DİVAN` veya `F` ile araştırma/politikayı aç; `M` huzursuzluk haritasına geçer.
3. Yabancı eyaleti ve `DİPLO` sekmesini seç: elçi gönder → uygun ilişkin ve gerçek sınırın varsa ticaret, saldırmazlık/ittifak veya himaye kur. Savaş kilitleniyorsa önce bağın **fesih bedelini** ve beklemeyi kontrol et; korunmaya ihtiyaç duyarsan himaye iste. `ORDU` sekmesinden orduyu seç; komşu hedefe tıkla ve `YÜRÜ / SALDIR` emri ver. Kaleli hedefte erzak/ekipman ve ilerlemeyi izle.
4. Liman eyaletini seçip `FİLO` sekmesinden gemi yap; taşıma kapasitesi yeterliyken orduyu yükle. Filoyu denize aç, yalnız komşu zonlara seyret, uygun limana yanaştır, ardından **kalesiz** düşman kıyısına çıkarma yap. Abluka için kadırgalı filoyu açık denizde tut. `KAYDET` ile ilerlemeyi koru; menüye dönüşte kayıt da denenir.

## Windows'ta kur ve oyna

**Güncel Living World v1 için:** [Windows Godot 4.8 CI test/export çalışmasının](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52162472990) `GRAND-DOMINION-windows-x64` artifact'ını indir; içindeki ZIP'i çıkarıp `GRAND-DOMINION.exe` dosyasını aç. Bu **eski CI çalışmasında** 10 test paketi çalıştı; güncel kaynak kodundaki `scripts/build-windows.ps1` **11 paket** çalıştırır ve yeni pilot için yeni ZIP üretir. AI ve v7 antlaşmaları eski artifact'tadır, **Britanya pilotu değildir**; Windows başsız export gerçek hedef cihazda FPS/RAM testi değildir. [Ayrıntılı Windows kılavuzu](docs/WINDOWS.md).

**Önceki Balance v1 başlatıcısı:** [Tek tıkla ZIP](downloads/GRAND-DOMINION-win64-launcher.zip) ve [SHA-256](downloads/GRAND-DOMINION-win64-launcher.zip.sha256) hâlâ arşivde; içindeki PCK **Living World v1'i içermez**. `KUR-VE-OYNA.cmd` ilk seferde doğrulanmış resmî Godot editör EXE'sini indirir, sonraki açılışlarda internetsizdir. Güncel antlaşmaları test etmek için üstteki çevrimdışı CI artifact'ını kullan.

## Geliştirme ve test (Linux x86_64)

```bash
./scripts/install-godot.sh
./scripts/check-godot.sh
.local/bin/godot --path . --editor   # Godot editöründe aç
.local/bin/godot --path .            # oyunu çalıştır
```

Kurulum betiği resmî Godot **4.8 stable** paketini sabit SHA-256 ile doğrular. Bu ağda indirme engellenirse resmî kaynak kodundan GL Compatibility editör derler (C++ derleyici, Python 3 + `venv`, `curl`, `tar`, `pip` gerekir ve uzun sürebilir). Bu kaynak derlemesi Wayland, Vulkan ve SDL içermez; oyun GDScript/Compatibility ile çalışır. C#/.NET kullanılmaz. Godot ikilisi, `.godot/` önbelleği, `build/` ve `dist/` paketleri Git'e eklenmez. Kurulu 4.8 için `GODOT_BIN=/godot/yolu ./scripts/check-godot.sh` kullanılabilir.

`check-godot.sh` içe aktarır, ana sahneyi başsız açar ve **11** testi çalıştırır: `test_campaign.gd`, `test_military.gd`, `test_war_ai.gd`, `test_strategy.gd`, `test_strategy_ui.gd`, `test_historical.gd`, `test_britain.gd`, `test_expansion.gd`, `test_expansion_ui.gd`, `test_balance.gd`, `test_living_world.gd`. Ayrı `./scripts/run-living-audits.sh` beş rolün 20/50 yıl sonrasını üretir; önceki 10 ham sonuç korunur. Eski uzun sefer testi yıllarca gün ilerletir, JSON kaydından devam eder ve **23 devlette ikişer yıllık** tutarlılığı tarar. Genişleme testi piyade/süvari/topçu, komutan/moral, ayrı deniz grafı, gemi/yük/çıkarma/deniz savaşı/abluka, kale kuşatması, erzak, v5→v6 ve bozuk v6 atomik reddi ile **iki senaryoda 750 günlük** AI/kayıt devamını sınar. Denge testi dört 10 yıllık pasif senaryo/oyuncu çifti, beşinci yılda disk/60 gün, eski v6 değerleri, ücretli AI toparlanması, kuşatma/filo ve zorunlu borç/isyanı sınar. UI testleri altı sekmeyi ve 1280×720 / 1366×768 düzenini, gerçek emir düğmelerini ve 100 şehir noktasını sınar. Kaynaklı atlasların bağımsız Shapely kontrolleri: `PYTHONPATH=.local/maptools python3 tools/historical/test_atlas.py` ve `PYTHONPATH=.local/maptools python3 tools/historical/test_britain.py` (önce `python3 -m pip install -r tools/historical/requirements.txt`); iki `build_*.py --check` doğrulanmış ham kaynak blob'larıyla eksiksiz tekrar üretimi test eder. CI grafik oturumundaki gerçek Godot görüntüleri [`docs/screenshots/`](docs/screenshots/) altındadır; bunlar grafik masaüstü/perf ölçümü değildir.

## Kaynaklar ve yapı

```text
project.godot           Godot 4.8 projesi
scenes/                 menü ve oyun sahneleri
scripts/core/           veri odaklı dünya, askerî/diplomatik ve stratejik simülasyon
scripts/map/            tek CanvasItem üzerinde atlas ve siyasi/huzur haritası
scripts/ui/             ekranlar, strateji divanı ve ortak tema
scripts/saving/         sürümlü kayıt, yedek ve doğrulama
data/scenarios/          varsayılan şematik ve isteğe bağlı kaynaklı 1444 senaryoları (JSON)
data/maps/              üç ayrı vektör atlası (JSON)
data/historical/        yalnız kaynaklı/doğrulanmış başlangıç tarihleri için kapalı indeks
data/naval/             her senaryoya özel, kara yollarından ayrı deniz zon/liman grafı
data/events/            açık izinli koşul/etkili kurgusal simülasyon kararları (JSON)
data/ai/                altı eğilimli devlet profilleri; zorunlu ülke kaderi değil
assets/fonts/            OFL lisanslı arayüz fontları
tools/                   atlas oluşturucu ve Natural Earth kaynak verisi
tests/                   başsız entegrasyon, uzun sefer ve UI testleri
export_presets.cfg       Windows x64 dışa aktarma ayarları
scripts/build-windows.ps1      Windows test ve tamamen çevrimdışı ZIP
scripts/make-windows-launcher.sh  doğrulanmış .pck + ilk açılış kurucusu
downloads/               tek tıklamalı Windows başlatıcı ve SHA-256
docs/GDD.md              tasarım, matematik ve yol haritası
```

**Varsayılan** atlasın kıyı/göl verisi Natural Earth 50m kamu malıdır; iç sınırları bu proje için üretilmiş **şematik Voronoi** hücreleridir. **Ayrı Boğazlar atlası** ise Natural Earth 10m modern kıyı/ADM1 ve deniz zonlarıyla kesilmiş Cliopatria v0.2.2 dönemsel siyasi yayılımını kullanır; bunun alt hücreleri **1444 idari sınırı değildir**. **Britanya ana ada pilotu** aynı dönem filtresini modern ada kıyısında iki siyasi yayılım için uygular, ADM1/county kullanmaz; modern kent noktaları ile rolün tarihsel dayanağı ayrıdır. `tools/source/README.md`, `tools/historical/README.md` ve `assets/fonts/README.md` atıf, lisans ve türetmeyi açıklar. Kaynak atlası oluşturma aracı yalnız içerik geliştirirken Shapely/ijson ister; oyunu oynarken Python veya dış paket gerekmez.
