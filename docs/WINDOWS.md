# GRAND DOMINION — Windows'ta kur ve oyna

**Kaynak kodunda üç ayrı sefer: Batı Avrasya (şematik), Boğazlar (modern ADM1 referansı), 1444 Britanya ana ada (kaynaklı siyasi pilot) · Windows 10/11 64 bit · Godot 4.8 Compatibility (2D)**

**Sürüm ayrımı:** En güncel CI artifact'ı **üç** seferi içerir; önceki Living World artifact'ı yalnız eski **iki** seferi, arşivdeki tek tıklamalı Balance başlatıcısı ise daha eski kodu içerir. [Pilotun kaynakları ve CI kanıtı](HISTORICAL-CAMPAIGN-REPORT.md); eski paketleri Britanya kanıtı diye sunma.

Oyunda harita ana alandır: üstte tarih, hazine, aylık gelir/gider, nüfus ve bilgi görünür; `DEVLET` bütçesini açar; sağda `EYALET / ŞEHİR / ORDU / FİLO / DİPLO / BÜTÇE` sekmeleri vardır. Yakınlaştırınca şehir noktalarına tıklayabilirsin. 100 yerleşim, 50 şematik eyaletin içindedir; pazarlar gerçek aylık gelire eklenir. Kendi limanında gemi yapıp `FİLO` sekmesinden komşu deniz zonuna seyret, orduyu taşı ve kalesiz düşman kıyısına çıkarma yap; `ORDU` sekmesinden birlik topla, komutan eğit ve kaleli hedefte kuşatma erzak/ekipmanını yönet. **v7** kayıt eski v1–v6 kayıtları göç ederek açar; yedek korunur. `DİPLO` ile süreli ittifak/saldırmazlık/himaye/koalisyonu kur, fesih bedelini gör; gerçekten savaş, savunma yardımı ve gelir/haracı etkiler. [Living World kanıtı ve sınırları](LIVING-WORLD-V1.md). Tarihsel liman/bölge envanteri iddiası yoktur.

## Güncel, üç seferli Britanya pilotu: doğrudan EXE + PCK

