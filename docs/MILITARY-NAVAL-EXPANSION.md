# GRAND DOMINION · Military & Naval Expansion v1

**Kapsam (27 Aralık 2026):** Eski 1444 şematik Batı Avrasya (23 devlet, 50 eyalet) ve ayrı kaynaklı Boğazlar (2 devlet, 11 referans hücresi) seferleri korunur; **yeni harita bölgesi yoktur**. Deniz, eski kara/boğaz yollarından bağımsız bir grafla oynanır. Hesaplar tarihsel asker/liman sayımı değil **oyun dengesi**; varsayılan sınırlar ve yerleşim nüfusları temsili, kaynaklı sınırlar yaklaşık dönemsel yayılımlardır. Çalışmayan ittifak/vasallık/koalisyon varmış gibi gösterilmez. Sayılar ve zamanlama için [strateji kuralları](STRATEGY.md); kaynak/atıf için [Historical World Foundation](HISTORICAL-WORLD-FOUNDATION.md).

## Çalışan emirler ve oyuncunun karar döngüsü

| Alan | Oyun verisi ve gerçek eylem | Etki ve kısıt |
| --- | --- | --- |
| **Ordu** | Piyade (1.000 / 20 duka), süvari (500 / 26), araştırma ≥1 ile topçu (200 / 34); komutan manevra, hücum, kuşatma eğitimi | Eyalet nüfusu/hazine düşer; bileşim, moral, disiplin, ikmal, arazi, araştırma, yorgunluk ve komutan muharebe gücü/hareketi değiştirir. Tek ordu toplu veridir, asker başına Node yoktur. |
| **Liman ve filo** | Seçilmiş limanda kadırga (24) veya taşıma (18) inşa et, limanı geliştir. `FİLO` panelinde filo seç; denize açıl, komşu zona seyret, uygun kıyıya yanaş. | Deniz bağı 5, ayrılma/yanaşma 2 gün; her taşıma 2.500 asker kapasitesi. Kadırga açık denizde savaşır ve düşman kıyısında abluka uygular. Liman seviyesi abluka direncini, gemiler aylık gideri etkiler. Uzun ikmalsiz seferde moral/gemi/yük kaybı olur. |
| **Taşıma ve çıkarma** | Kendi limanındaki orduyu uygun filoya yükle; savaşta olduğun **kalesiz** düşman limanına filo yanaştıktan sonra karaya çıkar. | Yük gemide tek yerde gösterilir; kara ordusuna hayalet rota açılmaz. Gerçek meydan muharebesi ve başarılıysa sahiplik değişimi olur. Düşman kalesine doğrudan denizden çıkarma/kuşatma yapılamaz. |
| **Kale ve kuşatma** | Kaleli eyalette meydan zaferi hemen toprak vermez. Bitişik saldıran ordu kuşatmayı başlatır; `ORDU` panelinde erzak konvoyu/ekipman satın al veya çekil; `EYALET` ve haritada ilerleme görülür. | Her 3 günde ilerleme/erzak/savunma morali güncellenir. Topçu, kuşatma becerisi ve abluka hızlandırır; kötü ikmal durdurur. Erzak biterse zayiatla kesilir, teslim olunca eyalet devredilir ve kale yıpranır. |
| **AI ve diplomasi** | Kara sınırında zayıfsa savunma/hazırlık, üstünse saldırı; uygun güç, ikmal, hazine, istikrar, ilişki ve ateşkeste 91 günde bir AI **kendiliğinden savaş ilan eder**. | Haftalık cephe/filo ve kuşatma ikmali, aylık ekonomi/asker/kadırga, 28 günlük sınır hazırlığı. AI–AI barışı bazı koşullarda otomatik; oyuncu barışı mevcut 14 günlük kuralı izler. Oyuncuyla otomatik ittifak/ticaret pazarlığı yoktur. |

İki senaryonun statik `data/naval/*.json` dosyası kara yollarını **değiştirmez**. Batı Avrasya: **10 oynanış zonu, 11 deniz bağı, 20 seçilmiş liman adayı**; hatlar/kıyılar şematik, 1444 liman envanteri değildir. Boğazlar: fiziksel Natural Earth deniz zonları üzerinde **5 zon, 4 elle seçilmiş bağ, 7 liman adayı**. Shapely testi bu küçük dilimde zon temasını ve kıyıya yakınlığı denetler; bu, tarihsel liman varlığını **kanıtlamaz**. Atlasın üç `sea_links` kenarı hâlâ **geçilemez** ve kara yoluna çevrilmez.

