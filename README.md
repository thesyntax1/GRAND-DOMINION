# GRAND DOMINION

**Shape History. Rule the World.**

Godot 4.8 / GDScript ile geliştirilen, bağımsız ve veri odaklı 2D tarihsel strateji oyunu. Bu depo şu anda **1444 Batı Avrasya oynanabilir prototipini** içerir; tasarımın tamamı için [GDD v1.0](docs/GDD.md) dosyasına bakın.

## Şu anda ne oynanabilir?

- Ana menüden **23 devletten birini** seçerek sefere başla. Haritada **50 eyalet** var; iç sınırlar ve nüfus değerleri şematiktir, tarihsel doğruluk iddiası yoktur.
- Haritayı sürükle veya sağ tuşla kaydır; fare tekeri ve `+`/`−` düğmeleriyle yakınlaştır. Eyalete tıklayarak sahibi, nüfusu, üretimi, arazisi ve altyapısını gör.
- Zamanı duraklat veya **1x / 2x / 3x / 5x** çalıştır. Günler ilerler; ekonomi, istikrar ve nüfus **aylık** güncellenir.
- Vergi oranını değiştir: gelir ve istikrar gerçekten değişir. Kendi eyaletlerine altyapı yatırımı yap: hazineden ödeme alınır, üretim artar.
- **İlk askerî döngü:** Kendi ordunun bulunduğu eyalete tıkla, sonra komşu eyaleti seç. Dost eyalete günler süren **yürüyüş**, savaşta olduğun devlete **saldırı** emri ver. Varışta ikmal, arazi, altyapı, savunan ordu ve yerel savunma sonucu belirler; zafer eyaletin sahibini, harita rengini ve aylık vergi gelirini değiştirir. Kendi eyaletinde 20 duka ve 1.000 nüfus karşılığında 1.000 asker topla; ordu bakımı bütçeye girer. İkmali zayıf ordular aylık yıpranır.
- **Sınır savaşı ve karşı hamle:** Yabancı eyaleti seçip sınır komşusuna **SAVAŞ İLAN ET**. Rakipler kendiliğinden savaş başlatmaz; savaştayken **haftada en fazla bir ordu emri** verir, kazanabilecekleri komşu hedeflere saldırır veya kendi topraklarında cepheye yürür. Aylık kaynakları yeterliyse asker toplar. Fetih ve püskürtme savaş puanını değiştirir. 14 günün ardından **BARIŞ YAP**: alınan eyaletler kalır, 90 günlük ateşkes başlar; gerideysen en fazla 20 duka ve 5 istikrar kaybedersin. Karşı tarafa yönelik saldırı emirleri barışta iptal edilir.
- **Kaydet** ve **Kaydı Sürdür** çalışır. Hareket eden ordular, savaşlar, ateşkesler ve fethedilen eyaletler kayda girer; önceki geçerli kayıt yedek tutulur. Eski v1/v2 kayıtları açılır ve yeni kayıtta v3'e yükseltilir.

**Bu diplomasi/AI diliminin sınırı:** Barış teklifi 14 gün sonra otomatik kabul edilir; pazarlık, toprak iadesi, ittifaklar, ilişki puanları, kuşatma, birlik türleri ve donanma yoktur. AI yalnız oyuncuyla savaşta karşılık verir; bağımsız savaş ilanı, barış pazarlığı veya barış zamanında stratejik hareket yapmaz. Harita ve 72 kara bağlantısı şematiktir; yalnızca üç tanımlı boğaz geçidi vardır, açık denizden saldırı yapılamaz. **Henüz yapılmadı:** tam diplomasi ve AI, teknoloji, ticaret, isyanlar, tarihsel sınırlar ve tüm dünyayı kapsayan senaryo. Bu alanlar menüde çalışıyormuş gibi gösterilmez. Düşük donanım hedefi vardır ama gerçek Windows donanımında FPS/RAM ölçümü henüz yapılmamıştır.

## Windows'ta kur ve oyna

**[Tek tıkla Windows 64-bit kurulum paketi](downloads/GRAND-DOMINION-win64-launcher.zip):** ZIP'i tamamen bir klasöre çıkar, `KUR-VE-OYNA.cmd` dosyasına çift tıkla. İlk çalıştırmada resmî Godot 4.8 Windows çalıştırıcısı (~70 MB) **sabitlenmiş SHA-256 ile doğrulanarak** indirilir ve oyun açılır. Sonrasında `OYNA.cmd` internetsiz çalışır; yönetici yetkisi veya ayrıca Godot kurman gerekmez. [ZIP'in SHA-256 özeti](downloads/GRAND-DOMINION-win64-launcher.zip.sha256) ve [adım adım kılavuz](docs/WINDOWS.md) burada. Resmî editör EXE'sinin kullanıldığı bu yol, hafif export şablonuyla üretilmiş tamamen çevrimdışı sürümden farklıdır.

