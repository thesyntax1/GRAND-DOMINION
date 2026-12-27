# GRAND DOMINION · 1444 görsel yenileme

**Kapsam:** Oynanabilir 23 devlet / 50 eyalet / 100 yerleşim prototipinin 2D haritası ve bilgi mimarisi. Simülasyon, ekonomi, zaman ve v5 kayıt biçimi değiştirilmedi. Aşağıdaki PNG'ler bir tasarım maketi değil, GitHub Actions'ta Xvfb + Godot 4 Compatibility ile **gerçek çizilmiş karelerdir**.

## Önce / sonra

| Ekran | Önce | Sonra |
| --- | --- | --- |
| Sefer · 1280×720 | ![Eski oyun arayüzü](screenshots/before-game-1280.png) | ![Yenilenmiş oyun arayüzü](screenshots/after-game-1280.png) |
| Şehir · yaklaşık 1366×768 | ![Eski şehir paneli](screenshots/before-city-1366.png) | ![Yenilenmiş şehir paneli](screenshots/after-city-1366.png) |
| Menü · yaklaşık 1366×768 | ![Eski menü](screenshots/before-menu-1366.png) | ![Yenilenmiş menü](screenshots/after-menu-1366.png) |

Yeni [1366×768 ana oyun](screenshots/after-game-1366.png) ve [1366×768 ekonomi defteri](screenshots/after-economy-1366.png) ayrıca incelenebilir. Eski 1366 isimli PNG'ler teknik olarak **1365×768** çizilmişti; yeni yakalama aracı pencere/viewport boyutunu eşitleyerek **tam 1366×768** dosya üretir. Görüntülerin kaynak kodu `tools/visual_capture.gd`; CI komutları `.github/workflows/godot-check.yml` içindedir.

### Ne değişti?

- **Üst şerit:** Temsili (tarihsel bayrak olmayan) ülke nişanı, ülke, tarih, hazine, gerçek aylık gelir/gider, nüfus ve bilgi puanı bir arada. Kayıt, harita, Divan ve menü düğmeleri korunur.
- **Sağ bilgi hiyerarşisi:** Eyalet, Şehirler, Ordu, Diplomasi ve yeni **Ekonomi** sekmesi; eyalette halk/üretim, yönetim ve savunma/yol grupları; kaydırılabilir veri ve her zaman erişilebilir yatırım/yardım altlığı. Ekonomi sekmesindeki vergi/ticaret/giderler doğrudan `WorldState.monthly_balance()` verisidir; sürgü aynı vergi kararını düzenler.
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

**PASS (çalıştırıldı):** Godot 4.8 Compatibility proje içe aktarma ve başsız ana sahne açılışı; beş test paketiyle menü, 23 devlet/100 kent seçimi, eyalet eylemleri, zaman akışı, gerçek bütçe/vergi, ordu/diplomasi, v1–v5 kayıt/yükleme; 1280×720 ve 1366×768 HUD/sekme yerleşim ve yazı-sığma denetimleri; Godot grafik oturumunda PNG üretimi ve piksel boyutu kontrolü. Windows başsız export/CI veya launcher ZIP doğrulaması başarılıysa ayrıca rapor edilir; bunlar gerçek cihaz testinin yerine geçmez.

**NOT VERIFIED:** AMD A9-9420 / Radeon R5 / 4 GB Windows hedef cihazında FPS, RAM ve uzun süreli grafik performansı; elle fare/klavye UX oturumu; tüm kontroller için erişilebilirlik/a11y denetimi; tarihsel 1444 iç sınırları ve nüfus doğruluğu. Bu maddeler PASS olarak sunulmamalıdır.