**Oynamak için:** Kendi kıyı eyaletini seç → `FİLO` ile taşıma/kadırga inşa et → kapasite yeterliyse `ORDUYU YÜKLE` → filoyu komşu zondan geçir → savaş ilan edilmiş kalesiz limana `KIYIYA YANAŞ` → `KARAYA ÇIKAR`. Kale için karadan komşu eyalete saldır, meydan zaferi ardından `ORDU` panelinde erzak/ekipman/çekilmeyi yönet. `KAYDET`/devam iki seferin ayrı slotlarını kullanır.

## Kayıt ve veri güvenliği

**v6 kayıt** ordu bileşimi, moral/disiplin/komutan, gemiye yükleme, filo/gemi/seyir, liman seviyesi ve kuşatma durumunu taşır; atlas geometrisini taşımaz. Eski varsayılan v1–v5 ile Boğazlar v5 kayıtları açılır: önceki askerler piyade, yeni filolar ve kuşatmalar boş, limanlar senaryodaki ilk düzey olur. Ön doğrulama bozuk filo rotası/limanı/yük eşleşmesi, sahte liman, hatalı asker bileşimi, imkânsız kuşatma/savaş ilişkisini **canlı seferi değiştirmeden** reddeder; önceki sağlam kayıt yedeklenir. Donanma ve kuşatma durumu JSON diske yazılıp yeniden yüklendiğinde devam aynı sonucu üretir.

## Doğrulama — yalnız çalıştırılanlar

| Durum | Komut / kanıt | Ne doğrulandı? |
| --- | --- | --- |
| **PASS · Linux Godot 4.8 headless** | `./scripts/check-godot.sh` | Proje içe aktarma, başsız açılış; `test_campaign`, `test_military`, `test_war_ai`, `test_strategy`, `test_strategy_ui`, `test_historical`, `test_expansion`, `test_expansion_ui` **sekiz paket** PASS. Eski 23 devletin ikişer yıllık taraması ve 3+ yıllık JSON devamı; yeni iki seferde 750 gün + kayıt sonrası 30 günlük eşitlik; gerçek filo/yük/çıkarma/kuşatma düğmeleri ve 1280×720/1366×768 sığma. |
| **PASS · bağımsız geometri** | `PYTHONPATH=.local/maptools python3 tools/historical/test_atlas.py` | 11 hücre, 10 kara kenarı ve üç geçilemeyen `sea_links`; küçük deniz grafında 5 zon/4 bağ/7 limanın fiziksel zon/kıyı yakınlığı; büyük grafın 10 zon/11 bağ/20 liman **şematik** olduğu açıkça işaretlenir. |
| **PASS · yerel .pck paket smoke** | `./scripts/make-windows-launcher.sh`; [SHA-256](../downloads/GRAND-DOMINION-win64-launcher.zip.sha256): `c5054f5cc34d7feaf82aba0b1c76fa8d4c1e48b46b0aa2853c3c8f32f54dd443` | Godot 4.8 ile paket export/açılış; iki `data/naval/` JSON'u ve kaynaklı atlas/olay PCK'de. Tek tıkla Windows başlatıcı **Windows EXE üzerinde yeni grafik/performans testi değildir**. |
| **NOT VERIFIED · yeni Windows native CI/export** | `Windows portable package` işinin genişleme commit'inde başarılı sonucu gerekir | Eski `990eaec` Windows CI başarısı yeni v6'nın kanıtı değil. |
| **NOT VERIFIED · yeni Godot grafik yakalaması** | `Godot 4 checks / visual-capture` işinin genişleme commit'inde başarılı sonucu gerekir | Önce/sonra dosyalarının *sonra* tarafı grafik işinin bitmesiyle gerçek Godot PNG'si olarak yayımlanacak. Başsız UI testi görüntü yerine geçmez. |

Önceki tarihsel referans diliminin [Godot/topoloji/görsel CI'sı](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52139141441) ve [Windows CI'sı](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52139141401) `990eaec` içindir; **yeni genişlemenin CI kanıtı değildir**.

## Gerçek Godot görüntüleri: önce / sonra

