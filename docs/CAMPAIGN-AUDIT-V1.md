# Üç sefer · pasif 10/50 yıllık simülasyon baz ölçümü

**27 Aralık 2026 · Godot 4.8 · gözlem, denge düzeltmesi değil.** Bu çalışma Batı Avrasya'nın **şematik** seferi, kaynaklı ama modern ADM1 referanslı Boğazlar dilimi ve yaklaşık dönemsel siyasi yayılımlı **iki oyun eyaletli** Britanya ana ada pilotunu aynı denetim aracıyla çalıştırır. Yeni tarihî nüfus, county sınırı, gemi/ordu envanteri veya tam Avrupa iddiası getirmez. Önceki [Living World önce/sonra raporu](LIVING-WORLD-V1.md) ve ham dosyaları değiştirilmedi.

## Yöntem ve karşılaştırılabilirlik

- `scripts/run-campaign-audits.sh --record` yalnız **yeni** baz dizini boşsa 14 JSON'u üretir; var olan kanıtı üzerine yazmayı reddeder. `--check` aynı **7 pasif gözlemci × 10/50 yıl** koşularını yeniden üretip oynanış alanlarını arşivlenen JSON'la bire bir karşılaştırır. Her çıktı ayrı ufuk adlıdır (`campaign-<senaryo>-<gözlemci>-10y/50y.json`); eski `before/after` dosya adları ve raporları bozulmaz. CI'daki ayrı iş bu `--check` komutunu çalıştırır. İlk kayıt ve ikinci yerel tekrar **14/14 PASS**; Linux CI sonucu **henüz bekleniyor**.
- Gözlemci oyuncu komut vermez. Bekleyen kurgusal olayda açıkça `decline` seçilir; başka hiçbir olay tarihî gerçek olarak yorumlanmaz. 10/50 yıllık koşular aynı başlangıç ve kesin yıldönümü kullanır; ilk 10 yılın yıllık durumları aynı gözlemcinin 50 yıllık çıktısındaki ilk 10 yılla **tam eşleşti**. Batı ve Britanya `1444-01-01`→`1494-01-01` (**18.263 gün**), Boğazlar `1444-11-11`→`1494-11-11` (**18.262 gün**). Kayıt→diskten yükleme→iki ayrı 60 günlük devamın eşitliği 5. yılda **14/14**, 25. yılda **7/7** PASS; dışarıdan bir gerçek Windows kullanıcı kayıt dosyası sınanmadı.
- Yalnız `headless_audit_ms` ve `linux_headless_peak_rss_kb` makineye bağlı oldukları için tekrar karşılaştırmasından çıkarılır; savaş/antlaşma sırası, yıllık ülke durumları, bütçeler, filo/kuşatma, çöküş ve kayıt kontrolleri **tam** karşılaştırılır. Bunlar Linux başsız kaynak tüketimi; hedef AMD A9-9420/Radeon R5/4 GB Windows 10 cihazında grafik FPS/RAM **NOT VERIFIED**.
- Yeni `campaign` çıktısında `audit_version=4`: **çift sayıda yaşayan ülkenin hazine medyanı aritmetik orta ikilinin ortalamasıdır**. Eski v3 `before/after` ham kanıtında üst-orta değer (iki ülke varsa büyük olan) kullanılıyordu; o dosyalar **değiştirilmedi**. Bu tabloda v4 matematiksel medyan yer alır; iki ülkelik eski v3 medyanıyla doğrudan kıyaslama doğru değildir. Batı/Boğazlar'ın beş 50 yıllık eski `after` kaydı ile yeni kayıtlar arasında *faz/şema, ölçüm süresi/RSS ve bu düzeltilmiş istatistik haricindeki* tüm JSON alanları **aynı** çıktı.
- Gözlemci değiştirmek **başka bir rastgele seed değildir**: gözlemci pasiftir, diğer devletlerin AI olup olmaması değişir. Savaş günleri eşzamanlı savaş sürelerinin **toplamıdır**, benzersiz takvim günü değildir; antlaşma imzaları süresi dolup yeniden kurulan sözleşmeleri de sayar. Tablodaki yaşayan devlet medyanı ülke sayımı değildir. 10 ve 50 yıl aynı başlangıç olduğundan **14 bağımsız örneklem değil, 7 eşlenik çift**.

## Ölçülen sonuçlar — düzeltme yapılmadan

