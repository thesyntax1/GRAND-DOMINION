# Harita veri kaynağı

`ne_50m_land.geojson` ve `ne_50m_lakes.geojson`, [Natural Earth Vector](https://github.com/nvkelso/natural-earth-vector) projesinin 50m ölçekli, kamu malı (public domain) kıyı/göl verilerinden alınmıştır. Dosyalar doğrudan GitHub kaynak deposunun Git blob'larından alınarak Git SHA-1 özetleri (`c412c52b5286ba727dcb7047ecd6080bcbeb8298`, `5ddced58279ea13ae5023929f135bb7ecfd12d95`) doğrulanmıştır. Önceki `ne_110m_*.geojson` kaynakları karşılaştırma için tutulur; **varsayılan şematik Batı Avrasya atlası** yalnız 50m verisini kullanır. Ayrı seçilebilir Boğazlar kaynak dilimi 10m Natural Earth kara/ADM1 ve fiziksel deniz verisiyle ön işlenir; lisans, Git blob sürümleri ve türetme için depodaki [`tools/historical/README.md`](../historical/README.md) (Windows ZIP'de `Licenses/Historical-map-sources.md`) belgesine bakın. Depodaki açıklama veri kümesini açıkça public domain olarak tanımlar. Bu dosyalar yalnızca coğrafi taban katmanı içindir.

`tools/build_atlas.py`, `data/scenarios/1444.json` içindeki tarafımızdan tanımlanmış eyalet tohumlarını kullanarak **şematik** iç sınırları üretir. Bunlar gerçek 1444 eyalet sınırları değildir ve başka bir oyunun haritasından kopyalanmamıştır.

Harita yeniden üretimi (yalnızca içerik geliştirme için; oyuncunun ihtiyacı yoktur):

```bash
python3 -m pip install shapely==2.1.2
python3 tools/build_atlas.py
```
