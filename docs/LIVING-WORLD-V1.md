# Living World & AI Diplomacy v1 — uygulama ve ölçüm raporu

**27 Aralık 2026 · Godot 4.8 Compatibility · uygulama commit'i `35fc23d` · [önce yazılan mimari plan](LIVING-WORLD-PLAN.md).** Bu, 1444 Batı Avrasya'nın **23 devleti/50 şematik eyaleti** ile ayrı kaynaklı Boğazlar'ın **2 devleti/11 modern referans hücresini** kullanan bir v1'dir. Haritalar ve başlangıç sahiplikleri değiştirilmedi; 1444→2026, 100+ devlet ve 2.000 eyalet **yapılmadı**. Ölçülen 50 oyun yılı 1494'te biter.

## Kapsam, karar ve etkiler

`TreatyDirector` tarihli ve kayıtlı ittifak, saldırmazlık, vasallık/bağımsızlık ve koalisyonu yönetir. Mevcut ticaret durumu `StrategyDirector.trade_pacts` içinde kalır; **iki ayrı ticaret kaydı yoktur**. Oyuncunun panel butonları ve AI aynı `preview`/`apply` (ticarette aynı `sign_trade_for`) kurallarını kullanır. AI oyuncu adına gönüllü ittifak, NAP veya vasallık imzalamaz; tehdit karşısında oyuncuya karşı *tek taraflı* koalisyona katılabilir. Aktif koruma, iki yönde savaş ilanını gerçekten durdurur. Savunma garantisi savaşta, gerçek kara/deniz erişimi varsa aynı savaş kurallarından yeni bir cephe açar; yoksa müttefik **en fazla 20 duka**, kendi hazinesinde 60 duka tutarak, saldırıya uğrayana transfer eder. Parası yetmezse `unfulfilled` kaydedilir; birlik ışınlanmaz. Ulaşılabilirlik ve açılan savaş oyuncu ile AI için aynıdır.

| Bağ | İmzalama / süre | Savaş ve ekonomi; bitiş veya ihlal |
| --- | --- | --- |
| **İttifak** | ≥+25 ilişki, gerçek komşuluk veya ortak sınır tehdidi; bağımlı devlet değil; **1.825 gün**. Geçerli NAP yükseltilebilir. | Karşılıklı savunma, ulaşılabilir savaş ya da ücretli yardım. İradi fesih: **−6 istikrar, −30 ilişki, 360 gün yeniden imza yasağı**; süre dolunca bedelsiz sona erer. |
| **Saldırmazlık** | ≥+10 ilişki, kara/boğaz komşuluğu; **1.095 gün**. | Her iki tarafın ilanını engeller. İradi fesih ittifakla aynı **−6/−30/360** maliyetini öder; süresi dolunca savaş yasağı kalkar. |
| **Ticaret** | ≥+15 ilişki, sınır, iki tarafın da **10 duka** ücreti; **360 gün**. | Mevcut sınır ticareti gelirini yükseltir; vadesi ve imza/bitiş olayları kaydedilir. Savaşla bozulursa saldırgan **−5 istikrar** öder; oyuncu ve AI aynı masrafı taşır. Başlangıç bazında da ücretli AI ticareti vardı; yenilik tek doğrulama/olay yolu ve diğer bağlarla etkileşimidir. |
| **Vasallık / boyun eğme** | Kara sınırı, ≥+35 ilişki, hâmînin sahada ≥1,2× gücü ve subject'ın korunma ihtiyacı veya ≥+55 ilişkisi; ittifaktan geçişte ayrıca **365 gün ve +55**; **1.825 gün**. | Bağımlının pozitif aylık fazlasından en çok `min(gelirin %12'si, fazlanın %30'u)` hâmîye **net sıfır toplamlı** haraç; karşılıklı savunma. Erken salıverme hâmîye **−3 istikrar**, 360 gün yeniden imza engeli. Otomatik vade sonu bedelsiz. |
| **Bağımsızlık** | En az **360 gün** bağlılık; **1.095 gün** sonrası +50 ilişki ve ≥%55 göreli güçle barışçıl ayrılık; aksi halde gerçek sınır ve ateşkes yasağına tabi isyan savaşı. | Barışçıl ayrılık haraç/korumayı bitirir; silahlı ayrılık **−6 istikrar** ve ilişkide −30 ile gerçek savaştır. Her iki durumda eski ikiliye **1.825 gün** yeniden vasallık yasağı. Sadık AI salt süre doldu diye ayrılmaz; barışçıl yolu seçmek için ayrıca savunulabilir ≥%95 güç ve tehdit yokluğu arar. |
| **Koalisyon** | Saldırganlık belleği ≥20, gerçek komşuluk, ilişki ≤+20; **1.095 gün**. | En az iki üye saldırganın savaş puanlamasında caydırıcılık sağlar; üyeye saldırıda gerçek savaş/ücretli yardım. Erken ayrılma **−3 istikrar** ve 360 gün yeniden katılamama. Vade sonu ücretsiz. |

