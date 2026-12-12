<p align="center"><img src="pkgbuild/ajandist.png" width="144" alt="Ajandist logosu"></p>

# Ajandist

![Ajandist penceresi](preview.png)

Koyu sayfa: ![Koyu sayfa](preview-dark.png)

Geniş ekran: ![İki sayfalı kitap görünümü](preview-spread.png)

Bölünmüş ekran: ![Dar pencere](preview-compact.png)

Kapak: ![Kapak ve ilk sayfa](preview-cover.png)

Ay sayfası: ![Ayın teması ve sözü](preview-month.png)

Tarihlere göre ayrılan sayfaları olan, seçilen yazı stiliyle yazı yazabildiğiniz,
sayfa üzerine çizim yapabildiğiniz ve zamanı gelince masaüstü bildirimi gösteren
hatırlatıcılar ekleyebildiğiniz bir masaüstü ajandası. Omarchy temasını ve
dilini canlı takip eder.

## Özellikler

- **Düzen:** Solda kenar çubuğu, üstte gezinme çubuğu, sayfanın hemen üstünde
  araç satırı. Renkler noir-components'in "night" paletinden gelir; vurgu rengi
  Omarchy temasından, Omarchy yoksa Ajandist'in altın varağından alınır.
  Kenar çubuğu `Ctrl+B` ile gizlenir, 1000 px altında kendiliğinden kapanır.
- **Spiral cilt:** Geniş pencerede iki sayfa ortadaki metal spiralle birbirine
  bağlanır (solda saat planı, sağda notlar); dar pencerede spiral tek sayfanın
  sol kenarından geçer.
- **Birden fazla ajanda:** Kenar çubuğunun üstündeki ajanda adına tıklayıp
  `Yeni ajanda` ile ayrı bir ajanda açılır; her birinin kendi kapağı,
  sayfaları ve hatırlatıcıları vardır. Ad, kalem simgesiyle değiştirilir. İlk
  ajanda eski veri klasöründe kalır, diğerleri `notebooks/<id>/` altındadır.
- **Mini takvim:** Kenar çubuğunda ayın tamamı görünür. Yazı olan günlerde
  nokta, etiketli günlerde etiket renkleri çıkar; bir güne tıklamak o sayfayı
  açar. Üstteki tarih (`Ctrl+G`) büyük takvimi açar.
- **Günün işleri:** Her güne ait küçük bir iş listesi: yaz, `Enter`'a bas,
  kutuyu işaretle. Üstteki çubuk kaç işin bittiğini gösterir.
- **Etiketler:** Önemli, İş, Kişisel, Sağlık, Aile ve Fikir. Seçilen etiketler
  sayfa başlığında ve takvimde renkli olarak görünür.
- **Çıkartmalar:** Araç çubuğundaki gülen yüz çıkartma paletini açar. Emoji
  sekmesinde birini seçip sayfada istediğin yere tıkla; `Esc` yerleştirmeyi
  iptal eder. "Çıkartmalar" sekmesinde uygulamayla gelen çizim çıkartmalar
  var: Çiçekler (12) ve Pofuduk ve arkadaşları (16). Vektör çizildikleri için
  ne kadar büyütülürse büyütülsün keskin kalırlar; `tools/draw_stickers.py`
  hepsini yeniden üretir.
- **Sayfadaki nesneler:** Not kartı, çıkartma ya da resme tıklayınca seçilir:
  çerçevesi, dört köşe tutamacı ve üstünde koyu bir araç çubuğu çıkar; seçim
  başka yere tıklanana kadar kalır. Sürükleyerek taşınır, herhangi bir köşeden
  büyütülür, araç çubuğundaki çöp kutusu ya da `Delete` siler, `Esc` seçimi
  bırakır.
- **Çıkartmalarım:** Paletin "Çıkartmalarım" sekmesinden bir çıkartma
  sayfasının resmi eklenir; düz arka plandaki her çıkartma ayrı ayrı kesilip
  saydam PNG olarak kütüphaneye girer (`stickers/`, bütün ajandalarda ortak).
  Tıklanan çıkartma sayfaya konur. Komut
  satırından: `ajandist import-stickers sayfa.jpg`.
