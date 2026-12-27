# GRAND DOMINION — Windows'ta kur ve oyna

**Kaynak kodunda üç ayrı sefer: Batı Avrasya (şematik), Boğazlar (modern ADM1 referansı), 1444 Britanya ana ada (kaynaklı siyasi pilot) · Windows 10/11 64 bit · Godot 4.8 Compatibility (2D)**

**Sürüm ayrımı:** Aşağıda tarihli Living World artifact'ı yalnız önceki **iki** senaryoyu içerir. Britanya pilotu için [uygulama/CI raporundaki](HISTORICAL-CAMPAIGN-REPORT.md) yeni çalışmayı kullan ya da güncel kaynaktan `scripts/build-windows.ps1` ile yeni ZIP üret. Eski artifact'ı pilot doğrulaması diye sunma.

Oyunda harita ana alandır: üstte tarih, hazine, aylık gelir/gider, nüfus ve bilgi görünür; `DEVLET` bütçesini açar; sağda `EYALET / ŞEHİR / ORDU / FİLO / DİPLO / BÜTÇE` sekmeleri vardır. Yakınlaştırınca şehir noktalarına tıklayabilirsin. 100 yerleşim, 50 şematik eyaletin içindedir; pazarlar gerçek aylık gelire eklenir. Kendi limanında gemi yapıp `FİLO` sekmesinden komşu deniz zonuna seyret, orduyu taşı ve kalesiz düşman kıyısına çıkarma yap; `ORDU` sekmesinden birlik topla, komutan eğit ve kaleli hedefte kuşatma erzak/ekipmanını yönet. **v7** kayıt eski v1–v6 kayıtları göç ederek açar; yedek korunur. `DİPLO` ile süreli ittifak/saldırmazlık/himaye/koalisyonu kur, fesih bedelini gör; gerçekten savaş, savunma yardımı ve gelir/haracı etkiler. [Living World kanıtı ve sınırları](LIVING-WORLD-V1.md). Tarihsel liman/bölge envanteri iddiası yoktur.

## Önceki, iki senaryolu Living World v1: doğrudan EXE + PCK

[Windows 2022 Godot 4.8 test/export CI çalışmasının](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52162472990) **Artifacts → GRAND-DOMINION-windows-x64** dosyasını indir, içindeki ZIP'i tamamen çıkar ve `GRAND-DOMINION.exe` dosyasını aç. Bu çevrimdışı ZIP v7 ve Living World kodunu içerir; `GRAND-DOMINION.pck` ile EXE aynı dizinde kalmalıdır. Başsız CI açılışı, hedef 4 GB Windows cihazındaki grafik FPS/RAM **ölçümü değildir**. GitHub artifact'ı 30 gün saklanır; süresi dolarsa aşağıdaki Windows kaynak derleme komutuyla güncel ZIP oluştur.

## Arşivdeki tek tıkla kurulum paketi (yalnız eski Balance v1)

**Bu başlatıcının PCK'si Living World v1 antlaşmalarını içermez.** Son sürümü denemek için üstteki CI artifact'ını kullan. Eski pakete ihtiyacın varsa:

1. **Balance v1 ile yenilenen** [GRAND-DOMINION-win64-launcher.zip](../downloads/GRAND-DOMINION-win64-launcher.zip) dosyasını indir. Dosyanın [SHA-256 özeti](../downloads/GRAND-DOMINION-win64-launcher.zip.sha256) yanında yer alır (`f424da261bbe3e8da031bc8b6bc1e27c246cc8f1dc9a3af997bd83f194d855cc`). Depo özelse GitHub oturumunla giriş yapman gerekebilir.
2. ZIP dosyasını **tamamen** kendi yazma iznin olan bir klasöre çıkar (ör. Belgeler). ZIP'in içinden doğrudan çalıştırma.
3. `KUR-VE-OYNA.cmd` dosyasına çift tıkla. **İlk çalıştırmada** betik resmî Godot 4.8 Windows 64-bit çalıştırıcısını (~70 MB) indirir, sabitlenmiş SHA-256 ile doğrular, oyun klasörüne `GRAND-DOMINION.exe` olarak çıkarır ve oyunu açar. Şüpheli/eksik indirmeyi çalıştırmaz. İnternet yalnız ilk kurulum için gerekir.
4. Sonraki oynayışlarında `OYNA.cmd` dosyasına çift tıkla; internet veya yönetici yetkisi gerekmez. `GRAND-DOMINION.pck` ile EXE aynı klasörde kalmalıdır.