Altı karakter ağırlığı (`data/ai/country_profiles.json`: yayılmacı, savunmacı, ticari, denizci, diplomatik, fırsatçı) **sabit senaryo kaderi değildir**. 91 günde bir plan; canlı sınır, ilişki, güç oranı, müttefik/koalisyon kuvveti, ordu tahmini, eyaletin üretimi/nüfusu/limanı/kaleleri, ikmal, yorgunluk, hazine ve son savaş belleğiyle yeniden hesaplanır. Aylık ekonomi ve araştırma, haftalık kara/deniz emirleri ayrı dilimlerdedir. Aynı Osmanlı profilinin ordusu/sermayesi zayıflatılınca *savaş yerine ittifak seçip imzaladığı*, profil ağırlıkları terslenince savaş emrinin kalktığı ve gerçek dört üyeli koalisyonun önerilen saldırıyı caydırdığı kontrollü testtedir (`tests/test_living_world.gd`); bunlar pasif audit'teki doğal olay sayısı **değildir**.

Para yalnız **mevcut fiyatlı ve etkili** kararlara gider: altyapı ve pazar gelir yaratır; kale/gemi bakım ve savunma, idare kademesi ücretli aylık bakım karşılığı istikrar, elçilik/ticaret ücret ve transfer, ordu asker/nüfus/maaş tüketir. Geçici düz hazine silme veya ülkeler için periyodik bedava bağış eklenmedi. Açığı olan istikrarlı ülke, pazarın getirisi en az 36 aylık veya mevcut nakit ömrüne dayalı değerlendirme penceresinde maliyetini karşılıyorsa bir yıllık açık + 30 duka rezervi bırakarak ücretli pazarı seçebilir; ılımlı vergi artışının gerçek huzursuzluk bedeli vardır. Gözlenen Moskova'nın ilk bütçesi yaklaşık **−1,1 duka/ay**: ilk ay 30 dukalık gerçek pazarı alıp vergi oranını **%24→%30** taşır. Aynı pazar oyuncu tarafından aynı fiyata yapılabilir; 50 yıllık İngiltere gözleminde Moskova'nın en düşük hazinesi **+38,4**, eksi hazineli ayı **0**. Bu, tüm ülkelerin dengeye geldiği anlamına gelmez.

## Ham 20/50 yıllık önce → sonra karşılaştırması

**Yöntem:** Mevcut dört pasif koşu (Batı/İngiltere ve Osmanlı; Boğazlar/Bizans ve Osmanlı), ayrıca Batı/Fransa gözlemcisi; **her birinin 20 ve 50 yıllık önce/sonra JSON'u** [`living-world/raw/`](living-world/raw/) içindedir. `before*`: Living World öncesi Balance v1 / audit şeması 2 / kayıt v6. `after*`: bu commit / audit şeması 3 / kayıt v7. Aynı scenario ID, başlangıç, oyuncu-gözlemci, kesin yıldönümü; oyuncu hiçbir emir vermez ve kurgusal olay sorulursa açıkça `decline` seçer. Gözlemciler farklı stratejik kontrol durumlarıdır, istatistiksel bağımsız rastgele tekrar **değildir**. Batı 20 yıl **7.305**, 50 yıl **18.263** gün; Boğazlar 20 yıl **7.305**, 50 yıl **18.262** gün. **10 çiftin tamamında** 5. yıl disk kayıt→yükleme→60 gün eşitliği; 50 yıllıkların 25. yılında aynı kontrol PASS. Savaş günleri eşzamanlı savaşların **süre toplamıdır**, takvimde benzersiz gün sayısı değildir. Eksi ay, yalnız **toprağı kalan** devletlerin negatif hazine aylarının toplamıdır; medyan yalnız bitişte yaşayan devletlerindir.

