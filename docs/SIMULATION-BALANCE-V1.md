# Simulation Quality & Balance v1 — ölçüm ve sonuç

**27 Aralık 2026 · Godot 4.8 · iki mevcut sefer · kaynak tabanlı Boğazlar atlasına yeni tarihsel iddia yok.** Bu çalışma bir tarihsel nüfus/ordu kalibrasyonu değil: varsayılan Batı Avrasya'nın 23 devleti, 50 şematik eyaleti ve 100 yerleşimi ile ayrı Boğazlar diliminin 2 devleti, 11 modern referans hücresi ve kara/deniz grafı korunmuştur. Tüm üretim, pazar, hazine ve asker değerleri **oyun dengesi katsayılarıdır**; poligon yüzölçümü tarihsel üretkenlik ölçüsü değildir.

## Yöntem ve tekrarlanabilirlik

Değişiklik **öncesi** dört 10 yıllık JSON [`docs/balance/raw/before-*.json`](balance/raw/) içinde sürümlüdür (baz commit `9251276`). **Sonrası** bire bir karşılaştırma [`after-*.json`](balance/raw/) içindedir; ayrı **eşleşmemiş** 20 yıllık sağlamlık koşuları [`after20-*.json`](balance/raw/) içindedir. Eşlenik kontrollü karşılaştırma `before-sensitivity.json` ↔ `after-sensitivity.json` dosyalarıdır. Başlangıç `1444-01-01` / `1444-11-11`, bitiş onuncu yıldönümü (`3653` / `3652` gün). Oyuncu **pasif gözlemci**: komut vermez; bekleyen kurgusal olayda iki koşuda da açıkça `decline` seçilir. Her senaryoda iki ayrı gözlemci kullanılır; bunlar rastgele tekrarlar değil, farklı oyuncu/AI rollerinde deterministik koşulardır. Aylık maliye, ikmal/ordu, gemi, savaş/kuşatma ve yıllık ülke durumları kaydedilir. Beşinci yılda **gerçek diske kayıt → yükleme → 60 gün aynı devam** dört 10 yıllık ve dört 20 yıllık koşuda da eşittir.

Yeniden üretim (Godot 4.8 `GODOT_BIN` veya `.local/bin/godot` ile):

```bash
./scripts/check-godot.sh
PYTHONPATH=.local/maptools python3 tools/historical/test_atlas.py
# Sabitlenmiş dört kaynak blob'u varsa: tools/historical/README.md
PYTHONPATH=.local/maptools python3 tools/historical/build_marmara.py --source-dir .local/historical --check
for scenario_observer in \
  western_eurasia_1444:england western_eurasia_1444:ottomans \
  marmara_source_1444:byzantium marmara_source_1444:ottomans; do
  scenario="${scenario_observer%%:*}"
  observer="${scenario_observer#*:}"
  .local/bin/godot --headless --path . --script res://tools/balance_audit.gd -- after "$scenario" "$observer" 10
done
.local/bin/godot --headless --path . --script res://tools/balance_sensitivity.gd -- after
```

Audit çıktıları önce Git dışı `build/balance/` klasörüne yazılır; **bu raporun** dört 10 yıllık `after` dosyası oradan `docs/balance/raw/` içine sabitlenmiştir. 20 yıl için komuttaki `10` yerine `20` kullan; dosyalar aynı geçici ada yazıldığından 10 yıllık çıktıları önceden ayrı yere kopyala. Öncesi duyarlılık, mevcut kontrollü fikstürle ve eski kuşatma katsayısıyla tekrar çalıştırıldı: yeniden üretilen JSON, commit edilmiş `before-sensitivity.json` ile **tam eşit**. Her dosyanın `years` ve `phase` alanını karşılaştırmada denetle; `build/` altındaki ara deneyleri kanıt sayma.

## Önce → sonra: pasif seferler