- **Not kağıtları:** "Not kağıtları" sekmesi çizgili, spiralli, kraft ve kareli
  kartlar koyar; üstlerinde raptiye, mandal, bant, yıldız ya da fiyonk olur.
  Karta tıklayıp el yazısıyla yazılır (yazarken üst kenarından taşınır);
  araç çubuğu kağıdı ve üstündeki tutturucuyu değiştirir. Çıkartmalar ve
  resimler kartların üstünde durur. Kütüphanedeki bir çıkartma da kalem
  düğmesiyle üstüne yazılabilir kağıt olarak konabilir.
- **Ay sayfası:** Kenar çubuğundaki ay adına tıklayınca, basılı ajandalardaki
  gibi ayın adı, teması ve bir sözüyle bir ay sayfası açılır. Yeni aya
  geçince kendiliğinden açılması Ayarlar'dan açılabilir (varsayılan kapalı);
  kapaktan `Ajandayı aç` her zaman doğrudan güne gider.
- **Sayfa tipleri:** Ajanda (varsayılan 08:00–23:00; başlangıç/bitiş saati,
  30 dk/1 saat aralığı, özel saat ekleme ve satır içi saat düzenleme destekli),
  Çizgili, Kareli, Noktalı, Boş; araç çubuğunun solundaki simgelerden seçilir.
  Bugünün sayfasında şu anki saat satırı vurgulanır.
- **Yazı stilleri:** Düz, Kitap, El Yazısı, Bitişik, Baskı, Gazete, Daktilo ve
  Tek Aralıklı; her ad menüde kendi yazı tipiyle görünür. Boyut 11–24 arası
  `−` / `+` ile ayarlanır. Yazı tipleri uygulamanın içinde gelir.
- **Yazı renkleri ve madde listesi:** Renk noktası paleti açar. Bir yazı
  seçiliyse renk yalnız o kısma uygulanır; seçim yoksa sayfanın mürekkep rengi
  değişir. Madde listesi düğmesi (`Ctrl+L`) seçili satırları madde işaretli
  (`• `) hâle getirir; `Enter` yeni madde açar, boş maddede `Enter` listeden
  çıkar.
- **Çizim:** `Çiz` (`Ctrl+D`) araç çubuğunu çizim moduna çevirir: kalem,
  fosforlu kalem (`Ctrl+H`), şekiller (üçgen, kare, yuvarlak, kalp, yıldız,
  ok), silgi (`Ctrl+E`), siyah ve beyaz dâhil 14 kalem rengi, boyut kaydırıcısı,
  geri al, yinele ve temizle. Fosforlu kalem yarı saydam vurgulamalar çizer ve
  kendi renk paletine sahiptir. `Bitti` veya `Esc` yazmaya döner. Silgi
  çizginin yalnız üzerine gelen kısmını siler.
- **Kapak:** Uygulama kapalı bir ajandayla açılır ve kapak kendiliğinden açılır:
  bordo bez cilt, altın varak Ajandist amblemi, yıl ve lastik bant. Kapağın
  içinde isim ve yıl durur; yıl dört hanelidir, 2026 ve sonrası seçilebilir.
  Yıl bir kez seçilir: ajanda ilk kez açılınca o yıla sabitlenir ve kapakta
  artık değiştirilemez.
  Karşı sayfada yılın soruları var. `Ajandayı aç` günlere geçer, üstteki kitap
  simgesi (`Ctrl+Home`) kapağa döner.
- **Sayfa çevirme:** Ok tuşları, `Bugün` yanındaki oklar ve sayfa kenarları
  sayfayı 3B çevirir. Sayfa kenarını tutup çekince sayfa eli izler; üçte
  birini geçmeden bırakırsan geri düşer. Çevirirken kâğıt bükülerek kalkar,
  ışık alır, alttaki sayfaya gölge düşer. İki sayfalı görünümde çevrilen sayfanın arkasında ertesi günün sol
  sayfası görünür. Tek bir GPU çiziminden ibarettir ve yalnız çevirme sırasında
  çalışır; Ayarlar'dan kapatılabilir.