| Senaryo · pasif oyuncu · ufuk | İlan / sonuçlanan (önce → sonra) | Savaş günü | Yok olan devlet | Eksi devlet-ayı | Bitiş medyan hazinesi (D) | Ham JSON |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Batı · İngiltere · 20 | 1/1 → **10/10** | 5 → **282** | 1 → **4** | 0 → **0** | 2.895,1 → **2.153,1** | [Önce](living-world/raw/before20-western_eurasia_1444-england.json) / [sonra](living-world/raw/after20-western_eurasia_1444-england.json) |
| Batı · Fransa · 20 | 1/1 → **9/9** | 5 → **268** | 1 → **4** | 0 → **0** | 2.895,1 → **2.153,1** | [Önce](living-world/raw/before20-western_eurasia_1444-france.json) / [sonra](living-world/raw/after20-western_eurasia_1444-france.json) |
| Batı · Osmanlı · 20 | 0/0 → **13/13** | 0 → **521** | 0 → **3** | 0 → **0** | 2.435,0 → **2.042,6** | [Önce](living-world/raw/before20-western_eurasia_1444-ottomans.json) / [sonra](living-world/raw/after20-western_eurasia_1444-ottomans.json) |
| Boğazlar · Bizans · 20 | 1/1 → **1/1** | 36 → **37** | 1 → **1** | 0 → **0** | 8.008,9 → **8.753,0** | [Önce](living-world/raw/before20-marmara_source_1444-byzantium.json) / [sonra](living-world/raw/after20-marmara_source_1444-byzantium.json) |
| Boğazlar · Osmanlı · 20 | 0/0 → **0/0** | 0 → **0** | 0 → **0** | 0 → **0** | 2.274,3 → **2.285,3** | [Önce](living-world/raw/before20-marmara_source_1444-ottomans.json) / [sonra](living-world/raw/after20-marmara_source_1444-ottomans.json) |
| Batı · İngiltere · 50 | 1/1 → **17/17** | 5 → **919** | 1 → **4** | 0 → **0** | 10.461,6 → **8.474,6** | [Önce](living-world/raw/before50-western_eurasia_1444-england.json) / [sonra](living-world/raw/after50-western_eurasia_1444-england.json) |
| Batı · Fransa · 50 | 1/1 → **16/16** | 5 → **905** | 1 → **4** | 0 → **0** | 10.461,6 → **8.517,0** | [Önce](living-world/raw/before50-western_eurasia_1444-france.json) / [sonra](living-world/raw/after50-western_eurasia_1444-france.json) |
| Batı · Osmanlı · 50 | 0/0 → **13/13** | 0 → **521** | 0 → **3** | 0 → **0** | 9.471,5 → **8.947,0** | [Önce](living-world/raw/before50-western_eurasia_1444-ottomans.json) / [sonra](living-world/raw/after50-western_eurasia_1444-ottomans.json) |
| Boğazlar · Bizans · 50 | 1/1 → **1/1** | 36 → **37** | 1 → **1** | 0 → **0** | 31.372,2 → **39.438,6** | [Önce](living-world/raw/before50-marmara_source_1444-byzantium.json) / [sonra](living-world/raw/after50-marmara_source_1444-byzantium.json) |
| Boğazlar · Osmanlı · 50 | 0/0 → **0/0** | 0 → **0** | 0 → **0** | 0 → **0** | 6.549,2 → **6.600,2** | [Önce](living-world/raw/before50-marmara_source_1444-ottomans.json) / [sonra](living-world/raw/after50-marmara_source_1444-ottomans.json) |

Önceki kodda yeni dört taahhüt **yoktu**, dolayısıyla `before*` JSON'larında imza/ittifak/vasallık/koalisyon olay alanları **bulunmaz**; bir ölçümü `0` diye uydurmadık. Var olan ücretli ticaret paktı 50. yılda Batı/İngiltere koşusunda **27 aktif** iken yeni ortak kurallarda **16 aktif** (Fransa **26→15**, Osmanlı **25→18**); kapsamı genişledikçe pakt sayısı otomatik artmadı. `after*` kayıtları gerçek imza, yükseltme, vade, savaş ihlali ve savunma olaylarını izler.

| Sonra, Batı · 50 yıl | 50. yılda aktif **ittifak / NAP / ticaret / vasal / koalisyon üyesi** | İmzalanan ittifak / NAP / ticaret / vasal / koalisyon | Fiilî savunma savaşına katılma / ödenen yardım (D) |
| --- | ---: | ---: | ---: |
| İngiltere pasif | **11 / 3 / 16 / 1 / 0** | **121 / 93 / 813 / 16 / 30** | **2 / 100,0** |
| Fransa pasif | **10 / 2 / 15 / 1 / 0** | **118 / 76 / 763 / 23 / 30** | **2 / 100,0** |
| Osmanlı pasif | **12 / 4 / 18 / 1 / 0** | **126 / 91 / 828 / 19 / 23** | **2 / 47,6** |

