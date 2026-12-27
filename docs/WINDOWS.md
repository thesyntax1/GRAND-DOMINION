# GRAND DOMINION — Windows oynama paketi

**1444 prototipi · Windows 10/11 64 bit · Godot 4.8 Compatibility (2D)**

## Hazır paketi aç ve oyna

1. Depodaki **Actions → Windows portable package** sayfasından başarılı son çalıştırmayı aç.
2. **Artifacts → GRAND-DOMINION-windows-x64** dosyasını indir. GitHub, oturum açmanı isteyebilir; depo özeldir.
3. İndirilen GitHub artifact arşivinden `GRAND-DOMINION-windows-x64.zip` ve `.zip.sha256` dosyasını çıkar. İstersen ZIP'in SHA-256 özetini dosyadakiyle karşılaştır.
4. **Oyun ZIP'ini tümüyle** bir klasöre çıkar; `GRAND-DOMINION.exe` ve `GRAND-DOMINION.pck` aynı klasörde kalmalı.
5. `GRAND-DOMINION.exe` dosyasını çift tıkla. Yönetici izni veya Godot editörü kurulumu gerekmez. Pencereyi 1280×720 veya daha yüksek çözünürlükte kullan.

`GRAND-DOMINION.console.exe`, açılış sorunlarını görmek için isteğe bağlı konsol sürümüdür; normal oyunu ana `.exe` ile aç. Paket şimdilik **imzasızdır**; çalıştırmadan önce yalnız kendi güvendiğin depodan indirdiğini ve sağlanan SHA-256 özetini doğrula. Güvenlik uyarılarını körlemesine geçme.

Oyun içindeki **KAYDET** düğmesi çalışır. Windows'ta kayıtlar kullanıcının Godot veri klasöründeki `app_userdata/GRAND DOMINION/saves/campaign_1.json` dosyasına yazılır (genellikle `%APPDATA%\Godot\app_userdata\GRAND DOMINION\saves\`). ZIP'i farklı bir klasöre çıkarırsan kayıtlar yine aynı kullanıcı klasöründe kalır. `Licenses` klasörü Godot ve font lisanslarını içerir.

## Paketi kendin üretmek istersen

Kaynak depoyu bilgisayarına indir; PowerShell'de depo klasöründen şu komutu çalıştır:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-windows.ps1
```

Betik, resmî Godot 4.8 Windows editörünü ve export şablonlarını indirip sabitlenmiş SHA-256 özetleriyle doğrular; Windows üzerinde projeyi içe aktarır, simülasyon/askerî/savaş testlerini çalıştırır, oyunu dışa aktarır, dışa aktarılan oyunu başsız açar ve `dist/GRAND-DOMINION-windows-x64.zip` dosyasını oluşturur. İlk derlemede yaklaşık 1,35 GB export şablonu indirilir; sonraki derlemelerde doğrulanmış indirmeler yeniden kullanılır. Derleme için Godot veya başka bir bağımlılığı önceden kurman gerekmez; PowerShell ve internet yeterlidir.

Bu dağıtım *bölgesel prototiptir*: kuşatma, donanma ve tam diplomasi/AI henüz yok. CI'daki Windows açılış testi gerçek bir Windows işletim sisteminde başsız çalışır; düşük donanımlı bir Windows 10 bilgisayarındaki grafik FPS/RAM sonucunun yerini tutmaz.