Aşağıdaki *önce* kareleri ilk kaynaklı dilimden sonra Godot'un çizdiği eski PNG'lerin **değiştirilmemiş kopyalarıdır**; yeni `after-*`/`historical-*` ve `expansion-*` kareleri aynı `tools/visual_capture.gd` aracının Xvfb + Compatibility çalışmasıyla elde edilecek. PNG boyutları dosyanın içinde doğrulanır; görseller çizim maketi, yeniden örneklenmiş kolaj veya FPS kanıtı değildir.

| Aynı sefer/kadraj | Önce — beş sekmeli v5 | Sonra — altı sekmeli v6 (grafik CI tamamlandığında) |
| --- | --- | --- |
| **Batı Avrasya, 1280×720** | ![v5 şematik sefer, gerçek Godot](screenshots/before-expansion-game-1280.png) | ![v6 şematik sefer, Godot yakalama](screenshots/after-game-1280.png) |
| **Kaynaklı Boğazlar, 1366×768** | ![v5 Boğazlar seferi, gerçek Godot](screenshots/before-expansion-marmara-1366.png) | ![v6 Boğazlar seferi, Godot yakalama](screenshots/historical-game-1366.png) |

Yeni etkileşim görünümleri: [Batı Avrasya filo · 1280](screenshots/expansion-naval-1280.png) · [1366](screenshots/expansion-naval-1366.png) · [Boğazlar filo · 1280](screenshots/expansion-marmara-naval-1280.png) · [1366](screenshots/expansion-marmara-naval-1366.png) · [gerçek kuşatma · 1366](screenshots/expansion-marmara-siege-1366.png). **Grafik CI tamamlanana kadar bu yeni dosyaların PASS durumu yoktur.**

## Değişen ana dosyalar

- **Veri:** `data/naval/{western_eurasia_1444,marmara_source_1444}.json`; iki mevcut `data/scenarios/{1444,marmara_1444}.json` yalnızca `naval_map` referansı alır. Atlas sınırları ve geçilemez deniz bağlantıları yeni bölgelerle değiştirilmez.
- **Simülasyon/kayıt:** `scripts/core/military_director.gd`, `battle_director.gd`, `naval_director.gd`, `siege_director.gd`, `naval_ai_director.gd`, `naval_save_validator.gd`, `world_state.gd`, `war_director.gd`, `strategy_director.gd`, `event_director.gd`; ortak `SaveManager` yedekleme/atomik akışı korunur.
- **Arayüz/harita:** `scripts/ui/{army_expansion_panel,naval_panel,game_screen,province_panel,context_dock,campaign_feedback,diplomacy_panel,economy_panel}.gd`; `scripts/map/map_canvas.gd`. Filo/kuşatma göstergesi tek harita çiziminde; eylem düğmeleri gerçek dünya durumuna bağlı.
- **Test ve dağıtım:** `tests/{test_expansion,test_expansion_ui,test_military,test_war_ai,test_strategy,test_strategy_ui}.gd`; `tools/historical/test_atlas.py`, `scripts/check-godot.sh`, `scripts/build-windows.ps1`, `scripts/make-windows-launcher.sh` (yeniden çalıştırıldı), `tools/visual_capture.gd`, `.github/workflows/godot-check.yml`, Windows başlatıcı ZIP/özet ve ilgili README/kılavuzlar. Geçici tanı betiği depodan çıkarıldı.

## NOT VERIFIED / kasıtlı olarak uygulanmayanlar

- **Hedef fiziksel cihaz:** AMD A9-9420 / Radeon R5 / Windows 10 / **4 GB RAM** üzerinde elle oynama, 30 FPS ve oyun RAM'inin 1 GB altında kalması **ölçülmedi**. Godot headless/CI ve görüntü yakalama bunu kanıtlamaz. Büyük haritada CPU/profil, uzun grafik oturumu ve erişilebilirlik/a11y ayrıca sınanmalı.
- 1444'ün kesin siyasi/idari sınırları, gerçek nüfus ve tarihsel birlik/gemi/liman envanteri, kaynak kapsamındaki boşlukların sahipliği, Batı Avrasya deniz grafının fiziksel/historik kıyı uyumu, 150–2.000+ eyalette performans ve tüm dünya kapsamı doğrulanmadı.
- **İttifak, vasallık, koalisyon**, çok devletli barış pazarlığı/toprak iadesi, bağımsız isyancı ordusu, okçu/denizcilik teknoloji ağacı, tam kültür/din ve kapsamlı tarihsel olay zinciri **uygulanmadı**. Kaleli düşman kıyısına denizden doğrudan çıkarma tasarlanmadı; kaleye karadan kuşatma gerekir.