| Senaryo / pasif oyuncu | Canlı devletlerin eksi hazineli **devlet-ayları** | Savaş ilanı / sonuçlanan | Yok olan devlet | 10. yıldaki gemi | 5. yıl kayıt + 60 gün |
| --- | ---: | ---: | ---: | ---: | --- |
| Batı Avrasya · İngiltere | **100 → 0** | 1/1 → 1/1 | 1 → 1 | 0 → 8 | PASS → PASS |
| Batı Avrasya · Osmanlı | **180 → 0** | 0/0 → 0/0 | 0 → 0 | 0 → 8 | PASS → PASS |
| Boğazlar · Bizans | **0 → 0** | 1/1 → 1/1 | 1 → 1 | 1 → 1 | PASS → PASS |
| Boğazlar · Osmanlı | **105 → 0** | 0/0 → 0/0 | 0 → 0 | 0 → 0 | PASS → PASS |

Tüm dört son koşuda savaş çifti tekrarı, 180 günü aşan fetihsiz savaş ve ufukta açık savaş **0**. Fakat bu tablo savaşı çoğaltmış **değildir**: Batı Avrasya'da Osmanlı oyuncu kaldığında 10 yılda **hiç savaş çıkmaz**. İngiltere gözleminde Osmanlı, Batı Avrasya Bizans'ını 91. günde açtığı savaşta 5 gün sonra yok eder. Boğazlar'da Bizans oyuncuyken Osmanlı 273. günde ilan edip 36 günde kazanır; gerçek kuşatma 31 günde teslim olur, 10 liman-abluka günü ve 23 denizde-filo günü vardır. Bizans'ın hayatta kaldığı pasif Osmanlı koşusunda borç düzelmesi **savaşsız** ölçülür; fetih gerçekleşen diğer koşulda yaşayan devlet-ayları ölçütü, yok olan devleti hesaba katmaz.

| 10. yıl karşılaştırması | Önce hazine | Sonra hazine | Eksi hazine ayları (önce → sonra) |
| --- | ---: | ---: | ---: |
| İskoçya · İngiltere gözlemi | −127,2 D | **+138,9 D** | 98 → 0 |
| İskoçya · Osmanlı gözlemi | −85,9 D | **+136,9 D** | 96 → 0 |
| Batı Bizans · Osmanlı gözlemi | −15,1 D | **+116,7 D** | 82 → 0 |
| Boğazlar Bizans · Osmanlı gözlemi | −251,2 D | **+61,9 D** | 105 → 0 |
| Fas · İngiltere/Osmanlı gözlemi | +1,8 D | **+144,8 D** | 2 → 0 |

Sonraki dört **eşleşmemiş 20 yıllık** koşunun tamamında da eksi hazineli canlı devlet-ayı `0`, beşinci yıl disk/kayıt devamı PASS ve ilk 10 yıllık yıllık gözlemler kayıtlı 10 yıllık dosyalarla aynıdır. Ancak 20. yılda Batı Avrasya medyan hazine İngiltere/Osmanlı gözleminde **2895,1 / 2435,0 D**, Boğazlar Bizans gözleminde hayatta kalan Osmanlı hazinesi **8008,9 D** olur; aynı koşulda savaş sayıları hâlâ `1/0/1/0`'dır. Bu uzun dönem **gelir birikimi ve diplomatik durağanlık** açık denge riskleridir; 20 yıllık sonuçlar için eşlenik `before` yoktur ve bu rakamlar çözülmüş bir iktisat dengesi olarak sunulmaz.

## Yapılan küçük, ölçülebilir ayarlar

