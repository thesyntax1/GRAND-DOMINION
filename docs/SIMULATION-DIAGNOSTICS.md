# Üç seferde savaş kararı ve hazine akışı: eşlenik teşhis

**Karar: Oyunun savaş eşiği `3.4` olarak kalır.** Bu kayıt, [önceki 10/50 yıllık sefer denetiminde](CAMPAIGN-AUDIT-V1.md) görülen Britanya savaşsızlığını ve hazine birikimini açıklamak için yapılmış **gözlemsel ölçüm + tek değişkenli, sevk edilmeyen `1.5` eşiği deneyi**dir. Savaş veya ekonomi dengesinin düzeldiği iddiası değildir. 1444 Britanya verisi iki yaklaşık siyasi yayılım ve iki *oyun* eyaletidir; ilçe sınırı, gerçek 1444 ordu/giderleri veya tarihsel savaş sonucu değildir.

## Kanıt zinciri ve sınırlama

- Değişmemiş `3.4` koşulları: `docs/simulation-diagnostics/raw/*-baseline-measured.json` (**7 pasif gözlemci × 10/50 yıl = 14 JSON**). Başlangıç arşivi [`9acd0c4` / Actions 52324278085](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52324278085) ile üretildi; eski `docs/campaign-audit/raw/` 14 dosyası değiştirilmedi. Başlangıç ölçümü, bu eski denetimin savaş sayılarıyla ve her ülkenin nihai toprak/hazine değerleriyle ayrıca karşılaştırılır.
- `1.5` koşulları: `docs/simulation-diagnostics/raw/*-1p5-measured.json` (**ayrı 14 JSON**). [Eşlenik kayıt koşusu 52325019980](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52325019980) başarılı; deney arşivi `9a08db8` commit'inde. İki kol **aynı senaryoda, aynı pasif oyuncuyla, aynı 10/50 yıl ve aynı başlangıç oyun kaydı SHA-256'sıyla** başlar. `LivingAIDirector.war_threshold` dışında hiçbir oyun kuralı ayarlanmaz. Önce *başlangıç* eşiği ölçüldü, sonra bu kontrollü karşı olgu seçildi; eşik ayarı yalnız teşhis çalıştırıcısında var, normal oyunun sabiti/Windows PCK varsayılanı **3.4**.
- Her kayıt için kaynak ülke-ay muhasebesi, AI'ın fiilen değerlendirdiği hedef/kapı/puan, tercih, gerçek ilan girişimi ve gerçek ilan ayrı tutulur. 10 yıllık koşunun **tamamlanmış ayları ve kararları** aynı kolun 50 yıllık koşusunun önekiyle eşleştirilir. Britanya'da **iki eşik × iki gözlemci × iki ufuk** için teşhisi açık ve kapalı çalıştırmanın *nihai oyun kayıtları SHA-256* eşittir: gözlemci oyunu değiştirmedi. Bu, kod düzeyinde tek değişkeni denetler; gözlemci seçimi AI katılımını değiştirdiğinden yedi koşul **yedi bağımsız rastgele deney/oyuncu deneyimi değildir**.
- Ayın 1'inde başlayan bütçe yeni aya yazılır; Boğazlar'ın ilk 11 Kasım'ı ve her koşunun son yıldönümü ayı kısmi kayıt olarak işaretlenir. Her kolda **55.594 ülke-ay satırı ve 55.440 gerçek aylık bütçe kaydı**, tüm satırlarda `reconciliation_error=0`, `errors=[]`, sınıflandırılmamış gider **0**. Bunlar *ülke bazında* hazine muhasebesi kanıtıdır, tarihsel ekonomi veya ülkeler arası sıfır toplam kanıtı değildir (aşağıya bakın). En yüksek gözlenen meşru `expense_rounding` mutlak değeri **0,0496 D**; diğer gelir büyüklüklerini bununla karıştırmayın.

## Gerçek ilanlar: aynı rol ve süre için `3.4 → 1.5`