| Sefer · pasif gözlemci | Savaş ilanı/sonuçlanan 10 → 50 yıl | Toplam savaş günü 10 → 50 | 50. yılda yok olan | Antlaşma imzası 10 → 50 | Canlı ülke hazine medyanı (D) 10 → 50 | Ham JSON |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Şematik Batı · İngiltere | **10/10 → 17/17** | 282 → 919 | 4 | 254 → 1.073 | 141,0 → 8.474,6 | [10](campaign-audit/raw/campaign-western_eurasia_1444-england-10y.json) / [50](campaign-audit/raw/campaign-western_eurasia_1444-england-50y.json) |
| Şematik Batı · Fransa | **9/9 → 16/16** | 268 → 905 | 4 | 240 → 1.010 | 127,6 → 8.517,0 | [10](campaign-audit/raw/campaign-western_eurasia_1444-france-10y.json) / [50](campaign-audit/raw/campaign-western_eurasia_1444-france-50y.json) |
| Şematik Batı · Osmanlı | **11/11 → 13/13** | 493 → 521 | 3 | 270 → 1.087 | 128,7 → 8.732,0 | [10](campaign-audit/raw/campaign-western_eurasia_1444-ottomans-10y.json) / [50](campaign-audit/raw/campaign-western_eurasia_1444-ottomans-50y.json) |
| Boğazlar · Bizans | **1/1 → 1/1** | 37 → 37 | 1 | 0 → 0 | 244,8 → 39.438,6 | [10](campaign-audit/raw/campaign-marmara_source_1444-byzantium-10y.json) / [50](campaign-audit/raw/campaign-marmara_source_1444-byzantium-50y.json) |
| Boğazlar · Osmanlı | **0/0 → 0/0** | 0 → 0 | 0 | 0 → 0 | 615,8 → 3.583,7 | [10](campaign-audit/raw/campaign-marmara_source_1444-ottomans-10y.json) / [50](campaign-audit/raw/campaign-marmara_source_1444-ottomans-50y.json) |
| Britanya · İngiltere | **0/0 → 0/0** | 0 → 0 | 0 | 0 → 0 | 417,0 → 4.955,4 | [10](campaign-audit/raw/campaign-britain_polity_1444-england-10y.json) / [50](campaign-audit/raw/campaign-britain_polity_1444-england-50y.json) |
| Britanya · İskoçya | **0/0 → 0/0** | 0 → 0 | 0 | 0 → 0 | 956,8 → 6.858,0 | [10](campaign-audit/raw/campaign-britain_polity_1444-scotland-10y.json) / [50](campaign-audit/raw/campaign-britain_polity_1444-scotland-50y.json) |

**Durağanlık ve uç davranışlar:** Britanya'nın her iki pasif gözlemcisinde **50 yıl savaş/antlaşma yok**. İki ülkeden biri pasif oyuncuyken diğerinin oyuncu adına gönüllü antlaşma imzalayamaması tasarlanmış kuraldır; **sıfır antlaşma tek başına diplomasi arızası kanıtı değildir**. Ancak **sıfır savaş**, kontrol edilmiş Britanya savaş/AI mekanik fikstürleri oynanabilir olsa da, bu başlangıç şartlarında kendiliğinden çalışan bir İngiltere–İskoçya çatışmasının **gösterilmediğini** kanıtlar. 50. yılda İngiltere gözleminde hazine İngiltere **3.266,0 D**, İskoçya **6.644,7 D**; İskoçya gözleminde İngiltere **12.762,9 D**, İskoçya **953,1 D**. Bu kaynaklı 1444 ekonomi değil, **oyun hazine birikimi riski**.

Batı/İngiltere koşusunda savaş ilanlarının **10'u ilk 10 yılda, 0'ı 10–40. yıllar arasında, 7'si son 10 yılda**; Batı/Osmanlı gözleminde **11'i ilk, 2'si ikinci 10 yılda**, son 30 yılda **0**. Son dönem toplam ilanı görmek, uzun barış aralığını gizlememeli. Boğazlar/Bizans gözleminde Bizans **219. sefer gününde**, 37 gün süren bir savaşın sonunda yok olur; Osmanlı gözleminde 50 yıl savaş olmaz. Bizans gözlemindeki tek hayatta kalan Osmanlı hazinesi **39.438,6 D**'ye çıkarken aynı Osmanlı pasif gözlemciyken **6.600,2 D**; ortanca/hazine farkını gözlemci rolünden ayrı düşünmeyin. Canlı ülkelerin negatif hazine ayı bu 14 baz koşusunda **0**; bu, uzun vadeli dengeyi doğrulamaz.

**Öncelik kararı:** Bu baz ölçümü AI'ı düzeltmiş veya 1444 tarihsel dengeyi kurmuş **değildir**. Önce Britanya'da deklarasyon/tehdit kapıları ve gelir–harcama yollarını kontrollü fikstür + pasif gözlem ayrımıyla incelemek; Batı'daki 10–40 yıllık sessizliğin ve Boğazlar'ın gözlemciye bağlı çöküşünün tasarım hedefleriyle karşılaştırılması gerekir. Ardından kaynak yeterliyse İrlanda/adalar araştırması, **ondan sonra** ayrıntılı tarihsel idari geometri; AMD A9 hedef makinede gerçek grafik profil ayrı kabul kapısıdır. Dünya/2.000 eyalet, yeni tarih veya gerçek cihazda 30 FPS bu çalışmadan çıkarılamaz.

### Yeniden üretim

```bash
./scripts/install-godot.sh     # Godot 4.8 kurulu değilse
./scripts/run-campaign-audits.sh --check
# Yalnız ilk kez, yeni ve boş baz dizininde: ./scripts/run-campaign-audits.sh --record
```

Ham JSON'ların makineye bağımlı Linux RSS/süre alanları bir kez ölçülmüştür; tekrar komutu yalnız bu iki alanı dışarıda bırakır. Çıktı/loglar Git dışı `build/balance/` ve `build/campaign-audit/` dizinlerindedir. Godot test paketleri ve Windows export bu ayrı otomatik denetimin yerine geçmez.
