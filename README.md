# GRAND DOMINION

**Shape History. Rule the World.**

Godot 4.8 / GDScript ile geliştirilen, veri odaklı 2D strateji oyunu. Bu depoda **1444 Batı Avrasya seferi** oynanabilir; [tasarım ve gerçek sınırlar](docs/GDD.md) ayrıca belgelenir. 23 devlet, 50 eyalet ve eyalet içindeki 100 adlandırılmış yerleşim vardır. Sınırlar, nüfus payları ve değerler **şematiktir**; tarihsel doğruluk veya binlerce eyalet iddiası taşımaz.

[![Godot'tan alınmış yeni 1280×720 sefer ekranı](docs/screenshots/after-game-1280.png)](docs/VISUAL-REDESIGN.md)

[Önce/sonra görselleri, değişen dosyalar ve doğrulama sınırları](docs/VISUAL-REDESIGN.md) · [1366×768 ekonomi ekranı](docs/screenshots/after-economy-1366.png)

## Oynanabilir sistemler

- **Devlet ve zaman:** 23 devletten biriyle başla; siyasi haritayı sürükle/kaydır, eyaletleri incele, zamanı duraklat veya 1x/2x/3x/5x çalıştır. Günlük hareket; aylık ekonomi, demografi ve iç politika; haftalık savaş AI'ı vardır.
- **Harita ve şehirler:** Harita açık kalır; üst çubukta ülke, tarih, hazine, aylık gelir/gider, nüfus ve bilgi görünür. Ülke bütçesi `DEVLET` ile açılır; sağdaki `EYALETLER / ŞEHİRLER / ORDU / DİPLOMASİ / EKONOMİ` sekmeleri seçime göre kullanılır. İnce eyalet çizgilerinden farklı, fetihte güncellenen ülke sınırları, başkent işaretleri ve yakınlaştırmaya göre değişen adlar vardır. Yakın planda eyalet adları ve tıklanabilir şehir noktaları görünür. Her eyalette iki adlandırılmış yerleşimin nüfusu **eyalet toplamının içindedir**; aylık büyüme, asker toplama ve ayaklanmayla birlikte değişir. Şehir pazarına gerçek hazine harcayıp aylık ticareti artırabilirsin; zengin AI da pazar geliştirebilir. Şehirler ayrı fethedilebilir poligonlar **değildir**.
- **Bütçe ve ticaret:** Vergi, komşu barışçıl devletlerle ticaret, kent pazarları, istikrar, huzursuzluk, altyapı, savaş yorgunluğu ve askerî bakım **aynı aylık bütçeyi** etkiler. `DEVLET` ve `EKONOMİ` defterleri aynı aylık bütçeyi ve düzenlenebilir vergiyi gösterir; eyalet panelinde o eyaletin yaklaşık yerel vergi/ticareti ayrı görünür. Altyapı üretimi ve ticareti artırır; kaleler savunmayı artırır ama sürekli bakım ister. Hazinenin eksiye düşmesi ikmali zayıflatır.
- **Araştırma ve siyaset:** Ülke nüfusu aylık bilgi üretir. `DİVAN` (`F`) penceresinde üç seviyeye kadar **askerî** (savaş ve ikmal), **ticaret** (gelir), **idare** (huzur ve nüfus) araştırması yap. **Dengeli, ticaret odaklı veya halk desteği** politikaları arasında maliyet/90 gün beklemeyle geç; gelir–istikrar–huzur ödünleşmelerini gör.
- **Halk ve eyalet:** Vergi, istikrar, yorgunluk, ordu varlığı, idare araştırması ve politika eyalet huzursuzluğunu değiştirir. Yüksek huzursuzluk vergi ve büyümeyi baskılar; 75'e ulaşınca **yerel ayaklanma** nüfusu, altyapıyı ve istikrarı düşürür (bağımsız isyancı ordusu **yoktur**). Kendi eyaletinde maliyetle yardım gönder veya kale kur. `HUZUR HARİTASI` (`M`) risk seviyesini renklerle gösterir.
- **Diplomasi ve savaş:** Yabancı eyaleti seç: komşuya savaş aç, 15 duka harcayıp elçiyle ilişkiyi +20 yükselt (90 gün bekleme), en az +15 ilişkide komşuyla 20 dukalık **360 günlük çift taraflı ticaret anlaşması** yap. Savaş anlaşmayı keser, ilişkiyi −45 düşürür; anlaşmayı bozmak saldırgana −5 istikrar da getirir. Savaşta yabancı eyalete yürüyüş/saldırı emri ver; yollarda 72 kara bağlantısı ve yalnızca üç boğaz geçidi vardır. Güç hesabında ikmal, arazi, kale, araştırma ve savaş yorgunluğu kullanılır. Fetih toprak/vergi değiştirir. Rakip savaş AI'ı haftada bir cephe hamlesi yapar, ayda asker toplayabilir. 14 gün sonra mevcut fetihleri koruyarak barış yap; gerideysen en çok 20 duka/5 istikrar bedel, ardından 90 gün ateşkes vardır.
- **Barış zamanı AI'ı:** Oyuncu dışındaki devletler aylık araştırma, vergi, yardım, politika, altyapı; uygun hazine ve koşullarda kent pazarı/sınır kalesi kararları alır. Komşu AI devletler ilişkilerini geliştirip karşılıklı ücret ödeyerek ticaret kurabilir. AI **kendiliğinden savaş ilan etmez** ve oyuncuyla kendiliğinden elçi/ticaret görüşmesi başlatmaz.
- **Kayıt:** `KAYDET` / `Kaydı Sürdür` tarih, ordular, savaşlar, eyalet huzuru/kaleleri, şehir nüfusu/pazarları, araştırma, politika, ilişkiler ve anlaşmaları saklar. Önceki sağlam kayıt yedek tutulur. v1–v4 kayıtları v5'e yükseltilerek açılır; bozuk kayıt kısmen uygulanmaz.

**Dürüst sınır:** Bu bir bölgesel **strateji dilimi**, tüm dönemlerin/tüm dünyanın bitmiş oyunu değildir. Kuşatma ve abluka, donanma/açık deniz, birlik türleri, ittifak/vasallık, pazarlıklı barış ve toprak iadesi, kaynak/iş gücü piyasası, tarihsel doğruluk ve kapsamlı olay ağacı henüz yok. Barış teklifi 14 gün sonra otomatik kabul edilir. Yerel ayaklanma şimdilik bağımsız devlet/ordu kurmaz. Boğazlar gemi simülasyonu değildir. 30 FPS ve 1 GB altı RAM bir **hedef**; gerçek düşük donanımlı Windows PC'de henüz ölçülmedi.

## Nasıl oynanır?

1. Oyunu başlatıp bir devlet seç. Fare ile haritayı sürükle/tekerle yakınlaş; oklar/WASD ile kaydır. Bir eyalete tıkla, yakından şehir noktasına tıklarsan `ŞEHİRLER` sekmesi açılır. `Boşluk` duraklatır; `1`, `2`, `3`, `5` hızları değiştirir.
2. Üstten `DEVLET` bütçesini açıp vergiyi ayarla. Sağdaki `EKONOMİ` sekmesinde gelir/gider ve vergi kararını; `EYALETLER` sekmesinde altyapı/kale/yardımı; `ŞEHİRLER` sekmesinde kent nüfusu/pazarını; `ORDU` sekmesinde komşu hedefleri gör. `DİVAN` veya `F` ile araştırma/politikayı aç; `M` huzursuzluk haritasına geçer.
3. Yabancı eyaleti ve sağdan `DİPLOMASİ` sekmesini seç: elçi gönder → koşullar sağlanınca ticaret anlaşması veya komşuya savaş ilanı. `ORDU` sekmesinde kaynak orduyu seç; komşu hedefe haritadan veya listeden tıkla ve `YÜRÜ / SALDIR` düğmesini kullan. Süre ve hesaplanan güç için ipuçlarına bak; zamanı ilerlet. Barış için rakibin eyaletini seç veya son diplomatik hedefi kullan.
4. `KAYDET` ile ilerlemeyi koru; menüye dönüşte kayıt da denenir.

## Windows'ta kur ve oyna

**[Tek tıkla Windows 64-bit başlatıcı paketi](downloads/GRAND-DOMINION-win64-launcher.zip):** ZIP'i tamamen bir klasöre çıkarıp `KUR-VE-OYNA.cmd` dosyasına çift tıkla. İlk çalıştırmada resmî Godot 4.8 Windows çalıştırıcısı (~70 MB) sabit SHA-256 ile **doğrulanarak** indirilir; sonraki çalıştırmalarda `OYNA.cmd` internetsiz çalışır. Yönetici izni veya ayrıca Godot kurulumu gerekmez. [Paketin SHA-256 özeti](downloads/GRAND-DOMINION-win64-launcher.zip.sha256) ve [kılavuz](docs/WINDOWS.md) burada. Bu yol, hafif oyun export EXE'sinden farklı olarak resmî editör EXE'sini kullanır.

**Tamamen çevrimdışı EXE + PCK:** GitHub Actions → `Windows portable package` → başarılı çalışma → `GRAND-DOMINION-windows-x64` artifact'ı. Depodaki `scripts/build-windows.ps1`, Windows üzerinde Godot 4.8 editörünü ve export şablonlarını SHA-256 ile doğrular, **beş** başsız test paketini çalıştırır, Windows oyununu dışa aktarır ve çalıştırıp ZIP/özet üretir. Actions artifact'ı varsa oyun için ek indirme gerekmez. Başsız test ve açılış **gerçek Windows donanımında FPS/RAM ölçümü değildir**.

## Geliştirme ve test (Linux x86_64)

```bash
./scripts/install-godot.sh
./scripts/check-godot.sh
.local/bin/godot --path . --editor   # Godot editöründe aç
.local/bin/godot --path .            # oyunu çalıştır
```

Kurulum betiği resmî Godot **4.8 stable** paketini sabit SHA-256 ile doğrular. Bu ağda indirme engellenirse resmî kaynak kodundan GL Compatibility editör derler (C++ derleyici, Python 3 + `venv`, `curl`, `tar`, `pip` gerekir ve uzun sürebilir). Bu kaynak derlemesi Wayland, Vulkan ve SDL içermez; oyun GDScript/Compatibility ile çalışır. C#/.NET kullanılmaz. Godot ikilisi, `.godot/` önbelleği, `build/` ve `dist/` paketleri Git'e eklenmez. Kurulu 4.8 için `GODOT_BIN=/godot/yolu ./scripts/check-godot.sh` kullanılabilir.

`check-godot.sh` içe aktarır, ana sahneyi başsız açar ve şu beş testi çalıştırır: `test_campaign.gd`, `test_military.gd`, `test_war_ai.gd`, `test_strategy.gd`, `test_strategy_ui.gd`. Uzun sefer testi yıllarca gün ilerletir, gerçek JSON kaydından devam eder; ayrıca **23 devletin tamamında ikişer yıllık** savaş/ticaret/AI/kayıt tutarlılığını tarar. Şehir testleri pazarın gerçek bütçeye, nüfusun asker/ayaklanmaya bağlılığını ve v4→v5 kayıt geçişini sınar. UI testleri **23 devletin tamamında 1280×720**, ayrıca beş sekme ve menü için **1366×768** yerleşimi, 100 ayrı şehir noktasını, bütçe eylemlerini ve düğmeleri sınar. CI grafik oturumundaki gerçek Godot görüntüleri [`docs/screenshots/`](docs/screenshots/) altındadır. Bunlar grafik masaüstü/perf ölçümünün yerine geçmez.

## Kaynaklar ve yapı

```text
project.godot           Godot 4.8 projesi
scenes/                 menü ve oyun sahneleri
scripts/core/           veri odaklı dünya, askerî/diplomatik ve stratejik simülasyon
scripts/map/            tek CanvasItem üzerinde atlas ve siyasi/huzur haritası
scripts/ui/             ekranlar, strateji divanı ve ortak tema
scripts/saving/         sürümlü kayıt, yedek ve doğrulama
data/scenarios/          1444 devlet/eyalet/yol ve 100 şehir verisi (JSON)
data/maps/              vektör atlası (JSON)
assets/fonts/            OFL lisanslı arayüz fontları
tools/                   atlas oluşturucu ve Natural Earth kaynak verisi
tests/                   başsız entegrasyon, uzun sefer ve UI testleri
export_presets.cfg       Windows x64 dışa aktarma ayarları
scripts/build-windows.ps1      Windows test ve tamamen çevrimdışı ZIP
scripts/make-windows-launcher.sh  doğrulanmış .pck + ilk açılış kurucusu
downloads/               tek tıklamalı Windows başlatıcı ve SHA-256
docs/GDD.md              tasarım, matematik ve yol haritası
```

Kıyılar/göller Natural Earth 50m kamu malı verilerinden; iki katmanlı kıyı çizimi ve arazi işaretleri yalnızca hafif vektör kartografisi. İç eyalet sınırları bu proje için **şematik Voronoi geometrisinden** üretilmiştir; fetihte güncellenen ayrı ülke konturları da bu şematik geometrinin ortak kenarlarıdır, gerçek 1444 sınırları değildir. Bağlantılar senaryoda ayrıca tanımlanır; çizimden tarihsel yürüyüş rotası çıkarılmaz. Veri/font kaynakları ve lisansları `tools/source/README.md` ile `assets/fonts/README.md` içinde belirtilir. Harita üreticisi yalnız içerik geliştirirken Shapely ister; oyunu oynarken Python veya dış paket gerekmez.