| Sefer · pasif gözlemci | 10 yıl ilan | 50 yıl ilan | 50 yıl sonunda kaybolan devlet sayısı | 50 yıllık ham kayıt (`3.4` / `1.5`) |
| --- | ---: | ---: | ---: | --- |
| Britanya · İngiltere | **0 → 0** | **0 → 0** | 0 → 0 | [baz](simulation-diagnostics/raw/diagnostics-britain_polity_1444-england-50y-baseline-measured.json) / [deney](simulation-diagnostics/raw/diagnostics-britain_polity_1444-england-50y-1p5-measured.json) |
| Britanya · İskoçya | **0 → 1** | **0 → 1** | 0 → 1 | [baz](simulation-diagnostics/raw/diagnostics-britain_polity_1444-scotland-50y-baseline-measured.json) / [deney](simulation-diagnostics/raw/diagnostics-britain_polity_1444-scotland-50y-1p5-measured.json) |
| Boğazlar · Bizans | 1 → 1 | 1 → 1 | 1 → 1 | [baz](simulation-diagnostics/raw/diagnostics-marmara_source_1444-byzantium-50y-baseline-measured.json) / [deney](simulation-diagnostics/raw/diagnostics-marmara_source_1444-byzantium-50y-1p5-measured.json) |
| Boğazlar · Osmanlı | 0 → 0 | 0 → 0 | 0 → 0 | [baz](simulation-diagnostics/raw/diagnostics-marmara_source_1444-ottomans-50y-baseline-measured.json) / [deney](simulation-diagnostics/raw/diagnostics-marmara_source_1444-ottomans-50y-1p5-measured.json) |
| Şematik Batı · İngiltere | 10 → 10 | **17 → 24** | 4 → 5 | [baz](simulation-diagnostics/raw/diagnostics-western_eurasia_1444-england-50y-baseline-measured.json) / [deney](simulation-diagnostics/raw/diagnostics-western_eurasia_1444-england-50y-1p5-measured.json) |
| Şematik Batı · Fransa | 9 → 9 | **16 → 23** | 4 → 5 | [baz](simulation-diagnostics/raw/diagnostics-western_eurasia_1444-france-50y-baseline-measured.json) / [deney](simulation-diagnostics/raw/diagnostics-western_eurasia_1444-france-50y-1p5-measured.json) |
| Şematik Batı · Osmanlı | **11 → 10** | **13 → 16** | 3 → 2 | [baz](simulation-diagnostics/raw/diagnostics-western_eurasia_1444-ottomans-50y-baseline-measured.json) / [deney](simulation-diagnostics/raw/diagnostics-western_eurasia_1444-ottomans-50y-1p5-measured.json) |