- **Arama:** `Ctrl+F` veya büyüteç, açık ajandanın bütün günlerinde notları,
  saat satırlarını ve işleri arar (Türkçe I/ı, İ/i doğru eşleşir). Sonuca
  tıklamak ya da Enter o güne götürür.
- **Yarına aktarma:** Bitmeyen işler kenar çubuğundaki `Bitmeyenleri yarına
  aktar` ile ertesi güne kopyalanır; bugünkü sayfada ok işaretiyle
  "yarına aktarıldı" olarak kalır.
- **Resimler:** Araç satırındaki resim düğmesi sayfaya PNG, JPEG, GIF veya WebP
  ekler. Resim sayfa içinde serbestçe sürüklenip köşesinden büyütülür, araç
  çubuğundan Polaroid, Klasik, Eskitme, Bantlı ya da Koyu çerçeve eklenebilir;
  dosya ajandanın kendi klasörüne kopyalanır.
- **Dışa / içe aktarma:** Ayarlar'dan bütün ajandalar, resimler ve
  hatırlatıcılar tek bir `.zip` olarak dışa aktarılır. İçe aktarma önce mevcut
  veriyi `backups/` klasörüne yedekler.
- **Veri:** Her ajanda düz JSON dosyalarında tutulur (SQLite yok); okunabilir,
  elle yedeklenebilir.
- **Hatırlatıcılar:** Zil simgesi (`Ctrl+N`) paneli açar; `1 saat sonra`,
  `Bu akşam`, `Yarın sabah` gibi hızlı seçimler vardır. Zamanı gelince
  masaüstü bildirimi ve uygulama içi uyarı gösterilir.
- **Ayarlar:** Ses, koyu sayfa, ay açılışları ve kenar çubuğu anahtarları;
  seçimler `~/.config/ajandist/ui.ini` dosyasında saklanır.
- **Otomatik kayıt:** Yazı, çizim, işler, etiketler, çıkartmalar,
  hatırlatıcılar ve kapak `~/.local/share/ajandist/` altına JSON olarak yazılır.
  Eski `Ajanda` sürümünün verileri ilk açılışta bu klasöre taşınır.

## Kısayollar

| Tuş | İşlev |
| --- | --- |
| `Ctrl+F` | Ajandada ara |
| `←` / `→` | Önceki / sonraki gün (yazı alanındaysan önce `Esc`) |
| `Ctrl+←` / `Ctrl+→`, `PgUp` / `PgDn` | Önceki / sonraki gün, yazarken de |
| `Ctrl+T` | Bugüne dön |
| `Ctrl+G` | Tarih seç |
| `Ctrl+Home` | Kapak sayfasına dön |
| `Ctrl+B` | Kenar çubuğunu aç/kapat |
| `Ctrl+N` | Yeni hatırlatıcı |
| `Ctrl+L` | Madde listesi aç/kapat |
| `Ctrl+D` | Çizim modunu aç/kapat |
| `Ctrl+H` | Fosforlu kalemi aç/kapat |
| `Ctrl+E` | Silgiyi aç/kapat |
| `Ctrl+Z` / `Ctrl+Shift+Z` | Son çizgiyi geri al / yinele |
| `Delete` | Seçili not kartını, çıkartmayı ya da resmi sil |
| `Esc` | Seçimi bırak; çizim ya da çıkartma modundan çık |
| `F1` | Kısayolları göster |
| `Ctrl+Q` | Çık |

Boşluk tuşu ve harfler yazı yazmak için ayrılmıştır; bu yüzden eylemler `Ctrl` ile başlar.

## Geliştirme

Sayfa çevirme gölgelendiricileri `src/shaders/` altındadır; derlenmiş `.qsb`
dosyaları depoda durur. Gölgelendiriciyi değiştirince `bin/shaders` ile yeniden
derle (`qt6-shadertools` gerekir).

```sh
bin/build     # qmake6 + make
bin/test      # offscreen Qt Test
bin/install   # makepkg -fsi, uygulamayı menüye kurar
```

Ajanslar için ekransız komutlar:

```sh
ajandist list --json     # sayfa tarihleri ve hatırlatıcılar
ajandist export --json   # tüm veriler
```
