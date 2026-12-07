<p align="center"><img src="pkgbuild/ajandist.png" width="144" alt="Ajandist logosu"></p>

# Ajandist

![Ajandist penceresi](preview.png)

Koyu sayfa: ![Koyu sayfa](preview-dark.png)

Geniş ekran: ![İki sayfalı kitap görünümü](preview-spread.png)

Bölünmüş ekran: ![Dar pencere](preview-compact.png)

Tarihlere göre ayrılan sayfaları olan, seçilen yazı stiliyle yazı yazabildiğiniz,
sayfa üzerine çizim yapabildiğiniz ve zamanı gelince masaüstü bildirimi gösteren
hatırlatıcılar ekleyebildiğiniz bir masaüstü ajandası. Omarchy temasını ve
dilini canlı takip eder.

## Özellikler

- **Sayfa tipleri:** Ajanda (08:00–20:00 saat dilimleri), Çizgili, Kareli,
  Noktalı, Boş. Açık kitap görünümünde üst araç çubuğunda, kalem simgesinin
  hemen yanında `Sayfa şekli` seçicisi vardır (`Çizgili / Kareli / Noktalı /
  Boş`); böylece not sayfasının deseni doğrudan üstten değiştirilir.
- **Yazı stilleri:** Düz, Kitap, El Yazısı, Bitişik, Baskı, Gazete, Daktilo ve
  Tek Aralıklı; boyut 11–24 arası ayarlanır. Stil ve boyut sayfaya göre
  kaydedilir. Yazı tipleri uygulamanın içinde gelir (Caveat, Dancing Script,
  Patrick Hand, Playfair Display, Courier Prime), böylece sistemde font
  kurulu olmasa da her stilde aynı görünür. Üst çubukta sayfa, stil ve boyut
  denetimleri tek satırda yan yana durur; yazı boyutu `−` / `+` düğmeleriyle
  değişir ve yazıya anında yansır.
- **Ayarlar menüsü:** Üst çubuktaki `⚙` düğmesi `Ayarlar` başlığı altında ses,
  koyu sayfa ve yardım seçeneklerini tek yerde toplar; araç çubuğu kısa kalır.
- **Kitap hissi:** Yumuşak krem rengi kağıt, gölgeli sayfa kenarı, serif yazı
  (varsayılan: Kitap) ve sayfa değişiminde hafif bir çevirme hareketi. Üst
  çubuktaki `⚙` ayarlar menüsünden `Koyu sayfa` seçilerek aynı sayfa gerçek
  siyah bir koyu sayfaya döner; seçim kaldırılınca krem geri gelir.
- **Bölünmüş ekran:** 900 px altında üst çubuk sıkışır, çizim araçları kendi
  satırına geçer ve sayfa kenar boşlukları küçülür. Pencere 560×460'ya kadar
  küçültülebilir ve açılışta ekrandan büyük açılmaz. Ajanda satırları yazı
  boyutuyla birlikte büyür; pencere kısaysa saat listesi kaydırılabilir.
- **Açılış sayfası:** Uygulama her açılışta kapak sayfasıyla başlar. Ad soyad,
  yıl gibi pratik bilgiler bir tarafta; hayat amacın, yılın hedefi ve kendine
  notun diğer tarafta durur. Sağ ok, `Bugün` veya
  tarih seçimi ajandaya geçer; üst çubuktaki `⌂` ya da `Ctrl+Home` kapağa döner.
- **Geniş ekran kitabı:** Pencere 1400 px ve üzerine genişletildiğinde açık bir
  kitap görünümü olur: solda saat planı, sağda notlar ve çizim, ortada gölgeli
  sırt. Dar ekranda tek sayfa ve sayfa tipi seçimi kalır.
- **Ekrandan sayfa değiştirme:** Üstteki `◀ ▶` düğmeleri, takvim simgesi `▦` veya
  tarih yazısıyla açılan aylık takvimden bir gün seçin; sayfanın sol/sağ kenarına
  tıklamak da önceki/sonraki güne geçer.