**Britanya neden savaşmıyordu?** İngiltere pasifken İskoç AI 50 yılda **200/200** gerçek savaş değerlendirmesinde `strategic_ratio` kapısında kaldı: ölçülen güç oranı **0,88235**; puan eşiğine hiç gelmedi. Eşiği düşürmek bu tarafta **hiçbir oyun durumunu değiştirmedi** (iki kolun nihai kayıt SHA-256'sı aynı). İskoçya pasifken İngiliz AI ilk **19** değerlendirmede `local_forecast` engeline takıldı; kalan **181** çeyrekte skor **1,576798 < 3,4** olduğu için varsayılan planlayıcı savaş seçmedi. Varsayılan Britanya'nın **ilan girişimi de gerçek ilanı da sıfır**: “AI ilan etti, savaş kuralları reddetti” açıklaması yanlış. `1,5` kolunda İngiliz AI **1820. günde** (25 Aralık 1448) aynı **1,576798** skoru geçip **tek** izinli gerçek ilanı yaptı (`england → scotland`, `offensive`, kara komşuluğu); İskoçya 10. ve 50. yıl sonu kayıtlarında **0 eyalet**, İngiltere **2 eyalet**. Bu tarihsel birleşme simülasyonu değildir.

**Yan etkiler ve nedensellik:** Boğazlar'ın iki gözlemci rolünde iki kolun nihai kayıtları aynıdır; Bizans pasifken Osmanlı AI'ın mevcut **1** ilanı korunur, Osmanlı pasifken Bizans AI **ilan etmez**. Şematik Batı'nın İngiltere/Fransa gözlemlerinde ilk **10 yılın** nihai kayıtları aynıdır, ancak 50 yılda 7'şer ek net ilan ve birer ek devlet kaybı görülür. Osmanlı gözleminde **10 yıldaki ilan sayısı 11'den 10'a düşer**, 50 yılda 13'ten 16'ya çıkar; ilk oyun durumu ayrışması 10. yıldan önce başlar. Savaş, ittifak ve hedef seçimi birbirine etki eder: sayılardaki fark “yalnız ek savaşlar” değildir; önceki bazı ilanlar **yer değiştirir veya kaybolur**. İngiltere/Fransa Batı kolları da bağımsız tohumlar değil, aynı şematik dünyanın farklı pasif oyuncu rolleridir. Tek bir küresel eşik değişikliğini güvenli/iyi denge saymak için bu çıktı yeterli değildir.

## Hazine: kaynaklar ve kalan hata

Britanya'da 50. yıl kapanışı (`İngiltere / İskoçya`, dukat):

| Pasif oyuncu | Sevk edilen `3.4` | Sevk edilmeyen `1.5` | Açıklama |
| --- | ---: | ---: | --- |
| İngiltere | **3.266,0 / 6.644,7** | **3.266,0 / 6.644,7** | İskoç AI savaş kapısından geçmiyor; hazine akışı da aynı. |
| İskoçya | **12.762,9 / 953,1** | **21.259,6 / 141,2** | İngiliz AI ilanı ve sonraki fetih, mülkiyet/vergi/ticareti değiştiriyor; doğrudan nakit ikramiyesi varsaymayın. |

Değişmemiş eşikte İngiltere pasifken İskoçya'nın 50 yıllık kayıtlı bütçe geliri **2.370,2 vergi + 8.588,5 ticaret**, İskoçya pasifken İngiltere'ninki **4.127,7 vergi + 13.229,4 ticaret** D'dir. `monthly_budget()` ve tüm diğer gerçek hazine yazımları sınıflandırılır; arşivde sınıflandırılmamış gelir/gider görülmedi. Büyük hazineler kayıp bir “bedava nakit” yazımından değil, *mevcut oyun modeli ve harcama kararları altında* tekrarlanan fazla ve yatırım/ticaret etkilerinden oluşuyor. **Bu muhasebe ekonomik gerçekçilik veya kabul edilebilir hazine büyümesi kanıtı değildir.**

**Ayrı, küçük ama gerçek ülkeler-arası transfer kusuru:** Batı/İngiltere ve Batı/Fransa'nın 50 yıllık varsayılan kayıtlarında toplam `tribute_received` sırasıyla **3.754,9 / 5.158,4 D**, `tribute_paid` ise **3.754,2 / 5.157,7 D**; her koşuda **7 ay × 0,1 D = +0,7 D** fark vardır (ör. **1453-07** Napoli 2,7 öder, Papalık 2,8 alır). İki `1.5` kolunda da aynı fark sürer. Ay sonunda **her ülkenin** defteri kendi gerçek hazine değişimiyle sıfır hatayla kapanır; fakat bu, **ülkeler arasındaki haraç transferinin sıfır toplam olduğunu ispatlamaz**. Mevcut `_apply_monthly_change()` ülke sırasına göre durum güncellerken `tribute()` ödeyen ve alan için ayrı hesaplanır; bu sıra/yuvarlama farkı sınanıp tek tutarlı transfer tutarıyla ayrıca düzeltilmelidir. Deneyi kirletmemek ve eski bazları sessizce yeniden yazmamak için burada oynanış kodu değiştirilmedi.

## Tekrar üretim ve sonraki karar

```bash
./scripts/install-godot.sh                         # Sabit Godot 4.8; kuruluysa atla
./scripts/check-godot.sh                           # 12 Godot test paketi, teşhis fikstürü dahil
./scripts/run-simulation-diagnostics.sh --check    # 14 değişmemiş baz; 10/50 önekleri
./scripts/run-diagnostic-experiment.sh --check     # 14 eşik çifti + 8 Britanya kayıt-kontrolü
```

**Doğrulanan durum:** Yerelde kaynak kodundan derlenmiş Godot 4.8 ile import/açılış ve **12/12 test**, değişmemiş bazın `--check`'i **14/14 PASS**, deney `--check`'i **14/14 PASS** (Britanya'da 8 teşhisli/teşhissiz karşılaştırma). [Linux Godot 4 CI 52326112315](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52326112315) **6/6 iş PASS**: aynı iki `--check` ayrı işte, 12 Godot testi, eski sefer arşivi, atlas/topoloji/kaynak ve görsel kapılar. [Windows portable 52326112404](https://github.com/thesyntax1/GRAND-DOMINION/actions/runs/52326112404) **PASS**: yerel Windows import/açılış, 12 test, üç seferli PCK içerik kapısı ve çevrimdışı ZIP artifact.

`--check` yeniden ölçülen oyun/ay/karar JSON'unu arşivle **bire bir** karşılaştırır; `--record` arşiv dosyası zaten varsa üzerine yazmayı reddeder. Geçici çıktı ve loglar Git dışı `build/` altındadır. Arşivden ilave sorgular için örnek: `python3 -c 'import json; d=json.load(open("docs/simulation-diagnostics/raw/diagnostics-britain_polity_1444-scotland-50y-1p5-measured.json")); print(d["diagnostics"]["declarations"])'`.

**Önerilen sonraki *ayrı* iş:** (1) Haraç tutarını ayda bir kez hesaplayıp karşılık gelen ödeyen/alana aynı tutarı yansıt; hem ülke hem ülkeler-arası toplamı test et, **yeni sürümlü baz** üret. (2) Britanya'da hedef seçimi, `strategic_ratio`, `local_forecast` ve skorun dizaynını rol-bağımsız mekanik fikstür + farklı gözlemci koşullarıyla birlikte değerlendirmeden küresel eşiği değiştirme. (3) Hazine birikimi için vergi/ticaretin ve AI yatırım/bakım harcamalarının 10/50 yıllık hedef aralıklarını önceden tanımla. AMD A9-9420/Radeon R5/4 GB Windows 10 üzerinde **grafik 30+ FPS ve oyun RAM <1 GB: NOT VERIFIED**; Linux/Windows başsız testleri bu kabul ölçümü değildir.