İngiltere gözleminde **2730. günde** Polonya, Avusturya ittifakını savunmak için Osmanlı'ya **gerçek savaş** açar; Brandenburg ve Bohemya Avusturya'ya toplam 40 duka aktarır. **15470. günde** Osmanlı, Moskova'ya karşı Polonya saldırısına karşı koalisyon savunmasıyla savaşa girer. Osmanlı gözleminde Avusturya'nın **2639. gün** Burgonya koalisyon savunmasına, Brandenburg'un **3458. gün** vasal savunmasına girişi ayrı savaş kaydıdır. Pasif olayların dışında NAP ilan engeli, ittifak savaş/transferi, vasal haraç ve isyan, koalisyon caydırıcılığı, oyuncu UI butonları ile v6/v7 atomik kayıt ayrı mekanik testlerinde doğrulanır. Yalnız panelde yazdığı için PASS sayılmamıştır.

**Uzun vadeli sınır:** İngiltere gözleminde 50 yıl boyunca **121 ittifak imzası**, **102 vade sonu** ve **8 vasallığa yükseltme**; ticarette **813 imza, 796 vade sonu** vardır. Bunlar benzersiz veya kesintisiz 121 ilişki değildir; 360/1.825 günlük sözleşmeler tekrar kurulabilir. **Koalisyonlar 50. yılda aktif değil** (o koşuda 30 imza ve 30 sona erme). Tüm yeni auditlerde barışçıl/silahlı bağımsızlık **0/0**; test fikstüründeki ayrılık pasif dünyada gerçekleşmiş gibi gösterilmez. Batı/İngiltere'de sonuçlanan 17 savaşın **0'ı fetihsiz barış**, **0'ı fetihsiz ≥180 gün**, ufukta açık savaş **0**, aynı çiftin tekrarı **4**; 50. yıl savaş toplamı **919 gün**, ancak tarihe eşit dağılım yoktur. Osmanlı pasifken 20–50. yıl arasında **yeni savaş çıkmaz**. Boğazlar/Bizans pasifken Bizans **37 günde yok olur**, Osmanlı pasifken 50 yıl **hiç savaş veya antlaşma yoktur** (AI oyuncu adına kontrat imzalamaz).

## Ekonomi, kayıt, görüntü ve doğrulama

Batı/İngiltere 50 yıllık `after` içinde gözlenen **164 altyapı**, **256 pazar**, **66 kale** yükseltmesi ve tahminî **27.648 D** ilgili satın alma bedeli var. Bunun yanı sıra ordu/gemi bakımı, savaş, pazar, elçilik, ticaret ücretleri ve haraç ayrı canlı hesapta işlenir; birikimlerin tamamı harcanmış değildir. Aynı koşulda Osmanlı'nın 50. yıl hazinesi **33.203,9→43.752,1 D**; Boğazlar/Bizans gözleminde tek hayatta kalan Osmanlı'nınki **31.372,2→39.438,6 D**. Medyan azalsa bile devasa artık hazine **çözülmemiş denge riski**; v1 sayıları tarihsel ekonomi iddiası değildir.

Yerelde `./scripts/check-godot.sh`: Godot **4.8** import, ana sahne ve **10 paket** PASS (Living World dahil); `PYTHONPATH=.local/maptools python3 tools/historical/test_atlas.py` ve mevcut kaynak bloblarıyla `build_marmara.py --check` PASS; değişen GDScript'lerde `gdformat --check`, `gdlint`, `git diff --check` PASS. Yeni test, v7 kayıt alanları çelişirse dünyayı değiştirmeden reddeder; her iki senaryo için **v6 biçiminde oluşturulan** (v7 alanları/idare kademesi çıkarılmış) JSON'u gerçekten `SaveManager.load_campaign` ile **diskten** açar ve 60 gün devamı eşittir. Bu, haricî eski bir Windows v6 kaydıyla saha testi değildir. CI durumları: [Linux Godot/grafik/atlas](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52161844921) ve [Windows 2022 test/export/ZIP](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52161844861) — **sonuçlar doğrulanana dek PENDING**.

Üç yeni görünüm `tools/visual_capture.gd` aracılığıyla 1280×720/1366×768 Godot Compatibility kareleri olarak grafik CI'da çekilecek. Yerel `--headless` kontrolü **üçünde de yalnız durum/UI fikstürü PASS**; gerçek ekran görüntüsü değildir. Görsel bir antlaşmanın savaş etkisinin kanıtı olarak değil, yukarıdaki test ve savaş kayıtlarının destekleyicisi olarak kullanılır:

