# Harita veri kaynağı

`ne_110m_land.geojson` ve `ne_110m_lakes.geojson`, [Natural Earth Vector](https://github.com/nvkelso/natural-earth-vector) projesinin 110m ölçekli, kamu malı (public domain) kıyı/göl verilerinden alınmıştır. Depodaki açıklama veri kümesini açıkça public domain olarak tanımlar. Bu iki dosya yalnızca coğrafi taban katmanı içindir.

`tools/build_atlas.py`, `data/scenarios/1444.json` içindeki tarafımızdan tanımlanmış eyalet tohumlarını kullanarak **şematik** iç sınırları üretir. Bunlar gerçek 1444 eyalet sınırları değildir ve başka bir oyunun haritasından kopyalanmamıştır.

Harita yeniden üretimi (yalnızca içerik geliştirme için; oyuncunun ihtiyacı yoktur):

```bash
python3 -m pip install shapely==2.1.2
python3 tools/build_atlas.py
```
