# Chess Library yol haritası

## 11.6 · Motor gücü, kitaplar ve PGN

21 Aralık 2026

- [x] Devam eden oyunda motor gücünü değiştir. Yeni oyunların varsayılanını koru.
- [x] Liste ve PGN ekranlarında ortak oyuncu, sonuç ve yıl filtreleri kullan.
  İki yıl da dahil. Tek alan yalnızca o yıla karşılık gelir.
- [x] Büyük PGN dosyalarında oyunları sırayla ayır ve eşleşmeyenlerin hamlelerini çözümleme.
  İçe aktarmada PGN başına 64 MB, veri yedeği başına 128 MB kabul et.
- [x] Tek kitapta 8 MB, 500 bölüm, toplam 20.000 yarım hamle ve hat başına
  1.000 yarım hamle destekle.
- [ ] Güncel orta sınıf ve biraz altındaki Android cihazlarda büyük arşivle
  açılış, filtreleme, kayıt ve yedekleme sırasında bellek ve süre ölç.
  Çok büyük arşivler için oyunları tek tek saklayan dizinli bir veritabanı,
  sayfalı listeleme ve kitapları ayrı dosyalarda tutma seçeneklerini değerlendir.

## 11.5 · Serbest tahta ve RG505

20 Aralık 2026 · Geliştirme dalındaki değişiklikler

- [x] 44 adet 2B tahtada harf ve rakamlar için karşı karenin rengini kullan.
  Sand, Ivory, Stone, Metal, Leather, Olive, Wood 2 ve Marble’ı Brown,
  Green, Blue ve Walnut ile iki yönde aynı ölçekte karşılaştır.
  Stone, Wood 2 ve Marble’da iki renk yakın olduğundan kontrast düşük.
  11.4’te kaldırılan gölgeler geri eklenmedi.
- [x] PGN okurken özgün oyunu koru. **Kopyayı düzenle** ile o anki konumdan
  serbest tahtaya geç. Deneme hamlelerini de kopyaya al.
- [x] Ayrı bir sabit satır açmadan hamle şeridinden varyant seç, ana hattı
  değiştir ve onayla yan hattı kaldır. Dalları liste ve PGN ile taşı.
- [x] Küçük Android ekranlarında 2B taşları yüksek çözünürlükte çizip
  küçült. Piksel takımının özgün görünümünü koru.
- [x] Android ses ayarına otomatik, dengeli ve orijinal seçeneklerini ekle.
  RG505 tanındığında otomatik mod dengeli ses kullanır. MP4 değişmez.
- [ ] Fiziksel RG505’te 2B taş kenarlarını, elle oynanan hamlelerin sesini
  ve yavaş izlemeyi karşılaştır. Fark duyulmuyorsa otomatik tanımayı
  denetlemek için doğrudan **Dengeli** seçeneğini dene.

## Video kaydı

14 Aralık 2026 tarihinde 11.1 sonrasında değerlendirmek üzere kaydedildi.
Aşağıdaki iki özellik henüz yayımlanmadı. Hedef sürüm belirlenmedi.

- [ ] **YouTube için yatay kayıt (1920 × 1080, 16:9).** Android ve Linux'ta
  kayıt menüsüne ayrı bir yatay video seçeneği ekle. Tahta, oyuncu adları,
  hamleler ve sonuç kartı farklı ekran oranlarında kesilmeden görünsün.
  Mevcut dikey Reels / Shorts ve ekran kaydı seçenekleri korunsun.
- [ ] **Önemli hamlelerden otomatik kısa video.** Uzun bir oyundaki kritik
  anları seçip kısa bir video oluştur. Aday seçim ölçütleri olarak motor
  değerlendirmesindeki büyük değişimleri, taktik fırsatları ve mat
  dizilerini dene. Her kritik hamleden önce konumu anlamaya yetecek kadar
  süre bırak. Atlanan hamlelerde geçişi ve hamle numarasını göster.
  Orijinal oyun kaydını değiştirme.

## İnteraktif kitaplarda okuma alanı

19 Aralık 2026 · 11.4 geliştirme dalında uygulandı. Android cihazda
son kullanıcı denemesi bekliyor. Kitap dosyalarının biçimi değişmedi.

- [x] Üst çubukta kesilen kitap adıyla ayrı liste simgesini tek bir
  **İçindekiler** düğmesinde birleştir. Liste simgesi, geçerli bölüm ve
  toplam bölüm sayısı (ör. **14 / 26**) ve aşağı ok görünsün. Dokununca
  kitap adıyla birlikte bölüm listesi açılsın ve seçili bölüm görünür olsun.
- [x] Tam bölüm başlığını ve varsa oyuncuları yalnızca bölüm girişinde
  göster. İlk hamleden itibaren hamle şeridinin altında doğrudan açıklama
  veya soru başlasın. Yan varyantın adını üstte bir kez göster. Dene ve
  Kitaba dön işlevlerini, okuma konumunu ve mevcut kitap biçimini koru.
- [ ] Fiziksel telefonda dikey ve yatay düzende, her tahta konumunda, Türkçe ve İngilizce
  arayüzlerle uzun adları, büyük yazıyı ve kaldığın hamleden açılışı dene.
  Tahtayı ve metni küçültme. Önizlemedeki 390 × 844 ekranda 11.b3 sonrası
  açıklama 112 mantıksal piksel yukarı taşındı ve soru bütünüyle göründü.

Karşılaştırma görseli kullanıcının Kitaplığında **Okuma-Alani.png**.
Örnek konum Siyahla Sicilya, 14. ders, Kamsky–Gelfand. İlgili dosya
`lib/screens/book_reader.dart`. Önizleme deneme amaçlıydı.
