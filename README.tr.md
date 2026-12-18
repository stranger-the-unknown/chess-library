# Chess Library

*[English](README.md) · **Türkçe***

Satranç oyunlarını okumak, bulmaca çözmek, açılış çalışmak ve **tamamen
cihazda çalışan** bir rakibe — insan gibi oynayan Maia'ya ya da
Stockfish'e — karşı oynamak için bir uygulama. İnternet bağlantısı
gerekmez; hiçbir veri dışarı gönderilmez.

**Android**, **Windows** ve **Linux** üzerinde çalışır. Arayüz pencere genişliğine uyum
sağlar: telefonda alt gezinme çubuğu, masaüstünde soldaki gezinme şeridi
kullanılır. Geniş pencerede oyun ekranı iki sütuna ayrılır — solda tahta,
sağda hamle listesi ve düğmeler. Aynı yerleşim bulmaca çözerken ve
açılış çalışırken de kullanılır. Masaüstünde tahtanın boyutu ayarlardan
seçilir (küçük / orta / büyük): üçü de pencerenin verebildiği en büyük
tahtanın oranıdır, yani seçim her ekranda gözle ayırt edilir.

Android'de boyut sorulmaz, tahta sığdığının tamamı kadardır. Telefon
dikey, tablet yatay çalışır. Kitap okurken ekran kendiliğinden dönmez.
**Okuma ayarları** üzerinden tüm kitaplar için dikey veya yatay yönü seçebilirsin.

Diller: Türkçe ve İngilizce. Ayarlardan değiştirilir; varsayılan sistem
dilidir.

---

## Motor (Stockfish)

- **Analiz, bulmaca ve üst iki seviye** → resmi Stockfish, ayrı UCI OS süreci (Dart ile yazılmış bir satranç motoru yok)
- **Uzman ve Usta** → güç sınırı (`Skill Level` / `UCI_LimitStrength`+`UCI_Elo`). Usta = tam güç. Alttaki seviyeler Maia (aşağıda).
- **Bulmaca ve canlı analiz** → tam güç Stockfish
- **Çekirdek**: motor *hamlesi* telefonda da bilgisayarda da tek
  çekirdekle üretilir, böylece bir kademe her cihazda aynı anlama gelir.
  *Analiz* masaüstünde çekirdeklerin yarısını (en çok dördünü) ve daha
  büyük bir hash kullanır; orada motor rakip değil, araçtır.
- **Tempo**: motorun cevabı, senin hamlenden en erken 0,70 saniye sonra
  görünür. Alt kademelerde arama neredeyse anında bitiyor ve hamle,
  neyin alındığı görülmeden tahtada beliriyordu.
- `flutter_stockfish` **kullanılmaz**
- İkili dosyalar **gitignore**'dadır; indirme:
  - Windows: [`windows/stockfish/README.md`](windows/stockfish/README.md)
  - Android: [`android/stockfish/README.md`](android/stockfish/README.md)
- Stockfish yoksa veya çökerse: boş sonuç, takılma yok; UCI süreci yeniden başlatılabilir. Dart yedek yok.
- Arama iptali süreci **yeniden kurmaz**: motora `stop` yazılır ve kendi
  `bestmove` satırı beklenir (bir saniyelik emniyetle).

## İnsan gibi rakip (Maia)

Stockfish'in zayıflatılmış seviyeleri insan gibi oynamıyordu: en iyi
hamleyi arayıp arada rastgele büyük hatalar yapıyor, bir konumda derin
bir taktik görüp başka bir konumda vezir asıyordu. Düşük puanlı bir
oyuncu için bu hemen sırıtıyordu.

