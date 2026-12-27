# GRAND DOMINION — Windows'ta kur ve oyna

**Varsayılan 1444 bölgesel prototip + ayrı, küçük Boğazlar kaynak dilimi · Windows 10/11 64 bit · Godot 4.8 Compatibility (2D)**

Oyunda harita ana alandır: üstte tarih, hazine, aylık gelir/gider, nüfus ve bilgi görünür; `DEVLET` bütçesini açar; sağda `EYALET / ŞEHİR / ORDU / FİLO / DİPLO / BÜTÇE` sekmeleri vardır. Yakınlaştırınca şehir noktalarına tıklayabilirsin. 100 yerleşim, 50 şematik eyaletin içindedir; pazarlar gerçek aylık gelire eklenir. Kendi limanında gemi yapıp `FİLO` sekmesinden komşu deniz zonuna seyret, orduyu taşı ve kalesiz düşman kıyısına çıkarma yap; `ORDU` sekmesinden birlik topla, komutan eğit ve kaleli hedefte kuşatma erzak/ekipmanını yönet. **v6** kayıt eski v1–v5 kayıtları göç ederek açar; yedek korunur. Tarihsel liman/bölge envanteri iddiası yoktur.

## En kolay yol: tek tıkla kurulum paketi

1. **Balance v1 ile yenilenen** [GRAND-DOMINION-win64-launcher.zip](../downloads/GRAND-DOMINION-win64-launcher.zip) dosyasını indir. Dosyanın [SHA-256 özeti](../downloads/GRAND-DOMINION-win64-launcher.zip.sha256) yanında yer alır (`f424da261bbe3e8da031bc8b6bc1e27c246cc8f1dc9a3af997bd83f194d855cc`). Depo özelse GitHub oturumunla giriş yapman gerekebilir.
2. ZIP dosyasını **tamamen** kendi yazma iznin olan bir klasöre çıkar (ör. Belgeler). ZIP'in içinden doğrudan çalıştırma.
3. `KUR-VE-OYNA.cmd` dosyasına çift tıkla. **İlk çalıştırmada** betik resmî Godot 4.8 Windows 64-bit çalıştırıcısını (~70 MB) indirir, sabitlenmiş SHA-256 ile doğrular, oyun klasörüne `GRAND-DOMINION.exe` olarak çıkarır ve oyunu açar. Şüpheli/eksik indirmeyi çalıştırmaz. İnternet yalnız ilk kurulum için gerekir.
4. Sonraki oynayışlarında `OYNA.cmd` dosyasına çift tıkla; internet veya yönetici yetkisi gerekmez. `GRAND-DOMINION.pck` ile EXE aynı klasörde kalmalıdır.

Betik indirmesi ağında çalışmazsa [resmî Godot 4.8 Windows 64-bit ZIP dosyasını](https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip) tarayıcıdan indirip adını değiştirmeden `KUR-VE-OYNA.cmd` dosyasının yanına koy, betiği tekrar aç; yerel ZIP de aynı SHA-256 denetiminden geçer.

Paket `.pck` oyun verisini (**iki senaryo, harita, ayrı deniz grafı, kurgusal olaylar**), kurulum betiğini, paket içi `READ-ME.txt` kılavuzunu ve Godot/font/harita lisans ve atıflarını (`Licenses/Historical-map-sources.md` dahil) içerir. Sefer seçicisindeki küçük Boğazlar diliminin **dönemsel yaklaşık** poligonları Seshat Cliopatria v0.2.2 katkıcıları kaynaklı **CC BY 4.0 türevidir** ([lisans](https://creativecommons.org/licenses/by/4.0/)); modern Natural Earth hücreleri tarihsel idari sınır veya nüfus sayımı değildir. Çalıştırıcıyı indiren betik [kaynakta](../scripts/windows-bootstrap.ps1) görülebilir. Godot editörünün resmî EXE'si oyun paketiyle açılır: tek tıklamalı çözüm, **özel export şablonundan üretilmiş hafif bir EXE değildir**. Tam Windows export'u ve gerçek cihazdaki grafik FPS/RAM ölçümü ayrıca doğrulanmalıdır. İndirilen çalıştırıcı imzasız olabilir; güvenlik uyarılarını körlemesine geçme, kaynağı ve SHA-256 özetini kontrol et.

Oyun içindeki **KAYDET** düğmesi çalışır. Varsayılan seferin kaydı `%APPDATA%\Godot\app_userdata\GRAND DOMINION\saves\campaign_1.json`, ayrı Boğazlar dilimininki aynı klasörde `marmara_source_1444.json` konumundadır. Birinin kaydı diğerini ezmez. Oyun klasörünü değiştirsen de kullanıcının kayıtları aynı yerde kalır.

## Doğrudan Windows EXE + PCK (tam çevrimdışı paket)

Depodaki **Actions → Windows portable package → başarılı çalışma → Artifacts → GRAND-DOMINION-windows-x64** yolunda bir artifact varsa indir. Artifact içindeki oyun ZIP'ini tamamen çıkar ve `GRAND-DOMINION.exe` dosyasını aç; ek indirme gerekmez. GitHub Actions çalıştırma hakkı veya faturalandırma sınırı yüzünden bu artifact oluşturulamıyorsa yukarıdaki tek tıklamalı paketi kullan.

Alternatif olarak Windows bilgisayarında kaynak depodan şu komutu çalıştırarak yerel, çevrimdışı ZIP'i üretebilirsin:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-windows.ps1
```

Betik resmî Godot Windows editörünü ve export şablonlarını sabitlenmiş SHA-256 özetleriyle doğrular; Windows üzerinde **dokuz** test paketini (kaynaklı Boğazlar, deniz/kuşatma/kayıt göçü, uzun sefer, gerçek UI emirleri ve 10 yıllık denge denemeleri dahil) çalıştırır, oyunu dışa aktarır, başsız açılışını dener ve `dist/GRAND-DOMINION-windows-x64.zip` dosyasını oluşturur. İlk derlemede yaklaşık 1,35 GB şablon indirilir. ZIP dosyası ve özetleri Git'e eklenmez. **Balance v1 Windows CI PASS:** [Godot 4.8 x64 test/export ve ZIP artifact](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52151249788). Önceki genişleme artifact'ları yeni ekonomi ve AI kodunu içermez. Bu, hedef 4 GB cihazın grafik ölçümü değildir.

**Sınır:** Bölgesel prototipte kuşatma, kadırga/taşıma filosu, abluka ve kalesiz kıyıya çıkarma **çalışır**; ittifak/vasallık/koalisyon ve tam dünya yoktur. Windows CI başsız testi bile AMD A9-9420/Radeon R5/4 GB hedef cihazında grafik FPS/RAM ölçümü yerine geçmez.
