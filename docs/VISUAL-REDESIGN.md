# GRAND DOMINION · 1444 görsel yenileme

**İlk görsel yenilemenin kapsamı:** 23 devlet / 50 eyalet / 100 yerleşimli v5 prototipinin 2D haritası ve bilgi mimarisi; **o aşamada** simülasyon/kayıt değişmemişti. Ardından [Military & Naval Expansion v1](MILITARY-NAVAL-EXPANSION.md) mekanikleri v6'ya taşıdı ve aşağıdaki `after-*` PNG'ler tekrar alınabilir. PNG'ler maket değil, GitHub Actions'ta Xvfb + Godot 4 Compatibility ile **gerçek çizilmiş karelerdir**; yeni yakalamanın durumunu genişleme raporundan izle.

## Önce / sonra

| Ekran | Önce | Sonra |
| --- | --- | --- |
| Sefer · 1280×720 | ![Eski oyun arayüzü](screenshots/before-game-1280.png) | ![Yenilenmiş oyun arayüzü](screenshots/after-game-1280.png) |
| Şehir · yaklaşık 1366×768 | ![Eski şehir paneli](screenshots/before-city-1366.png) | ![Yenilenmiş şehir paneli](screenshots/after-city-1366.png) |
| Menü · yaklaşık 1366×768 | ![Eski menü](screenshots/before-menu-1366.png) | ![Yenilenmiş menü](screenshots/after-menu-1366.png) |

Yeni [1366×768 ana oyun](screenshots/after-game-1366.png) ve [1366×768 ekonomi defteri](screenshots/after-economy-1366.png) ayrıca incelenebilir. Eski 1366 isimli PNG'ler teknik olarak **1365×768** çizilmişti; yeni yakalama aracı pencere/viewport boyutunu eşitleyerek **tam 1366×768** dosya üretir. Görüntülerin kaynak kodu `tools/visual_capture.gd`; CI komutları `.github/workflows/godot-check.yml` içindedir.

### Ne değişti?

- **Üst şerit:** Temsili (tarihsel bayrak olmayan) ülke nişanı, ülke, tarih, hazine, gerçek aylık gelir/gider, nüfus ve bilgi puanı bir arada. Kayıt, harita, Divan ve menü düğmeleri korunur.
- **Sağ bilgi hiyerarşisi:** İlk görsel yenilemenin Eyalet, Şehir, Ordu, Diplomasi, Bütçe beşlisine genişlemede **Filo** eklendi: güncel panel `EYALET / ŞEHİR / ORDU / FİLO / DİPLO / BÜTÇE`. Eyalette halk/üretim, yönetim, savunma/liman/kuşatma; ordu ve filo sekmesinde gerçek emirler vardır. Bütçe vergi/ticaret/ordu/filo giderlerini doğrudan `WorldState.monthly_balance()` üzerinden gösterir.
- **Alt şerit:** Duraklatma, 1× / 2× / 3× / 5×, harita yakınlaştırma ve eylem sonucu veren sefer günlüğü bir arada. Menü/şehir/ordu/savaş/kayıt akışları gerçek düğmelere bağlı kalır.
- **Kartografi:** Natural Earth 50m kıyı/göl poligonları üzerine hafif vektör sahanlığı ve senaryo arazisine göre seyrek işaretler. Eyalet dikişleri ince; ayrı ülke sınırları iki tonlu ve fetihte **canlı sahipliğe göre** güncellenir. Başkent elması, seçili eyalet vurgusu, yakınlaştırmaya göre ülke/eyalet/kent etiketleri ve sadeleştirilmiş asker sayıları eklenir. Tek CanvasItem çizimi; shader/blur/glow veya ilave harita düğümleri yoktur.
- **Görsel dil:** Kömür-lacivert zemin, altın vurgu, açık metin, yerleşik Manrope/Cinzel fontları, eşit aralıklar ve tutarlı eylem hiyerarşisi.

### Dürüst coğrafya ve veri sınırı

**Kıyı ve göller Natural Earth 50m verisidir. İç sınırlar gerçek 1444 sınırları değildir.** 50 eyalet poligonu senaryo noktalarının Voronoi hücrelerinden üretilir. `frontiers` dizisi bu hücrelerin ortak kenarlarını içerir; ayrı çizim tarihi bir sınır rekonstrüksiyonu sayılmaz. Şehir/yerleşim adları ve nüfusları da temsili oyun verisidir. Daha doğru geometrinin oluşturulması bu görsel yenilemenin yerine geçmiş değildir.

### Değişen ana dosyalar

- Harita/veri: `scripts/map/map_canvas.gd`, `tools/build_atlas.py`, `data/maps/atlas_1444.json`.
- Ekran/tema: `scripts/ui/game_screen.gd`, `ui_style.gd`, `context_dock.gd`, `province_panel.gd`, `city_panel.gd`, `country_ledger.gd`, `economy_panel.gd`, `diplomacy_panel.gd`, `main_menu.gd`.
- Doğrulama/yayın: `tests/test_campaign.gd`, `tests/test_strategy_ui.gd`, `tools/visual_capture.gd`, `.github/workflows/godot-check.yml`, `docs/screenshots/`, `downloads/GRAND-DOMINION-win64-launcher.zip` ve SHA-256 özeti. Kılavuzlar `README.md`, `docs/GDD.md`, `docs/STRATEGY.md`, `docs/WINDOWS.md` ve paket içi `docs/WINDOWS-LAUNCHER.txt` / `docs/WINDOWS-OFFLINE.txt`.

### Doğrulama durumu

**İlk görsel yenileme PASS (v5 dönemi):** Godot 4.8 Compatibility proje içe aktarma/başsız açılış; o tarihte beş regresyon paketiyle menü, 23 devlet/100 kent seçimi, gerçek bütçe/vergi, ordu/diplomasi ve eski kayıtlar; iki çözünürlükte panel/sığma kontrolü ve gerçek Godot PNG. **v6 genişlemesi aşamasında** sekiz paket PASS idi; güncel `./scripts/check-godot.sh` dokuzuncu [10 yıllık denge testini](SIMULATION-BALANCE-V1.md) de çalıştırır. Gerçek filo/kuşatma emri ve görsel karşılaştırma [genişleme raporundadır](MILITARY-NAVAL-EXPANSION.md). Windows başsız export/CI ve launcher ZIP doğrulaması ayrı kanıttır, hedef cihaz FPS/RAM testi değildir.

**NOT VERIFIED:** AMD A9-9420 / Radeon R5 / 4 GB Windows hedef cihazında FPS, RAM ve uzun süreli grafik performansı; elle fare/klavye UX oturumu; tüm kontroller için erişilebilirlik/a11y denetimi; tarihsel 1444 iç sınırları ve nüfus doğruluğu. Bu maddeler PASS olarak sunulmamalıdır.