[Windows 2022 / Godot 4.8 üç seferli CI koşusunu](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52326112404) aç ve **Artifacts → GRAND-DOMINION-windows-x64** dosyasını indir. İndirilen GitHub artifact ZIP'inin **içindeki** `GRAND-DOMINION-windows-x64.zip` ve `.zip.sha256` dosyalarını çıkar; oyun ZIP'ini tamamen açıp `GRAND-DOMINION.exe` dosyasını çalıştır. `GRAND-DOMINION.pck` ve `GRAND-DOMINION.console.exe` EXE'nin yanında kalmalıdır. SHA-256 dosyasını kullanarak iç oyun ZIP'ini kontrol edebilirsin (Windows: `Get-FileHash .\GRAND-DOMINION-windows-x64.zip -Algorithm SHA256`). CI'da native Windows import/açılış, **12 test** (hazine/savaş teşhisi dahil), export edilen PCK'de üç seferin JSON dosyası denetimi, başsız oyun açılışı ve artifact yüklemesi **PASS** (`71f19a6`); [ana ada ve menü PNG'leri](HISTORICAL-CAMPAIGN-REPORT.md#doğrulama-durumu) Linux grafik CI'sında üretildi. Artifact **27 Ocak 2027 15:29 UTC**'de sona erer (GitHub 30 gün); ardından aşağıdaki betikle güncel kaynaktan yeni ZIP üret. Oyunun varsayılan savaş eşiği **3,4**; [teşhisteki 1,5 yalnız deneydir](SIMULATION-DIAGNOSTICS.md). CI başsız açılışı, hedef 4 GB Windows cihazında **30+ FPS veya <1 GB oyun RAM kanıtı değildir**.

## Önceki, iki senaryolu Living World v1 (arşiv)

[Eski Windows 2022 koşusu](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52162472990) yalnız Batı Avrasya + Boğazlar dilimini, v7 ve Living World kodunu içerir; **Britanya yoktur**. Yeni pilotu denemek için yukarıdaki güncel artifact'ı kullan.

## Arşivdeki tek tıkla kurulum paketi (yalnız eski Balance v1)

**Bu başlatıcının PCK'si Living World v1 antlaşmalarını veya Britanya pilotunu içermez.** Son sürümü denemek için üstteki güncel CI artifact'ını kullan. Eski pakete ihtiyacın varsa:

1. **Balance v1 ile yenilenen** [GRAND-DOMINION-win64-launcher.zip](../downloads/GRAND-DOMINION-win64-launcher.zip) dosyasını indir. Dosyanın [SHA-256 özeti](../downloads/GRAND-DOMINION-win64-launcher.zip.sha256) yanında yer alır (`f424da261bbe3e8da031bc8b6bc1e27c246cc8f1dc9a3af997bd83f194d855cc`). Depo özelse GitHub oturumunla giriş yapman gerekebilir.
2. ZIP dosyasını **tamamen** kendi yazma iznin olan bir klasöre çıkar (ör. Belgeler). ZIP'in içinden doğrudan çalıştırma.
3. `KUR-VE-OYNA.cmd` dosyasına çift tıkla. **İlk çalıştırmada** betik resmî Godot 4.8 Windows 64-bit çalıştırıcısını (~70 MB) indirir, sabitlenmiş SHA-256 ile doğrular, oyun klasörüne `GRAND-DOMINION.exe` olarak çıkarır ve oyunu açar. Şüpheli/eksik indirmeyi çalıştırmaz. İnternet yalnız ilk kurulum için gerekir.
4. Sonraki oynayışlarında `OYNA.cmd` dosyasına çift tıkla; internet veya yönetici yetkisi gerekmez. `GRAND-DOMINION.pck` ile EXE aynı klasörde kalmalıdır.

Betik indirmesi ağında çalışmazsa [resmî Godot 4.8 Windows 64-bit ZIP dosyasını](https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip) tarayıcıdan indirip adını değiştirmeden `KUR-VE-OYNA.cmd` dosyasının yanına koy, betiği tekrar aç; yerel ZIP de aynı SHA-256 denetiminden geçer.

Paket `.pck` oyun verisini (**iki senaryo, harita, ayrı deniz grafı, kurgusal olaylar**), kurulum betiğini, paket içi `READ-ME.txt` kılavuzunu ve Godot/font/harita lisans ve atıflarını (`Licenses/Historical-map-sources.md` dahil) içerir. Sefer seçicisindeki küçük Boğazlar diliminin **dönemsel yaklaşık** poligonları Seshat Cliopatria v0.2.2 katkıcıları kaynaklı **CC BY 4.0 türevidir** ([lisans](https://creativecommons.org/licenses/by/4.0/)); modern Natural Earth hücreleri tarihsel idari sınır veya nüfus sayımı değildir. Çalıştırıcıyı indiren betik [kaynakta](../scripts/windows-bootstrap.ps1) görülebilir. Godot editörünün resmî EXE'si arşivdeki oyun paketiyle açılır: bu eski tek tıklamalı çözüm, **özel export şablonundan üretilmiş hafif bir EXE değildir**. Eski Living World'ün ve yeni Britanya pilotunun **ayrı** Windows export koşuları yukarıda bağlantılıdır; Britanya için yukarıdaki `52326112404` gibi doğrulanmış üç seferli koşuyu kullan. Hedef cihazdaki grafik FPS/RAM hâlâ ölçülmedi. İndirilen çalıştırıcı imzasız olabilir; güvenlik uyarılarını körlemesine geçme, kaynağı ve SHA-256 özetini kontrol et.

Oyun içindeki **KAYDET** düğmesi çalışır. Varsayılan seferin kaydı `%APPDATA%\Godot\app_userdata\GRAND DOMINION\saves\campaign_1.json`, ayrı Boğazlar dilimininki aynı klasörde `marmara_source_1444.json`, yeni Britanya pilotununkisi `britain_polity_1444.json` konumundadır. Birinin kaydı diğerini ezmez. Oyun klasörünü değiştirsen de kullanıcının kayıtları aynı yerde kalır.

## Doğrudan Windows EXE + PCK (tam çevrimdışı paket)

Yukarıdaki **güncel Britanya pilotu** CI artifact'ı üç seferli EXE + PCK'nin çevrimdışı ZIP'idir. GitHub artifact'ı yoksa aşağıdaki komutla yerel kaynaklardan üret; arşivdeki eski Balance v1 başlatıcısının v7 antlaşmaları veya Britanya'yı içerdiğini varsayma.

Alternatif olarak Windows bilgisayarında kaynak depodan şu komutu çalıştırarak yerel, çevrimdışı ZIP'i üretebilirsin:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-windows.ps1
```

Betik resmî Godot Windows editörünü ve export şablonlarını sabitlenmiş SHA-256 özetleriyle doğrular; Windows üzerinde **12** test paketini (Britanya pilotu, Living World antlaşma/AI/v6→v7 kayıt ve yeni teşhis fikstürü dahil) çalıştırır, oyunu dışa aktarır, PCK içinde üç seferin gerekli JSON'larını denetler, başsız açılışını dener ve `dist/GRAND-DOMINION-windows-x64.zip` ile SHA-256 dosyasını oluşturur. İlk derlemede yaklaşık 1,35 GB şablon indirilir. ZIP ve özetleri Git'e eklenmez. [Güncel Britanya Windows test/export/PCK denetimi/ZIP CI](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52326112404) üç seferli kodda PASS; **hedef cihazda FPS/RAM ölçümü değildir**. [Önceki Living World koşusu](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52162472990) yalnız iki eski senaryo içindir. Ayrıntılar için [pilot uygulama raporuna](HISTORICAL-CAMPAIGN-REPORT.md) bak.

**Sınır:** Bölgesel prototipte ittifak/vasallık/koalisyon ile kuşatma, filo, abluka ve kalesiz kıyıya çıkarma **çalışır**; 1444→2026 tek dünya, 2.000 eyalet ve 100+ devlet yoktur. Windows CI başsız testi bile AMD A9-9420/Radeon R5/4 GB hedef cihazında grafik FPS/RAM ölçümü yerine geçmez.