- **Başlangıç gelirleri:** İskoç Highlands/Lothian üretimi `4/7 → 8/12`, Aberdeen ve Edinburgh pazar seviyesi `0 → 1`; Batı Bizans başkenti `8 → 11` ve Galata pazarı `0 → 1`; Fas Fes/Marakeş üretimi `7 → 8`, pazarları `0 → 1`. Moskova ve Tilimsan pazarlarının başlangıç seviyesi `0 → 1`. Bunlar yeni eyalet/şehir, kaynak iddiası veya havadan aylık para **değildir**: var olan `monthly_balance()` ile gerçek vergi/ticarete etki eder, sonraki AI yatırımları harcamaya ve bakıma tabidir.
- **Kaynaklı Boğazlar başkenti:** modern hücrenin küçük çizili alanının `production=2` doğurması başkent bütçesini bozuyordu. `marmara_config.json` içindeki **açık denge istisnası** `production=12`, ana kent pazarı `1 → 3` olarak türetilir. `build_marmara.py` bu istisnayı doğrular ve ayrı `naval_map` bağlantısını çıktıda korur. Poligon, sahip, kara rotası, üç geçilemeyen `sea_links`, kaynak blob'ları **değişmedi**. Yeni seferler yeni değerle açılır; mevcut **v6** kayıttaki `production=2, market=1` değerleri yüklemede değiştirilmez (test edilmiştir).
- **Savaş ve toparlanma:** Yalnız iki AI'nın savaşı, gerçek skorun mutlak değeri ≥20 ve en az 14 gün geçtiyse erken barış yapabilir; toprak iadesi yok, mevcut 90 günlük ateşkes var. Oyuncunun savaşı otomatik kapatılmaz. Barışta ordusunu kaybeden AI, hazine rezervi ve pozitif aylık neti yetiyorsa mevcut asker-toplama komutuyla ayda en çok bir kez **ücret ve nüfus ödeyerek** 2.000 kişilik savunma kuvvetine kadar döner. Kontrollü Fransa–Burgonya savaşında önce gerçek Flandre fethi, 14. günde skor `23` ile barış, Burgonya'ya 1 eyalet ve normal ateşkes kalır; bu **zorlanmış fikstürdür**, pasif 10 yıllık savaş sayısı olarak gösterilmez. Erken barışın tek başına tekrarlı savaş/yok oluşu önlemediği ara deneyler nihai denge sonucuna dahil edilmemiştir; otomatik savaş izni ve diplomatik `+3/ay` korunmuştur.
- **Filo ve kuşatma:** Hazinesi ≥220 D ve aylık neti ≥1 D olan limanlı AI, barışta en fazla **bir kadırgayı** kendi limanında ücretle alır (`24 D + aylık 0,4 D`); denizde hayalî abluka/çıkarma başlatmaz. Batı Avrasya'daki 10. yıl `8` gemi buna karşılık gelir; Boğazlar'daki savaşta mevcut gerçek filo hareketi korunmuştur. 200 topçunun üç günlük kuşatma atımına katkısı `200/130 → 200/60` olur; aynı mevcut `progress / supplies / morale` sistemi işler. Kontrollü iki senaryoda kuşatma düz `43 → 43 gün`, **200 topçuyla `37 → 28 gün`**, +2 kuşatma komutanı `22 → 22`, ekipman `28 → 28`, kadırga ablukası `22 → 22` gündür. Meydan savaşı tahminleri iki tarafta değişmez; topçulu kuşatma anında bitmez.

**Negatif örnek unutulmadı:** Boğazlar Bizans'ına senaryo dışı başlangıç `−80 D`, `20` istikrar, `85` huzursuzluk ve yüksek vergi verildiğinde 730 günde **1 gerçek isyan**, bitiş `−91,7 D` ve `7,4` istikrar gözlendi. v1, zorla oluşturulan mali/siyasi çöküşü imkânsız kılmaz; 10–20 yıllık pasif başlangıç düzeltmesi bütün oyuncu kararları/savaşları için garanti değildir.

## Doğrulama, görünüm ve sınırlar