- **800'den 2400'e dokuz seviye** (200'er puan) →
  [Maia-3](https://github.com/CSSLab/maia3) (CSSLab, Toronto
  Üniversitesi; AGPL-3.0). Puanlar Lichess puanıdır.
- Maia en iyi hamleyi **aramaz**: o puandaki Lichess oyuncularının o
  konumda hangi hamleleri hangi sıklıkla oynadığını tahmin eder. Hamle
  bu dağılımdan çekilir (dağılımın en ucundaki %5'lik kuyruk atılır);
  yani hataları da o puandaki insanların hataları. Aynı konumda hep aynı
  hamleyi oynamaz.
- Son **sekiz konuma** bakar: oyunun gidişatını görür, yalnızca tahtadaki
  anlık durumu değil.
- Model (5 milyon parametre, ~10 MB) uygulamanın içindedir; Dart ile
  yazılmış bir ağla, **cihazda ve arka planda** çalışır. İnternet
  gerekmez. Orijinal Python modeliyle aynı olasılıkları verdiği testle
  doğrulanır (`test/maia_test.dart`, 110 konum, en büyük fark 0,000003).
- Seviyeler birbirinden ayrışıyor: kendi aralarındaki 30'ar oyunda
  400 puan yukarıdaki seviye 800→1200'de %83, 1200→1600'da %82,
  1600→2000'de %73, 2000→2400'de %68 puan aldı. Üst uçta fark daralıyor.
- Ağırlık dosyası **gitignore**'dadır; üretimi:
  [`assets/maia/README.md`](assets/maia/README.md). Dosya yoksa ya da
  açılamazsa oyun "Maia açılamadı" der ve sebebini yazar; tahta iki
  tarafa açılır. Stockfish'e gizlice geçilmez: bir hata böyle fark
  edilmeden kalırdı.

---

## Oyna

Uygulama her yeni oturumda **Oyna** sekmesinde açılır. Arka plandan döndüğünde kaldığın ekran korunur.

**Motora karşı oyna** — Rakibini seçersin: 800'den 2400'e dokuz puan
seviyesinde **insan gibi oynayan Maia** ya da **Stockfish** (Uzman, Usta).
Seçtiğin seviyenin nasıl oynadığı kısaca yazıyor. Eski sürümdeki
seçimin en yakın yeni seviyeye taşınır. Rengini beyaz, siyah ya da **rastgele** belirleyebilirsin; seçimin zorluk
gibi hatırlanır. İstersen
normal diziliş yerine **kendi kurduğun pozisyondan** başlarsın. Oyun
bitince sonuç kartında **Yeni oyun** ve **Listeye kaydet** düğmeleri çıkar.
"Listeye kaydet" son kaydettiğin listeyle açılır; kendi oynadığın oyunun
adı tarihten gelir ("Oyun 2026-11-24 12:30").

**PGN yükle** — Bir dosyadan ya da panodan yapıştırarak. Bir dosyada
istediğin kadar oyun olabilir: oyunlar listelenir, seçtiklerini **yeni bir
liste olarak kaydedersin** ya da **var olan bir listeye eklersin**.
Başlıklar ve `[FEN]` ile başlayan oyunlar okunur. Yorumlar, varyantlar ve
NAG işaretleri ana hattı bozmadan ayıklanır: dosya sorunsuz açılır, ama bu
bilgiler saklanmaz ve uygulamada görünmez. Hamlesi olmayan, yalnızca
pozisyon taşıyan oyunlar listeye alınmaz. Uzun dosyalarda ilerleme çubuğu
görünür, uygulama donmaz. Bir yorum ya da varyant parantezi kapanmamışsa
oyun işaretlenir: o noktadan sonrası okunamamıştır. Chess960 gibi satranç
varyantlarının oyunları alınmaz; kaç tanesinin atlandığı söylenir.

**Serbest tahta** — İki tarafı da senin oynadığın analiz tahtası.

**Pozisyon kur** — Taş paleti, hamle sırası, rok hakları ve geçerken alma
karesiyle tam bir pozisyon düzenleyici. FEN alanına doğrudan yazabilir ya da
panodan yapıştırabilirsin. Kurduğun pozisyonu analiz eder ya da motora karşı
oynarsın; menüden tahtayı PNG olarak kaydedebilirsin.

---

## İnteraktif kitaplar

**Oyna → İnteraktif kitaplar** bölümündeki kitaplık başlangıçta boştur.
**Dosyadan ekle** ile Chess Library biçiminde JSON veya TXT dosyası seç
ya da **JSON yapıştır** ile kitap metnini ekle. İstersen
[örnek kitabı](examples/books/f7_tr.json) ayrıca indirip içe aktar.
Kitabı kaldırmak için yanındaki çöp kutusuna dokun ve silmeyi onayla.
Seçtiğin kitap ve okuma konumu silinir. Kaynak dosya korunur.

Hamleye dokunarak konumu ve açıklamayı aç. Metin içindeki bir örneğin
başlığı başlangıcı, hamleleri ise ilgili konumu açar. İç içe varyantlardan
geri tuşuyla birer adım çıkarak okuduğun paragrafa dönebilirsin.

- Tahtada bir hamle yapınca deneme başlar. Sorularda önce **Dene** ile
  serbest çalışmaya geç. Soru simgesi açıklamanın sonundaki soruya götürür.
- Geri ve ileri oklarıyla denemede gez, işlemci simgesiyle motoru aç.
  Motor satırından istediğin hamleye kadar oynat. **Kitaba dön** veya
  geri tuşu asıl konumu getirir. Denemeler kitapta ilerleme sayılmaz.
- **Okuma ayarları** bölümünde yazı boyutu, ekran yönü ve tahta konumu
  (dikeyde üst veya alt, yatayda sol veya sağ) tüm kitaplar için ortaktır.
- Tahta yönü her kitap için ayrı kaydedilir. Varsayılan beyazdır.
  **Bölüme göre** seçeneği yazarın önerisini uygular.
- **Oyuncunun gözünden oku** ile bir ad seç veya adın bir kısmını yaz.
  Her oyunda oyuncunun taşları altta görünür. Eşleşme yoksa veya ad iki
  tarafa da uyuyorsa kitabın temel yönü geçerlidir. Oyuncu seçiliyken
  çevirme düğmesi yalnızca o anki görünümü geçici olarak değiştirir.
  Tam yedekleme kitapları, okuma konumlarını ve ayarları içerir.

Oyuncu odaklı kitaplarda her oyunu ayrı bir bölüm olarak yaz. Bölümün
`white` ve `black` alanlarına oyuncu adlarını ekle. Aynı oyunun
yan varyantları da bu renkleri kullanır. Oyuncu bilgisi olmayan eski
kitaplar da açılır.

Kendi kitabını üretmek için [örnek isteği](Kitap-Istegi-11.3.txt) düzenle.
Her kitap için benzersiz bir kimlik kullan. Uygulama hamlelerin geçerliliğini
denetler. Yorumların doğruluğunu analiz tahtasında inceleyebilirsin.

## Tahta ekranı

Taşları sürükleyerek ya da önce taşa, sonra hedef kareye dokunarak
oynarsın. Terfi ederken hangi taşı istediğin sorulur.

**Motor analizi** — Sağ üstteki grafik simgesiyle açılır. Tahtanın
altındaki satırda skor, ana varyant ve arama derinliği görünür; en iyi
hamle de tahtada ok olarak çizilir. Motor ayrı bir süreçte çalışır, tahta
akıcı kalır. Motora karşı oyunda ok yalnızca senin sıranda çizilir.

**Gezinme** — Hamle listesindeki herhangi bir hamleye dokunarak o konuma
gidersin; alttaki düğmelerle bir ileri, bir geri, başa ya da sona gidersin.

**⋮ menüsü** — Listeye kaydet, PGN / FEN kopyala, tahtayı PNG kaydet, FEN
yapıştır, pozisyonu düzenle ve **Bu konumdan motora karşı oyna** (tahtadaki
konumdan, sıradaki tarafla). Kayıtlı bir oyunda desteklenen cihazlarda
kayıt seçenekleri en üsttedir. Başa dönmek için ⏮ düğmesini kullan.

**İşaretleme (fare ile)** — Bir kareye **sağ tıklamak** o kareyi işaretler;
**sağ tuşu basılı tutup sürüklemek** iki kare arasına ok çizer. Aynı yere
yeniden sağ tıklamak işareti kaldırır, sol tık hepsini siler. İşaret rengi
seçili tahtadan türetilir, bu yüzden her tahtada seçilir.

**Deneme hamleleri** — Kayıtlı bir oyuna bakarken tahtaya istediğin hamleyi
oynayıp motorun değerlendirmesinin nasıl değiştiğini görebilirsin. Bu
hamleler oyunun kendisine yazılmaz: hamle listesinde görünmez, PGN'e girmez,
kaydedilmez ve ekrandan çıkınca kaybolur. Şeritteki düğmelerle son denemeyi
geri alır ya da oyuna dönersin. Telefonda şerit, sonuç kartının yerinde
çıkar (yeri baştan ayrılıdır): tahta ve adlar kaymaz; satır uzayınca en
son denenen hamleler görünür. Deneme hamlesi motoru kendiliğinden açar;
istemezsen Ayarlar → Motor → **Deneme hamlesinde motoru aç**'ı kapat.
İzlemeyi durdurup hamle denedikten sonra devam edersen önce oyunun kendi
konumuna dönülür, sıradaki hamle ondan sonra gelir.

**Video kaydı** — Android ve Linux'ta (X11) oyun veya açılış çalışma
ekranındaki ⋮ menüsünden kayıt biçimini seç. Her iki seçenek de oyunu
veya varyantı baştan sona oynatır ve MP4 dosyasını otomatik kaydeder.

- **Reels / Shorts** ortadaki 9:16 alanı 1080 × 1920 piksel olarak
  kaydeder. Yatay pencerede de dikey video üretir. Hamle çubuğunda
  yalnızca oynanmış hamleler görünür. **Sonucu oyunun sonunda göster**
  açıksa sonuç kartı son düellodan sonra belirir.
- **Ekran kaydı al** ekran veya pencere oranını korur. Yatay bir video
  için pencereyi yatay açıp bu seçeneği kullan.

Dikey video için telefonu dik tut veya Linux'ta pencereyi olabildiğince
yüksek aç. Küçük bir kaynak görüntü büyütüldüğünde ayrıntılar yumuşayabilir.
Kayıt sırasında pencerenin boyutunu veya ekran yönünü değiştirme.
Android'de 1080 × 1920 H.264 kodlama desteklenmiyorsa **Ekran kaydı al**
ile devam edebilirsin. Linux'ta dikey video için GStreamer'ın
`videocrop` bileşeni gerekir.

1. Tahta başa sarılır. Android her seferinde "ekranı kaydetsin mi?" diye
   sorar. Videonun sesi uygulamanın kendi hamle seslerinden üretilir: her
   ses eksiksiz ve görüntüyle aynı anda; ses kaydı izni gerekmez.
2. Pencereler kapandıktan sonra kayıt başlar. İlk hamle 400 ms sonra
   oynanır. Sonraki hamleler seçtiğin hızda ilerler. Düellolar açıksa
   taş alma sahnesinin bitmesi beklenir. Son konum 2 saniye kalır.
3. Video kendiliğinden durur ve kaydedilir: Android'de **Filmler/Chess
   Library** (galeride görünür), Linux'ta **Videolar/Chess Library**.

Kayıt sürerken ekran dokunuşlara kapalıdır; yanlışlıkla bir dokunuş
izlemeyi bozmaz. Erken bitirmek için Android'de kayıt bildirimindeki
**Durdur**'a bas ya da uygulamadan çık; o ana kadarki kısım kaydedilir.
Android 13 ve sonrasında bu bildirim yalnızca uygulamanın bildirimlerine
izin verilmişse görünür. Uygulama izni **ilk kayıttan önce bir kez** sorar;
reddedersen bir daha sormaz, sonradan telefonun Ayarlar → Uygulamalar →
Chess Library → Bildirimler bölümünden açabilirsin. İzin kapalıyken erken
bitirmenin yolu uygulamadan çıkmaktır.
Android'de tüm ekran kaydedilir (telefonun kendi kaydedicisindeki gibi);
bildirimler görünmesin istersen kayıttan önce Rahatsız Etmeyin'i aç.
Kayıt sürerken uygulama tam ekrandır: telefonun üstteki durum çubuğu (saat,
pil) ve alttaki gezinme çubuğu gizlenir, videoya girmez; kayıt bitince
geri gelir. Bir uygulama ilk kez tam ekrana geçtiğinde Android bir kereye
mahsus bir tam ekran uyarısı gösterir (yukarıdan kaydırarak çıkılabileceğini
söyler), o da o videoya girer; uyarı onaylanınca bir daha çıkmaz.
Uygulamanın üst çubuğu (geri, tahtayı çevir, motor, ⋮) ve listeden açılan
oyunda "Oyun 3 / 12" satırıyla okları da kayıt sürerken gizlenir; açılışın
adı tahtanın üstündeki satıra geçer.
Video kapatılırken bir sorun çıkarsa uygulama artık kapanmaz: kaydedilen
kısım saklanır ve mesaj videonun sonunun eksik olabileceğini söyler.
Linux'ta yalnızca uygulamanın penceresi kaydedilir, ses bilgisayarın genel
çıkışından alınır (kayıt sırasında başka yerde çalan ses de girer); X11
oturumu ve GStreamer gerekir, eksikse ne gerektiği söylenir. Paylaşımda
sonuç baştan belli olmasın diye Ayarlar → **Sonucu oyunun sonunda
göster**.

**Motor okları** — Analiz açıkken motorun önerisi ok olarak çizilir.
Tahtanın kendi vurgu rengini kullanır ama senin çizdiğin oktan daha ince
ve daha sönüktür: seninki kasıtlı bir not, motorunki her hamlede değişen
bir öneridir. Oklar Ayarlar'dan kapatılabilir.

**Tahta başındayken ekran kapanmaz**, düşünürken sönmesin diye. Hamle
yapılmadan yarım saat geçerse ve oyun bittiğinde bırakılır.

Menüden ayrıca: **tahtayı görsel olarak kaydetme**, PGN kopyalama, FEN
kopyalama/yapıştırma, listeye kaydetme, tahtayı çevirme ve **pes etme**.

**Sesler** — Hamle türüne göre farklı ses çalar (kendi hamlen, rakibin
hamlesi, alma, rok, terfi, şah). Kural dışı hamle uyarısı yalnızca **şah
altındayken** duyulur; oradaki anlamı "bu hamle şahı kurtarmıyor"dur.
Şah yokken geçersiz bir kareye tıklamak sessizdir.

---

## Bulmacalar

Uygulama hazır bulmaca ile gelmez; listeleri kendin oluşturursun.

**Liste oluşturma** — Sağ üstteki **+** ile yeni bir liste açarsın. Adı
verirken listeyi **oyun sonu listesi** olarak da işaretleyebilirsin; bu
işaret sonuç filtrelerini açar (aşağıda). Sonradan da liste menüsünden
değiştirilebilir. Listeyi üç yolla doldurabilirsin:

1. **Tek tek ekleme** — Menüden "Bulmaca ekle", pozisyonu tahtada kurarsın.
2. **FEN listesi yapıştırma** — Menüden "FEN listesi yapıştır", her satıra
   bir FEN.
3. **Metin dosyasından alma** — Menüden "Metin dosyasından al" ve bir `.txt`
   seçersin.

**Dosya biçimi** — Her satırda bir FEN. Şu üç yazım da tanınır:

```
7k/8/5K2/8/8/8/8/6Q1 w - - 0 1
12	7k/8/5K2/8/8/8/8/6Q1 w - - 0 1
7k/8/5K2/8/8/8/8/6Q1 w - - 0 1|mat-1,az-tas|g1g7|12
```

Yani yalnızca FEN, ya da `numara<sekme>FEN`, ya da
`FEN|etiketler|çözüm|numara`. `#` ile başlayan satırlar ve boş satırlar
atlanır. Kurallara uymayan pozisyonlar sessizce elenir. Binlerce satırlık
dosyalarda ilerleme çubuğu görünür.

**Dosyaya verme** — Menüden "Metin dosyası olarak ver". Liste
`FEN|etiketler|çözüm|sıra` biçiminde yazılır ve aynı uygulamaya olduğu gibi
geri alınabilir. Yedeklemek ya da başka bir cihaza taşımak için kullan.

**Çözerken** — Kazandıran hamleyi tahtada oynarsın. Çözüm anahtarı olan
bulmacalarda kayıtlı varyant kullanılır; olmayanlarda doğruluğu motor
ölçer: hamlen en iyi hamleye göre değerlendirmeyi belirgin biçimde
düşürmüyorsa doğru sayılır, böylece eşdeğer iyi hamleler de kabul edilir.
Doğru hamleden sonra rakibin cevabını motor oynar.

İpucu alabilir, çözümü izleyebilir, baştan başlayabilir, favorilere
ekleyebilir, çözüldü olarak işaretleyebilir ve not düşebilirsin.

- **İpucu**, tahtadaki konumda oynanması gereken hamleyi okla gösterir;
  bulmacanın her hamlesinde ve ayarlardaki motor okları kapalı olsa da.
- **Çözüm**, bulmaca sürüyorsa kaldığın yerden sonrasını oynar; bittiyse
  (çözüldü ya da gösterildi) çözümün tamamını baştan oynar: önce
  bulmacanın başlangıç konumu bir adım boyunca görünür.
- Hamle listesinde bir hamleye dokununca o konuma bakarsın; son hamleye
  dokununca kaldığın yere dönersin.
- Motor bir hamleyi yargılayamazsa (cevap vermediyse) hamle oynanmaz ve
  bu söylenir; doğru ya da yanlış sayılmaz.
- Doğru/yanlış kartı birkaç saniye sonra solarak kaybolur; bulmaca
  bitince çıkan bayraklı kart ise kalır.

**Numaralar** — Her bulmacanın numarası **listedeki asıl sırasıdır**
(kaynak dosyada numara verilmişse o kullanılır). Süzgeç açıkken de,
sıralama ters çevrilmişken de aynı numara görünür; satırda, bulmaca
başlığında ve üstteki bilgi satırında hep aynı sayıyı okursun.

**Sıralama** — Liste baştan sona gelir; kitaptaki sıra neyse o. Başlık
çubuğundaki okla ters çevirip en son eklediklerini üste alabilirsin.
Süzgeci değiştirdiğinde sıralama baştan sonaya döner: ters sıralama
çoğunlukla tek bir bakış için açılıyor, filtre değişince o iş bitmiş
oluyor.

**Arama ve filtreler** — Tümü / çözülmemiş / çözülen / favoriler.
Liste oyun sonu listesi olarak işaretliyse ayrıca **beyaz
kazanır / beraberlik / siyah kazanır** filtreleri görünür; bir bulmacanın
sonucu satır menüsünden işaretlenir ya da alınan dosyada etiket olarak
verilir (`beyaz-kazanir`, `beraberlik`, `siyah-kazanir`; İngilizce yazımı
da tanınır). İki grup birlikte kullanılır: örneğin **çözülmemiş** ve
**beyaz kazanır** aynı anda seçilebilir. Seçili sonuca yeniden dokununca
sonuç filtresi kalkar.

Arama kutusu sıra numarası (`#128`), etiketler, ad, not ve FEN üzerinde
çalışır; Türkçe harflere duyarsızdır.

**Aralık işaretleme** — Menüdeki "Aralığı işaretle" ile iki numara arası
bulmacayı tek seferde çözüldü ya da çözülmedi yaparsın. Numaralar
filtreden bağımsızdır: ekranda gördüğün numarayı yazarsın.

**Bugün çözülen** — Gece yarısından beri kaç bulmaca çözdüğün, bulmaca
listeleri ekranındaki liste kartlarında görünür. Ayarlardan
kapatılabilir.

Menüden **tahtayı PNG olarak kaydedebilirsin**; dosya
`board-<liste adı>-<numara>.png` olarak kaydedilir. Her bulmaca yeniden
adlandırılabilir, pozisyonu düzenlenebilir, notu silinebilir ya da
tamamen kaldırılabilir.

---

## Açılışlar

Liste boş başlar; çalışmak istediğin varyantları kendin eklersin.

**Varyant ekleme** — Aile adı (ör. "İspanyol Açılışı"), varyant adı (ör.
"Breyer Varyantı") ve hamleler (SAN ya da PGN olarak yapıştırılabilir).
Her hamle kurallara göre doğrulanır; geçersiz bir hamlede durulur ve
kaç varyantın orada kesildiği söylenir. Eklediklerin aileye göre
gruplanır: aynı aile adını yazarak bir ailenin altına istediğin kadar
varyant koyabilirsin. Aile kutusu yazarken var olan başlıkları önerir
("isp" yazınca "İspanyol Açılışı"); öneriyi seçmek, "Ispanyol" ile
"İspanyol" gibi yazım farkıyla ikinci bir başlık açılmasını önler. Varyant
adını boş bırakırsan o ailede sıradaki numarayı alır.

Hamle kutusuna **alt alta birden çok varyant** yazabilirsin: her biri
yeni bir satırda, 1. hamleden başlayarak. Bir satıra ayrı ad vermek için
başına ad ve `|` koy (`Breyer | 1. e4 e5 …`); adı olmayan satırlar
formdaki adı sıra numarasıyla alır. Satırlara bölünmüş uzun bir PGN
(`12. Re1 …` ile başlayan satır) tek oyun olarak kalır.

**Başlık menüsü** — Her başlığın yanındaki ⋮ menüsünde:
- **Varyant ekle**: form o başlık yazılı açılır; bir ya da alt alta
  birden çok varyant eklersin.
- **Siyah tarafından çalış** (işaret): o başlığın varyantları siyahın
  gözünden açılır; alıştırmada siyahı sen oynarsın ve "analiz tahtasında
  aç" da siyahın gözünden açar. İşaretli başlığın kartında **Siyah**
  yazar. Varsayılan beyaz tarafı.
- **Tümü öğrenildi** / **Tümü öğrenilmedi**: başlığın bütün
  varyantlarını tek seferde işaretler. Arama ya da "yalnızca favoriler"
  açık olsa da başlığın tamamına uygulanır; kaç varyantın etkileneceği
  sorulur.
- **Varyantları sırala** ve **En üste taşı** (aşağıda, "Sıralama").
- **Başlığı yeniden adlandır**: altındaki bütün varyantlar yeni ada
  taşınır; ilerleme ve notlar kalır. Yeni ad var olan bir başlıksa önce
  birleştirme sorulur.
- **Başlığı sil** (aşağıda).

**Sıralama** — Başlıkların sırası üst menüdeki **Başlıkları sırala**
ekranından, bir başlığın içindeki varyantların sırası o başlığın
menüsündeki **Varyantları sırala** ekranından değiştirilir: satırı
soldaki tutamaçtan sürükle, sağdaki düğme en üste taşır. Binlerce
başlıkta sürüklemek yerine başlığı aramayla bulup menüsünden **En üste
taşı** da diyebilirsin. Her değişiklik hemen kaydedilir; sıra metin
dosyasında ve yedekte de korunur.

**Varyant menüsü** — Her varyant satırının sonundaki ⋮ menüsünde
**Favorilere ekle** / **Favoriden çıkar** ve **Öğrendim işaretle** /
**Öğrenilmedi işaretle** var: varyanta girmeden işaretlersin.

**Düzenleme** — Eklediğin bir varyantın adını, ailesini ve hamlelerini
satır menüsünden değiştirebilir, notunu silebilir ya da varyantı
kaldırabilirsin.

**Başlığı silme** — Bir açılış başlığının yanındaki menüden o başlığın
altındaki bütün varyantlar tek seferde silinir; kaç varyant gideceği
sorulur. Bir dosyadan yüzlerce varyant aldıysan tek tek silmek iş
görmüyor. Silinen varyantların ilerlemesi ve notu da temizlenir.

**Gizleme** — Başlık menüsündeki **gizli açılışlar** ekranından, şu an
çalışmadığın başlıklar listeden kaldırılır; ana ekranda yalnızca
çalıştıkların kalır, gizlenenler silinmez. Satırın sonundaki göz o
başlığı tek başına gizler. Kutucuklar seçim içindir: birkaç başlık
seçip **seçilenler hariç hepsini gizle** dersen geriye yalnızca onlar
kalır, **seçilenler hariç hepsini göster** ise tersini yapar. Hiçbir şey
seçili değilken aynı iki komut *hepsini gizle* ve *hepsini göster* olur.
Gizlilik aile adına bağlıdır, açılış kimliğine değil; dosyayı yeniden
alsan da yerinde kalır.

**Hepsini silme** — Başlık menüsündeki **tüm açılışları sil**, varyantlarla
birlikte ilerlemeni ve notlarını da siler. Geri alınamaz, kaç varyantın
gideceği sorulur.

**Tüm verileri sıfırla** — Ayarlar → Yedekleme altında, kırmızı yazılı.
Listeler, bulmacalar, açılışlar, ilerleme ve ayarların hepsini siler ve
onay ister; geri alınamaz. Android uygulamayı kaldırıp yeniden kurunca
eski veriyi Drive'dan geri getirdiği için sıfırdan başlamanın yolu bu.

**Metin dosyası** — Açılış listesi başlık menüsünden dosyaya verilir ve
dosyadan alınır. Aynı dosya ikinci kez alındığında listede zaten bulunan
hamle dizileri atlanır, hiçbir şey ikiye katlanmaz; kaç tanesinin
atlandığı da söylenir. Farklı hamle sırasıyla aynı pozisyona varan iki
hat ayrı varyant sayılır. Biçim satır başına bir varyanttır:

```
C95|İspanyol Açılışı|Breyer Varyantı|1. e4 e5 2. Nf3 Nc6 3. Bb5 a6
İspanyol Açılışı|Breyer Varyantı|1. e4 e5 2. Nf3 Nc6 3. Bb5 a6
```

Yani `ECO|aile|varyant|hamleler` ya da ECO'suz üç alan.

**İzle** — Varyantı adım adım ya da otomatik oynatarak izlersin. Geri
alırken hamle yeniden oynatılmaz; yalnızca bir hamle ileri gidince
canlanır. Otomatik oynatmanın hızı gezinme satırının sağındaki hız
düğmesinden (izlerken de hemen geçerli) ya da Ayarlar → **İzleme
hızı**'ndan seçilir; ikisi aynı ayar. Varyantın sonunda oynat tuşu
**Baştan izle** olur. Elle ileri geri gitmek ya da bir hamleye dokunmak
izlemeyi durdurur. İzlerken motor durur ve düğmesi kilitlenir; izleme
bitince ya da durunca, önceden açıksa kendiliğinden geri açılır (Ayarlar →
Motor → **İzleme bitince motoru geri aç** ile kapatılabilir).

**Alıştırma** — Hamleleri sen oynarsın, yanlışta uyarı alırsın. Hatasız iki
tamamlamada varyant "öğrenildi" sayılır. **Baştan** varyantı yeniden
kurar; siyahı çalışıyorsan beyazın ilk hamlesini tahta oynar.

**Önceki / sonraki varyant** — Tahtanın üstündeki başlık satırının
sağındaki ↑ ↓ oklar, listede bir üstteki ve bir alttaki varyanta
geçirir. Kartın son varyantından sonra sıradaki kartın ilk varyantı
gelir; listenin sonunda durur. Sıra listede gördüğün sıradır: gizli
başlıklar yoktur, arama ya da "yalnızca favoriler" açıksa onun içinde
gezilir. İzle ya da alıştırma kipi ve açık motor yeni varyanta taşınır;
başlık siyah tarafından çalışılıyorsa tahta ona göre döner. Varyantın
sonuna gelince gezinme satırındaki "sona git" düğmesi (alıştırmada
"Göster") **Sonraki varyant** olur.

Varyantın adı üst çubukta yazmaz (telefonda sığmıyordu); çubuğun
altındaki satırda başlık küçük, varyantın adı altında tam yazar. Ekran son
kullandığın kipte açılır: alıştırma yapıyorsan sonraki varyant da
alıştırmada açılır.

Her varyantta not, favori, "bu konumdan motora karşı oyna" ve "analiz
tahtasında aç" seçenekleri vardır. Üstteki grafik simgesi **motoru**
açar: tahtanın altında skor ve ana varyant, ayar açıksa en iyi hamle oku
(oyun ekranındakiyle aynı).

---

## Listelerim

Oyunlarını klasörler hâlinde saklarsın: yeniden adlandırma, listeler arası
taşıma, silme.

- **PGN dosyası içe aktar** ile bir listeye toplu oyun eklersin.
- **Listeyi PGN dosyası olarak ver** ile listenin tamamını dışarı alırsın.
- **Listeleri sırala** (üstteki ⇅ düğmesi): liste kartlarının sırası.
  Satırı soldaki tutamaçtan sürükle, sağdaki düğme en üste taşır; kartın
  ⋮ menüsünde de **En üste taşı** var. Listelerin içindeki oyunların
  sırası (ve numaraları) değişmez.
- **Oyuncunun gözünden oku** (liste kartının ⋮ menüsünde ya da listenin
  içindeki menüde): bir oyuncu adı yazarsın ("fischer"); listenin o
  oyuncunun oynadığı bütün oyunlarında tahta onun tarafından açılır,
  yani onun olduğu taraf aşağıdadır. Ad süzgeçteki gibi gevşek eşleşir.
  Oyuncu bir oyunda yoksa (ya da ad iki tarafa da uyuyorsa) listenin
  kendi yönü geçerlidir. Kartta adı yazar; aynı pencereden kaldırılır.
- **Siyah tarafından oku** (liste kartının ⋮ menüsünde ya da listenin
  içindeki menüde, işaret): o listenin oyunları tahta siyahın gözünden
  açılır — açılışlardaki "Siyah tarafından çalış" gibi. İşaretli listenin
  kartında **Siyah** yazar. Varsayılan beyaz tarafı; oyun ekranında tahta
  yine istediğin zaman çevrilir.
- Listedeki oyunlar numaralandırılır; arama numara (`#42`), oyun adı,
  oyuncu, sonuç ve not üzerinde çalışır.
- **Okundu işareti**: tek tek, tümü birden ya da **numara aralığı vererek**
  işaretleme; "okunmamış / okunan" filtresi. Okunan sayısı listeye girmeden
  kartta görünür. **Tümünü okundu / okunmadı işaretle** önce sorar (kaç
  oyunun işaretinin değişeceğini yazar): önceki işaretler geri getirilemez.
- **Favoriler**: satırdaki yıldızla işaretlenir, kendi filtresi vardır.
- Okundu işareti ve favori yıldızı **oyunun içinde de** var: listeden
  açılan oyunda "Oyun 3 / 12" satırında, okların solunda. Oyunu bitirince
  işaretlemek için listeye dönmek gerekmez.
- **Oyun filtrele** — başlık menüsünden. Beyaz oyuncu, siyah oyuncu ya da
  ikisi; biri boş bırakılabilir. **Renk fark etmesin** işaretlenirse tek
  ad o oyuncunun bütün oyunlarını, iki ad da o iki kişinin birbirine
  karşı oynadığı oyunları getirir. Yıl alanı PGN tarihine bakar. Sonuç
  beyaz kazanır, beraberlik, siyah kazanır ya da adı yazılan oyuncunun
  iki renkle de kazandığı oyunlar olabilir. Adlar gevşek eşleşir:
  büyük-küçük harf, Türkçe harfler ve kelime sırası fark etmez, adın
  bir parçası yeter ("carl" ile "Magnus Carlsen" bulunur). Açıkken
  üstteki şerit neyin filtrelendiğini ve kaç oyun kaldığını yazar.
  Her liste bu filtreleri, okundu veya favori seçimini ve numara aralığını
  sen temizleyene kadar saklar. Uygulamayı kapatıp açsan da korunurlar.
  Arama kutusundaki metin ve sıralama geçicidir.
- **Sıralama** başlıktaki okla tersine çevrilir; filtre değişince
  varsayılana döner.
- **Aralık göster**: listeyi belirli bir numara aralığına daraltır, üstteki
  şeritten kapatılır.
- **Önceki / sonraki oyun**: listeden açılan oyunda tahtanın üstünde
  (geniş pencerede sağ sütunun başında) "Oyun 3 / 12" ve ↑ ↓ oklar
  durur. Sıra listede gördüğün sıradır: arama, süzgeç, aralık ve ters
  sıralama geçerli; oyunu açtığın andaki hâliyle sabittir (okundu
  işaretleyince kaymaz). Liste bitince durur, sonraki listeye geçmez.
  Tahtanın yönü ve açık motor yeni oyuna taşınır. Yazıdaki numara oyunun
  **listedeki numarasıdır**: süzgeç ya da ters sıra açıkken de "Oyun 62 /
  211" yazar. Oyunun son hamlesinde gezinme satırındaki "sona git" düğmesi
  **Sonraki oyun** olur.
- **Devam et**: listenin sağ altındaki düğme, görünen sıradaki ilk
  okunmamış oyunu açar (hepsi okunmuşsa ilk oyunu).
- Listeden ya da PGN'den açılan oyunun adı üst çubukta yazmaz: telefonda
  hiç sığmıyordu, iki oyuncunun tam adı zaten tahtanın yanında yazıyor.
- **İzle**: oyun ekranındaki oynat tuşu hamleleri izleme hızıyla oynatır
  (gezinme satırındaki hız düğmesi ya da Ayarlar → **İzleme hızı**);
  sonda **Baştan izle** olur. Elle gezinmek, bir hamleye dokunmak ya da
  tahtada hamle denemek izlemeyi durdurur. İzlerken motor durur, izleme
  bitince önceden açıksa geri açılır.
- Kartta oyuncuların adı tamamıyla, PGN'de yazdığı gibi görünür.
  Punto ekran genişliğine göre: küçük telefonda daha küçük. Dikey
  telefonda soldaki iki düğme sıkışık durur, adlara daha çok yer kalır.
  Oyun ekranında da ad önce yerleşir, alınan taşlar kalan yere sığar:
  ad sığmazsa önce punto küçülür, üç nokta yalnızca en son çare. Beyaz üstte, siyah altta; beyazın kaç hamle yaptığı yazar;
  PGN'de tarih varsa o da yazılır (tam tarih yoksa yalnızca yıl, yıl
  da yoksa hiçbir şey).
- Satır menüsündeki **oyun bilgileri** PGN başlıklarını gösterir: turnuva,
  yer, tur, ECO, derece.
- Oyunlara not düşebilir, notu sonradan silebilirsin.

## Yedekleme ve cihaz değiştirme

**Ayarlar → Veri → Tüm veriyi yedekle** uygulamanın sakladığı her şeyi tek
bir `.json` dosyasına yazar: oyun listeleri ve içindeki oyunlar (okundu,
favori, not), bulmaca listeleri ve ilerlemen (çözüldü, favori, deneme
sayısı, çözüm tarihi), eklediğin açılışlar ve açılış ilerlemen, bütün
ayarlar.

Dosya düz metindir ve platforma özgü hiçbir şey içermez; telefonda
alınan yedek bilgisayarda, bilgisayarda alınan yedek telefonda olduğu
gibi açılır.

**Ayarlar → Veri → Yedekten geri yükle** ile dosyayı seçersin. Önce
dosyanın içindekiler özetlenir (kaç liste, kaç oyun, kaç bulmaca, kaç
açılış) — yanlış dosyayı seçtiysen veri silinmeden fark edersin. Sonra
iki seçenek sunulur:

- **Birleştir** — Yedektekiler var olanın üstüne eklenir. Aynı oyun
  listesi ya da bulmaca listesi iki tarafta da varsa yedekteki
  **bütünüyle** geçerli olur: yedekten sonra o listeye eklenen oyunlar
  kaybolur. Cihazın ayarlarına dokunulmaz.
- **Değiştir** — Cihazdaki veri silinir, yerine yedektekiler konur. İki
  cihazı birebir aynı yapmak içindir; ayrıca onay sorar.

Dosyanın içine bir sağlama damgası yazılır: yarım inen ya da bozulan bir
yedek yüklenmeden önce fark edilir. Yazma sırasında bir şey ters
giderse eski veri geri konur. Geri yüklemeden önce cihazdaki verinin bir
kopyası alınır: geri yükleme yarıda kesilirse (pencere kapatıldı, telefon
kapandı) bir sonraki açılışta veri geri yüklemeden önceki hâline döner ve
bu söylenir.

**Uygulama silinince verisi de gider.** Android'de veri buluta
yedeklenmez ve yeni telefona aktarılmaz, yeniden kurulunca uygulama boş
açılır. Windows'ta kaldırma sırasında kayıtlı oyunların, listelerinin ve
ayarlarının da silinip silinmeyeceği sorulur. Saklamanın yolu bu dosya:
silmeden önce yedek al.

---

## Tahta ve çalışma

- Oyun ekranının üstündeki **2B / 3B** düğmesi görünümü değiştirir.
  **Sinematik 3B tahta** açıkken piyadeler yürür, süvariler at sürer.
  **3B tahta galerisi** ile 44 zeminden birini 2B seçimini değiştirmeden
  kullanabilirsin. **Mevcut tahta** seçimi 2B zemini izler.
  **Kare adlarını göster** ayarı 2B ve 3B tahtalarda geçerlidir.
  **Sade** düzende harfler daima altta, rakamlar sağdadır. Siyah tarafından
  bakınca altta soldan sağa h–a, sağda yukarıdan aşağıya 1–8 okunur.
  **Gerçek tahta** dört kenarı kullanır. Üst ve sağ kenar karşı oyuncuya dönüktür.
- Oyun, açılış veya bulmaca menüsünden **Tam ekran tahta** seçeneğini aç.
  3B görünümde **Kamera açısı** düğmesiyle Dik, Normal ve Sinematik arasında
  geçiş yapabilirsin. Geri tuşu aynı konumu koruyarak tam ekrandan çıkar.
  Dokunmatik ekranda sürüklediğin taş parmağının üstünde görünür.
  Ayarlarda seçilen kare ve sürükleme hedefi için vurguları ayrı ayrı açabilirsin.
- **Canlı ordu** altında Kale Muhafızları, Fil Birliği, Ejderha Diyarı,
  Modern Ordu veya Minyatürler seçilebilir. İlk dört sette Blender modellerinin
  önceden çizilmiş kareleri kullanılır. Fil Birliği’nde fil binicisi,
  Ejderha Diyarı’nda elf okçu, Modern Ordu’da keşif dronu filin yerini alır.
  Hamle kuralları değişmez.
  Klasik 3B taşlara dönmek için ayarlarda **Canlı ordu** seçeneğini kapat.
  **Taş alma düelloları** her taş için farklı bir sahne gösterir. Bu seçeneği
  kapatırsan yürüyüşler devam eder. Hamle animasyonlarını kapatırsan ikisi
  de durur. Açılış, bulmaca ve ekran kaydı aynı ayarları kullanır.
- **Oyna → Serbest tahta → ⋮ → Körleme satranç** yoluyla taşları gizleyip
  iki tarafı da oynayabilirsin. Konumu kontrol etmek için göz düğmesini
  basılı tut. Motora karşı oynarken de aynı menüden taşları gizleyebilirsin.
- Analiz tahtasında, kayıtlı oyunda veya açılış çalışmasında motor satırına
  dokun. Seçtiğin hamleye kadar ilerle veya **Tümünü oyna** ile varyantı
  dene. Asıl oyun ve alıştırma değişmez.
- İki ad da varsa oyun menüsündeki **Oyuncu adlarını kopyala** komutu
  “Robert James Fischer - Boris Spassky” biçiminde bir başlık hazırlar.
- Bulmacada FEN kopyalama ve analiz o anda gösterilen konumu kullanır.
  Geçmişteki bir hamleyi seçtiğinde de bu geçerlidir.

## Ayarlar

- **Tema** ile açık, koyu, sistem veya sekiz ara tondan birini seç.
  Ara tonlar zemin, kart ve yazı renklerini birlikte değiştirir.
- **Renk ve simge** için 20 seçenek vardır. Vurgu rengini ve logoyu
  temadan bağımsız seçebilirsin. **Android'de
  uygulamanın simgesi de değişir**: simge değişirken uygulama bir kez
  kendiliğinden kapanıp yeniden açılır (Android, eski simgeyle açılmış
  uygulamayı kapatıyor), ana ekrandaki simgenin yenilenmesi birkaç saniye
  sürebilir ve ana ekrana elle konmuş kısayol yerinden kalkabilir (uygulama
  çekmecesinden yeniden eklenir). Linux'ta ve Windows'ta yalnızca renkler
  değişir, simge aynı kalır.
- **Dil** — sistem, Türkçe, İngilizce.
- **Tahta görünümü** için 44 seçenek vardır.
  - **24 düz renk** doğrudan çizilir. Yeni seçenekler arasında Tutulma,
    Fiyort, Malakit ve Safran bulunur.
  - **3 ahşap** (koyu ahşap, ceviz, meşe) — bu proje için üretildi.
  - **17 doku**: dört ahşap, iki akçaağaç, mermer, mavi mermer, taş,
    metal, deri, kanvas, zeytin, yeşil plastik, pembe piramit, mor
    çizgi ve horsey.
- **Taş takımı** — 16 seçenek: Cburnett (varsayılan), Chessnut, RhosGFX,
  Fantasy, Spatial, Celtic, Kiwen Suwi, Firi, Totoy, Papercut, Merida,
  Mono, Letter, Pirouetti, Pixel, MPChess.
- **Kare adlarını göster** harf ve rakamları tahtaya uygun renklerle
  çizer. Düşük kontrastlı tahtalarda yazı kenarları belirginleştirilir.
- Yasal hamle göstergeleri, son hamle vurgusu, hamle animasyonu,
  motor okları.
- **Bugün çözülen sayısı** — bulmaca listesi kartlarında günlük sayacı
  gösterir.
- **Sonucu oyunun sonunda göster** — kayıtlı oyunlarda sonuç kartı son
  hamleye gelince görünür; ekran kaydıyla paylaşılan oyunda sonuç baştan
  belli olmaz. Kartın yeri hep ayrılı, çıkınca tahta kaymaz. Varsayılan
  açık.
- **Motor** — **İzleme bitince motoru geri aç**: izlemeden önce açık olan
  motor izleme durunca ya da bitince yeniden açılır. **Deneme hamlesinde
  motoru aç**: kayıtlı bir oyunda tahtada hamle denenince motor
  kendiliğinden açılır. İkisi de varsayılan açık.
- **İzleme hızı** — "İzle"nin hızı, açılışlar ve oyun listeleri için
  ayrı ayrı: Çok yavaş (hamle başına 2,5 sn), Yavaş (1,5 sn), Normal
  (0,9 sn, varsayılan), Hızlı (0,7 sn), Çok hızlı (0,5 sn). Ekranların
  içindeki hız düğmesi de aynı ayarı değiştirir.
- **Onay pencereleri** — kapatılınca kaydedilmemiş hamlelerle oyundan
  çıkarken, pencereyi kapatırken, pes ederken ya da oyunu yeniden
  başlatırken sorulmaz. Kayıtlı veriyi silen işlemler (liste, bulmaca
  listesi, ilerleme, bütün veriler) her zaman sorar.
- **Hamle sesleri** ve **titreşim** — titreşim yalnızca telefonda
  bulunur; sesler kapatılınca titreşim de kapanır ve ses yeniden
  açılana kadar açılamaz.
- **Veri** — yedek alma ve geri yükleme (yukarıya bakın).

Seçtiğin tahta ve taş takımı yalnızca oyun tahtasında değil, bulmaca ve
oyun listelerindeki küçük önizlemelerde de kullanılır.

---

## Kurulum

**Android** — APK dosyasını telefona kopyalayıp açın. Bilinmeyen
kaynaklardan kuruluma izin vermeniz gerekebilir.

**Windows** — `Chess Library <sürüm> Kurulum.exe` dosyasını çalıştırın.
Yönetici hakkı istemez, kendi kullanıcı klasörünüze kurar; Başlat
menüsüne kısayol koyar ve Denetim Masası'ndan kaldırılabilir.

Kurulum istemiyorsanız taşınabilir sürümü de kullanabilirsiniz: verilen
klasörün **tamamını** kopyalayıp içindeki `ChessLibrary.exe` dosyasını
çalıştırın. Yanındaki DLL'ler ve `data` klasörü olmadan uygulama açılmaz.

Verileriniz `%APPDATA%` altında, `io.github.strangertheunknown` /
`Chess Library` klasöründe durur: ayarlar `shared_preferences.json`
dosyasında, oyun listeleri, bulmacalar ve açılışlar `veri` klasöründe, her
biri kendi dosyasında. Dosyalar hiçbir zaman yerinde yeniden yazılmaz (yenisi
yanına yazılıp eskisiyle yer değiştirir); elektrik kesintisinde yarıda kalan
bir yazma önceki hâli bozmaz. 10.2.0'dan önceki sürümler bu düzeni bilmez ve
boş açılır; birine dönmek isterseniz önce yedek alıp orada geri yükleyin.

Uygulama tek pencerede çalışır: açıkken yeniden başlatırsanız açık olan
pencere öne gelir. Kaydedilmemiş hamleleri olan bir oyun açıkken pencereyi
kapatmak, geri düğmesinde olduğu gibi onay sorar.

> Windows ilk açılışta "Bilgisayarınızı korudu" uyarısı gösterebilir:
> uygulama kod imzalama sertifikasıyla imzalı değil. **Ek bilgi →
> Yine de çalıştır** ile geçebilirsiniz.

**Linux** (x86-64) — `Chess Library <sürüm> Linux.tar.gz` dosyasını
açın ve klasördeki `chess_library` dosyasını çalıştırın. Kurulum
gerekmez. Uygulama menüsünde görünsün isterseniz aynı klasörde
`./desktop-entry.sh` komutunu çalıştırın (kaldırmak için
`./desktop-entry.sh --remove`).

- GTK 3 gerekir (masaüstü dağıtımlarında hazır gelir).
- Sesleri sistemin komutu çalar: `paplay`, `pw-play` ya da `aplay`.
  Hiçbiri yoksa ses çalınmaz ve Ayarlar'da ses seçeneğinin altında bu
  yazar.
- Dosya seçme pencereleri için `zenity` ya da `kdialog` gerekir.
- Stockfish pakette gelir (yürütülebilir dosyanın yanında).
- Veriler `~/.local/share/io.github.strangertheunknown.ChessLibrary`
  altında, Windows'taki düzenle (`veri` klasörü).

Linux'ta da uygulama tek pencerede çalışır ve kaydedilmemiş hamleleri olan
bir oyun açıkken pencereyi kapatmak onay sorar. Pencere Windows'taki gibi
büyütülmüş açılır.

Arayüzün büyüklüğü sistemin yazı ölçeğini izler (Cinnamon / GNOME:
"Yazı tipi ölçeği", örneğin 1,2): kartlar, simgeler, tahta ve yazılar
birlikte o oranda büyür. Windows ekran ölçeğini (%125 gibi) kendisi
uyguluyor; Linux çoğu dağıtımda ekranı %100'de bırakıp yalnızca yazıları
büyüttüğü için uygulama bu ölçeği kendisi uygular. Oran 1 ile 2 arasında
tutulur.

---

## Lisans

Proje [AGPLv3](LICENSE) lisanslıdır: özgür yazılımdır, isteyen satabilir,
isteyen değiştirebilir; ancak uygulamayı alan herkes kaynak koduna da
erişebilmeli ve değiştirilmiş sürümler aynı lisansla dağıtılmalıdır.
Nedeni ve ayrıntısı [COPYRIGHT.md](COPYRIGHT.md) dosyasındadır.

Taş takımları dışarıdan alınmıştır; çizenleri ve lisansları için
[ASSETS.md](ASSETS.md) dosyasına bakın.

---

Kaynaktan derlemek için [BUILD.md](BUILD.md), ses ve görsellerin nasıl
üretildiği için [ASSETS.md](ASSETS.md) dosyalarına bakın.

Son kullanım kılavuzu (PDF, Türkçe ve İngilizce) 10.2.0 sürümüyle
yayımlandı; uygulama tamamlanınca yenilenecek.