**Tamamen çevrimdışı EXE + PCK** için `scripts/build-windows.ps1` ve GitHub Actions akışı hazır; Actions başarılı çalışırsa üretilen ZIP'i **Actions → Windows portable package → Artifacts** bölümünden indirebilirsin. GitHub Actions hesabının çalıştırma hakkı kısıtlıysa yukarıdaki kurulum paketi bağımsız çalışır. Buradaki başsız kontroller gerçek düşük donanımlı Windows 10 PC'de FPS/RAM ölçümü yerine geçmez.

## Geliştirme kurulumu (Linux x86_64)

```bash
./scripts/install-godot.sh
./scripts/check-godot.sh
.local/bin/godot --path . --editor   # Godot editöründe aç
.local/bin/godot --path .            # oyunu çalıştır
```

Kurulum betiği resmî Godot **4.8 stable** paketini SHA-256 özetiyle doğrular ve `.local/bin/godot` konumuna koyar. Bu ağda indirme engellenirse resmî kaynak kodundan GL Compatibility destekli editör derler (C++ derleyici, Python 3 + `venv`, `curl`, `tar`, `pip` gerektirir ve uzun sürebilir). Kaynak derlemesi Wayland, Vulkan, SDL ve isteğe bağlı belge çevirilerini içermez; oyunun GDScript ve Compatibility işleyicisi çalışır. C#/.NET kullanılmaz.

Godot ikilisi, `.godot/` önbelleği ve üretilen `build/` ile `dist/` paketleri Git'e eklenmez. Yeni bir Linux geliştirme alanında `install-godot.sh` tekrar çalıştırılmalıdır. Sisteminizde Godot 4.8 zaten varsa `GODOT_BIN=/godot/yolu ./scripts/check-godot.sh` ile doğrulayabilirsiniz. Windows'ta kaynak projeyi düzenlemek istersen [resmî Godot 4.8 Windows standart sürümünü](https://github.com/godotengine/godot/releases/tag/4.8-stable) kullan; yalnız oynamak için hazır paket yeterlidir.

Bu çalışma alanında grafik masaüstü bulunmadığından editör penceresi burada gösterilemez; Godot'un başsız (`--headless`) modunda kontroller yapılır.

## Denetim ve kontroller

```bash
./scripts/check-godot.sh
# veya yalnızca testler:
.local/bin/godot --headless --path . --script res://tests/test_campaign.gd
.local/bin/godot --headless --path . --script res://tests/test_military.gd
.local/bin/godot --headless --path . --script res://tests/test_war_ai.gd
```

Denetim betiği projeyi içe aktarır, ana sahneyi açar; simülasyon/harita/kayıt, askerî hareket/çatışma ve savaş/AI/barış testlerini çalıştırır. Oyun içinde **Boşluk** zamanı duraklatır/sürdürür; **1, 2, 3, 5** hızları seçer; **oklar/WASD** haritayı kaydırır. **Yabancı eyaleti seç → SAVAŞ İLAN ET → kendi ordunu seç → komşu hedefi seç → SALDIR → zamanı ilerlet** sırasıyla savaşılır; yürüyüş için savaş gerekmez. Barış için rakip eyalet seç veya son seçilen diplomatik devleti kullan. Hız, vergi, asker toplama ve emir düğmeleri gerçek durumu değiştirir.

## Kaynaklar ve yapı

```text
project.godot
scenes/             menü ve oyun sahneleri
scripts/core/       senaryo, ekonomi, ordular ve sınırlı savaş/AI kuralları
scripts/map/        tek CanvasItem üzerinde harita çizimi/seçimi
scripts/ui/         ekranlar ve ortak tema
scripts/saving/     sürümlü, küçük kayıt dosyaları
data/scenarios/     1444 devlet/eyalet verisi (JSON)
data/maps/          üretilmiş vektör atlası (JSON)
assets/fonts/       OFL lisanslı arayüz fontları
tools/              atlas oluşturucu ve Natural Earth kaynak verisi
tests/              başsız entegrasyon testleri
export_presets.cfg  Windows x64 dışa aktarma ayarları
scripts/build-windows.ps1  Windows test ve tamamen çevrimdışı ZIP üretimi
scripts/make-windows-launcher.sh  doğrulanmış .pck + ilk açılış kurucusu
downloads/          tek tıklamalı Windows kurulum paketi ve SHA-256
docs/GDD.md         tasarım ve yol haritası
docs/WINDOWS.md     Windows indirme, açma ve kayıt konumu
```

Kıyılar/göller Natural Earth kamu malı verilerinden; iç eyalet sınırları senaryo tohumlarından **bu proje için** üretilmiştir. Oynanış bağlantıları senaryoda elle tanımlıdır; şematik çizimin gerçek coğrafi/yürüyüş güzergâhı olduğu iddia edilmez. Veri/font kaynakları ve lisansları `tools/source/README.md` ile `assets/fonts/README.md` içinde belgelenir. Harita üreticisi yalnız içerik geliştirirken Shapely ister; oyun çalışırken Python veya dış paket gerekmez.