Betik indirmesi ağında çalışmazsa [resmî Godot 4.8 Windows 64-bit ZIP dosyasını](https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip) tarayıcıdan indirip adını değiştirmeden `KUR-VE-OYNA.cmd` dosyasının yanına koy, betiği tekrar aç; yerel ZIP de aynı SHA-256 denetiminden geçer.

Paket `.pck` oyun verisini (**iki senaryo, harita, ayrı deniz grafı, kurgusal olaylar**), kurulum betiğini, paket içi `READ-ME.txt` kılavuzunu ve Godot/font/harita lisans ve atıflarını (`Licenses/Historical-map-sources.md` dahil) içerir. Sefer seçicisindeki küçük Boğazlar diliminin **dönemsel yaklaşık** poligonları Seshat Cliopatria v0.2.2 katkıcıları kaynaklı **CC BY 4.0 türevidir** ([lisans](https://creativecommons.org/licenses/by/4.0/)); modern Natural Earth hücreleri tarihsel idari sınır veya nüfus sayımı değildir. Çalıştırıcıyı indiren betik [kaynakta](../scripts/windows-bootstrap.ps1) görülebilir. Godot editörünün resmî EXE'si arşivdeki oyun paketiyle açılır: bu eski tek tıklamalı çözüm, **özel export şablonundan üretilmiş hafif bir EXE değildir**. O eski Living World sürümünün doğrudan Windows export'u üstteki CI'da PASS; yeni Britanya pilotunun Windows CI'sı ayrı sonuç gerektirir. Hedef cihazdaki grafik FPS/RAM hâlâ ölçülmedi. İndirilen çalıştırıcı imzasız olabilir; güvenlik uyarılarını körlemesine geçme, kaynağı ve SHA-256 özetini kontrol et.

Oyun içindeki **KAYDET** düğmesi çalışır. Varsayılan seferin kaydı `%APPDATA%\Godot\app_userdata\GRAND DOMINION\saves\campaign_1.json`, ayrı Boğazlar dilimininki aynı klasörde `marmara_source_1444.json`, yeni Britanya pilotununkisi `britain_polity_1444.json` konumundadır. Birinin kaydı diğerini ezmez. Oyun klasörünü değiştirsen de kullanıcının kayıtları aynı yerde kalır.

## Doğrudan Windows EXE + PCK (tam çevrimdışı paket)

Yukarıdaki **önceki Living World v1** CI artifact'ı iki senaryolu EXE + PCK'nin çevrimdışı ZIP'idir; yeni Britanya pilotunu içermez. GitHub artifact'ı yoksa aşağıdaki komutla yerel kaynaklardan üret; arşivdeki tek tıklamalı Balance v1 PCK'sinin v7 antlaşmaları içerdiğini varsayma.

Alternatif olarak Windows bilgisayarında kaynak depodan şu komutu çalıştırarak yerel, çevrimdışı ZIP'i üretebilirsin:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-windows.ps1
```

Betik resmî Godot Windows editörünü ve export şablonlarını sabitlenmiş SHA-256 özetleriyle doğrular; Windows üzerinde **11** test paketini (Britanya pilotu, Living World antlaşma/AI/v6→v7 kayıt dahil) çalıştırır, oyunu dışa aktarır, başsız açılışını dener ve `dist/GRAND-DOMINION-windows-x64.zip` ile SHA-256 dosyasını oluşturur. İlk derlemede yaklaşık 1,35 GB şablon indirilir. ZIP ve özetleri Git'e eklenmez. [Önceki Living World Windows test/export/ZIP CI](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52162472990) yalnız eski iki senaryoda PASS; **Britanya pilotu kanıtı veya hedef cihazda FPS/RAM ölçümü değildir**. Yeni pilot sonuçları için [uygulama raporuna](HISTORICAL-CAMPAIGN-REPORT.md) bak.

**Sınır:** Bölgesel prototipte ittifak/vasallık/koalisyon ile kuşatma, filo, abluka ve kalesiz kıyıya çıkarma **çalışır**; 1444→2026 tek dünya, 2.000 eyalet ve 100+ devlet yoktur. Windows CI başsız testi bile AMD A9-9420/Radeon R5/4 GB hedef cihazında grafik FPS/RAM ölçümü yerine geçmez.