| Planlanan gerçek Godot karesi | Gösterilecek olgu |
| --- | --- |
| `screenshots/living-west-1280.png` | İngiltere 1 yıl pasif; AI–AI ittifakına POV değiştirip anlaşma ve kapalı savaş düğmesini gösterir. |
| `screenshots/living-marmara-1366.png` | Açıkça **oyuncu** fikstürü: iki ücretli elçi, oyuncunun gerçek ticaret ve NAP butonları, imzadan sonra savaş kilidi. Pasif Bizans tarihçesi değildir. |
| `screenshots/living-budget-1366.png` | İngiltere 20 yıl pasif; sonra Osmanlı bütçesine POV değişimi. Büyük artık hazineyi saklamaz. |

Önceki Balance v1 için CI'dan alınmış **ayrı 10 yıllık** [önce/sonra Batı bütçe kadrajları](SIMULATION-BALANCE-V1.md#doğrulama-görünüm-ve-sınırlar) ve [Boğazlar kadrajları](SIMULATION-BALANCE-V1.md#doğrulama-görünüm-ve-sınırlar) mevcuttur; yeni 20/50 yıllık auditin eşleşik grafik baz çizgisi **değillerdir**. `docs/screenshots/living-*.png` ancak CI gerçek pikselleri yayımlayınca rapora bağlanacaktır.

### Yeniden üretim

```bash
./scripts/check-godot.sh
./scripts/run-living-audits.sh         # yalnız after*; önce bazını ASLA üzerine yazmaz
PYTHONPATH=.local/maptools python3 tools/historical/test_atlas.py
# Grafik oturumunda: xvfb-run -a -s '-screen 0 1366x768x24' \
#   .local/bin/godot --path . --rendering-driver opengl3 --resolution 1280x720 \
#   --windowed --script res://tools/visual_capture.gd -- living-west 1280x720
```

Her `after` çalışması önce dışlanan `build/balance/` içinde doğar; betik `phase`, rol, yıl, 5./25. yıl disk kontrolünü doğrulayıp kalıcı [`docs/living-world/raw/`](living-world/raw/) dizinine kopyalar. Önceki JSON'lar değişmeden kalır. Linux başsız auditlerinin tepe RSS'i yaklaşık **147–148 bin KB** (`/proc/self/status` `VmHWM`); 50 yıllık Batı koşuları yaklaşık **30–33 saniye** aldı. Bunlar masaüstü ekran çizim hızı veya hedef cihaz RAM/FPS ölçümü **değildir**.

## NOT VERIFIED / kalan işler

- Hedef **AMD A9-9420 / Radeon R5 / 4 GB / Windows 10**, 1280×720 Compatibility'de **30+ FPS ve <1 GB gerçek oyun RAM**: **NOT VERIFIED**. Linux `--headless` zaman/RSS rakamını FPS diye aktarmayın; yoğun savaş/kamera ve uzun gerçek oturum cihazda ölçülmeli.
- Üç Living World karesinin **gerçek grafik CI pikseli** ve Windows CI çıktısı bu taslak yazılırken **PENDING**; başarısız kalırsa görsel kanıt değildir. CI sonucu bu bölümde güncellenecek.
- 1444→2026 yaşayan dünya, 100+ ülke, 2.000 eyalet, kaynaklı Batı Avrasya 1444 sınırı, yeni çağlarda ordu/ekonomi: **uygulanmadı / NOT VERIFIED**. Batı atlası şematiktir; Boğazlar hücreleri bugünkü idari referans üzerinden derlenmiştir.
- Pasif dünyada bağımsızlık iki türde de **0**; sadece kontrollü oyuncu/AI ayrılık mekanizması doğrulandı. Koalisyon 50. yıl aktif değil; iki devletli Boğazlar'da büyük diplomatik ağ yok. 5 yıllık vade sonrası yeniden imzalar ve 360 günlük ticaret döngüsü, kesintisiz nesiller boyu sadakati kanıtlamaz.
- 50 yıl servet birikimi, İngiltere/Fransa gözleminde uzun sakin ara ve Osmanlı oyuncu gözleminde 20 yıldan sonra savaşsızlık sürüyor; bunlar **çözülmedi**. Gerçek dışarıdan gelen v6 kullanıcı kaydı ve hedef Windows cihazında uzun sefer: **NOT VERIFIED**. CI export/ZIP bir Windows cihazında kullanıcı oynanışı kanıtlamaz.
