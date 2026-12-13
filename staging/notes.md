# Chess Library 10.15.0

Oyun ekranındaki **2B / 3B** düğmesiyle aynı konumu iki farklı görünümde inceleyebilirsiniz. Mevcut 2B tahta ve taş seçiminiz korunur.

## Sinematik tahta

- **Kale Muhafızları, Fil Birliği, Ejderha Diyarı, Modern Ordu** ve **Minyatürler** arasından seçim yapın. 3B galerideki 44 zeminden birini 2B tahtayı değiştirmeden kullanabilirsiniz.
- Taşlar yürür, atlılar ilerler. Daha hızlı oynamak için **Ayarlar → Görünüm → Taş alma düelloları** seçeneğini kapatın. Normal hamle animasyonları devam eder.
- Oyun, açılış ve bulmaca menülerinde **Tam ekran tahta** seçeneği var. Kamera açısını **Dik**, **Normal** veya **Sinematik** olarak ayarlayabilirsiniz.
- **Sade** düzende beyazdan da siyahtan da bakarken harfler altta, rakamlar sağda kalır. **Gerçek tahta** düzeninde dört kenarda da koordinatlar var. Karşı oyuncunun yazıları ona dönük.
- Dokunmatik ekranda sürüklediğiniz taş parmağınızın üzerinde görünür. Son hamle, seçilen kare ve sürükleme hedefi ayrı ayrı vurgulanabilir.

## Çalışma ve kayıt

- **Körleme satranç** ile taşları gizleyin. Konumu görmek için göz düğmesini basılı tutun.
- Motorun önerdiği varyantı deneme hattında seçtiğiniz hamleye kadar veya sonuna kadar oynatın. Kayıtlı oyun değişmez.
- Bulmacalarda FEN kopyalama ve analiz tahtası ekranda görünen konumu kullanır.
- **Oyuncu adlarını kopyala** komutu video başlığını “Ad Soyad - Ad Soyad” biçiminde hazırlar. Ekran kaydında ilk hamleden önceki bekleme kısaltıldı. Kayıt Android ve Linux’ta kullanılabilir.
- Sekiz ara tema eklendi. Renk ve simge seçeneklerinin sayısı 20’ye çıktı. Koyu temada alınan siyah taşların görünürlüğü, bazı tahtaların koordinat renkleri ve izleme hızı seçimi düzeltildi.

## Kurulum

- **Android** — APK dosyasını indirip mevcut sürümün üzerine kurun. Bu paket arm64, arm32 ve x86_64 içerir.
- **Windows** — Kurulum.exe dosyasını çalıştırın veya Windows.zip arşivini açıp `ChessLibrary.exe` dosyasını çalıştırın.
- **Linux x86-64** — Linux.tar.gz arşivini açıp `chess_library` dosyasını çalıştırın. Uygulama menüsüne eklemek için aynı klasörde `./desktop-entry.sh` komutunu çalıştırın.

Android paketinin imzası 10.14.0 ile karşılaştırıldı. Bu sürüm fiziksel Android cihazda denenmedi.

**Windows’ta bilinen sorun** — GitHub’daki denemede pencere kapandıktan sonra ses bileşeni kapanırken Windows.Media.dll kaynaklı bir çökme kaydedildi (0xC0000409). Bu durum önceki sürümlerde de görüldü.