- **Sayfa sesi:** Gün değiştirildiğinde çok yumuşak bir kitap sayfası çevirme
  sesi çalınır: geniş, alçak bir kağıt fırçası ve çok hafif bir köşe kalkışı.
  Müzikal nota, keskin hışırtı veya belirgin vuruş yoktur.
  Sessize almak için üst çubuktaki `⚙` ayarlar menüsündeki `Ses` satırını
  kullanın. Ses dosyası uygulama tarafından üretilir, indirilen bir dosya yoktur.
- **Çizim:** `✎` ile çizim modunu açın, fareyle veya dokunarak çizin. Çizgiler
  aynı sayfanın üzerinde görünür, yeniden boyutlandırınca ölçeklenir ve kapanıp
  açıldığında korunur. Ekranda renk noktası kalmaz: `✎` düğmesine tıklayınca
  kalem paleti açılır, bir renk seçince kapanır. `▱` silgi çizginin sadece
  üzerine gelen kısmını siler; geri al/yinele silinen kısmı da geri getirir.
  Kalem (1–24) ve silgi (6–48) boyutu, yanındaki `−` / `+` düğmeleriyle
  büyütülüp küçültülür; aradaki `•—•` işareti küçükten büyüğe doğru boyut
  ölçeğini gösterir. Boyutlar anında çizim tuvaline yansır. Çizim araçları
  açıldığında sağ tarafta bir arada kalır, satır boyunca yayılmaz. Temizleme
  düğmesi tüm çizimleri kaldırır.
- **Yazmaya başlama:** Boş bir not sayfasında istediğin yere tıkla; yazı tam
  o noktadan başlar. Sayfaya bir şeyler yazdıktan sonra normal metin kutusu
  davranışı geri gelir; gün veya sayfa değiştirince başlangıç noktası sıfırlanır.
  Çizgili sayfada yazı satırları gerçek metin yüksekliğine göre çizilen
  çizgilerin üzerine oturur; el yazısı da üstte havada kalmaz. “Notunuz”
  ipucu yazı başlayınca kaybolur, böylece metnin üstüne binmez.
- **Yazı renkleri:** Stil menüsünün yanındaki `Renkler` düğmesi, yazı rengi
  paletini hemen altında açar. Not sayfasında ve ajanda saat satırlarında bir
  yazı seçiliyse renk yalnız o seçili kısma uygulanır; seçim yoksa sayfanın
  varsayılan yazı rengi değişir. İlk renk kağıdın kendi mürekkep rengini
  (krem/siyah moda göre) kullanır. Araç düğmeleri ve paletler küçültülmüştür,
  dar pencerede de aynı düzen korunur.
- **Hatırlatıcılar:** Başlık, tarih ve saat ekleyin; zaman gelince masaüstü
  bildirimi ve uygulama içi uyarı gösterilir.
- **Otomatik kayıt:** Yazı, çizim, hatırlatıcılar ve kapak bilgileri
  `~/.local/share/ajandist/` altına JSON olarak yazılır; kapak ayrı bir
  `cover.json` dosyasındadır ve günlük sayfa listesine karışmaz. Eski `Ajanda`
  sürümünün verileri ilk açılışta bu klasöre taşınır.

## Kısayollar

| Tuş | İşlev |
| --- | --- |
| `Ctrl+D` | Çizim modunu aç/kapat |
| `Ctrl+E` | Silgiyi aç/kapat |
| `Ctrl+Z` / `Ctrl+Shift+Z` | Son çizgiyi geri al / yinele |
| `Ctrl+←` / `Ctrl+→` | Önceki / sonraki gün |
| `Ctrl+T` | Bugüne dön |
| `Ctrl+Home` | Kapak sayfasına dön |
| `Ctrl+N` | Yeni hatırlatıcı |
| `F1` | Kısayolları göster |
| `Ctrl+Q` | Çık |

Boşluk tuşu ve harfler yazı yazmak için ayrılmıştır; bu yüzden ana eylem `Ctrl+D`'dir.

## Geliştirme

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