- Yerelde Godot 4.8 `--import`, ana sahne açılışı ve **dokuz** test paketi PASS: eski sekiz pakete `tests/test_balance.gd` eklendi. Yeni test iki senaryoda 10. yıl, her yaşayan ülke-ayında eksi hazine olmadığını, beşinci yıl disk/60 gün eşitliğini, eski v6 ekonomik değerlerini korumayı, bozuk v6'yı atomik reddetmeyi, ücretli AI toparlanmasını, dürüst deniz inşasını, skorlu AI barışı/oyuncu denetimini, gerçek 200-topçu kuşatmasını ve ağır borç/isyanı kontrol eder. Eski v1–v5 göçü ayrıca eski paketlerce sınanır. `build_marmara.py --check`, bağımsız Shapely atlas/deniz grafı, `gdformat --check`, `gdlint`, `git diff --check` PASS. Aynı değişikliklerin [Linux Godot/topoloji/görsel CI çalışması](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52151249776) ile [Windows 2022 Godot 4.8 test/export/ZIP artifact çalışması](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52151249788) **PASS**. Öncesi kadrajlar `8a3a9b7`, sonrası gerçek kadrajlar CI'nin `659a784` commit'indedir.
- Karşılaştırılabilir **gerçek Godot grafik oturumu** kadrajları: 10. yıl Batı Avrasya/İngiltere gözlemi, İskoçya bütçesi (1280×720); Boğazlar/Bizans gözlemi, fetihten sonra Osmanlı bütçesi (1366×768). İkinci çift, Bizans'ın **savaşsız** hayatta kaldığı Osmanlı-oyuncu denemesinin görseli değildir. CI kadrajları oynanış ve GPU performans deneyi yerine geçmez.

| Aynı Godot seferi ve kadraj | Önce | Sonra |
| --- | --- | --- |
| Batı Avrasya · 10. yıl İskoçya bütçesi | ![Batı önce; gerçek Godot, İskoçya hazinesi −127,2 D](screenshots/balance-before-west-1280.png) | ![Batı sonra; gerçek Godot, İskoçya hazinesi +138,9 D](screenshots/balance-after-west-1280.png) |
| Boğazlar · 10. yıl Osmanlı bütçesi | ![Boğazlar önce; gerçek Godot, Osmanlı hazinesi 148,8 D](screenshots/balance-before-marmara-1366.png) | ![Boğazlar sonra; gerçek Godot, Osmanlı hazinesi 292,6 D](screenshots/balance-after-marmara-1366.png) |
- Güncel tek-tık Windows başlatıcı paketindeki `.pck` ayrı Linux Godot 4.8 `--main-pack` açılışını geçti; iki atlas, iki senaryo, iki şehir ve iki deniz JSON'unun **ZIP içindeki PCK içerikleri** kaynak dosyalarla eşit doğrulandı. [`GRAND-DOMINION-win64-launcher.zip`](../downloads/GRAND-DOMINION-win64-launcher.zip) SHA-256: `f424da261bbe3e8da031bc8b6bc1e27c246cc8f1dc9a3af997bd83f194d855cc` ([denetim dosyası](../downloads/GRAND-DOMINION-win64-launcher.zip.sha256)). Çalıştırıcı ilk açılışta doğrulanmış resmî Godot Windows EXE'sini indirir; bu Linux PCK smoke **Windows'ta ilk-çalıştırma deneyi değildir**. Doğrudan offline Windows export ve ZIP, yukarıdaki yeni Windows CI artifact'ıdır. `build/` altındaki geçici GDScript'lerin sınıf kaydını kirletmemesi için import/export öncesi `.gdignore` oluşturulur.
- JSON `headless_audit_ms` öncesi→sonrası sırasıyla `1304→1825`, `1257→1746`, `376→483`, `266→370` ms; en yüksek yeni Linux headless `VmHWM = 142548 KB`. Eşzamanlı yerel işler ve makine farkı nedeniyle hız/maliyet kıyası **hedef Windows cihazda FPS ya da gerçek oyun RAM ölçümü değildir**. Hedef **AMD A9-9420 / Radeon R5 / 4 GB / Windows 10**, 1280×720 Compatibility'de **30+ FPS ve <1 GB RAM: NOT VERIFIED**. Gerçek cihazda uzun sefer ve yoğun deniz/kuşatma anı ölçümü gerekir.
- Kalan riskler: pasif AI diplomasisi bazı 10/20 yıllık çalışmalarda tam barışa kilitlenir; kaynaklı dilimde Bizans oyuncuyken 36 günde yıkılır; 20 yılda bazı hazineler aşırı büyür. Otomatik kadırgalar barışta limandadır, dünya genelinde deniz ticareti/savaşları varmış gibi yorumlanmaz. Grafik görüntüleri, şematik Batı atlasına tarihsel 1444 siyasi kesinlik kazandırmaz.
