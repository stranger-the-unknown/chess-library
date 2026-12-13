# Chess Library 10.15.1

Bu güncelleme 3B tahtadaki sesleri, taş alma animasyonlarını ve uygulama açılırken seçili taş setinin yüklenmesini düzeltiyor.

## Sesler ve ekran kaydı

- 3B hamleler için 32 ses efekti paketlere eklendi. Taşın türüne ve seçtiğiniz orduya göre farklı sesler duyabilirsiniz.
- Bütün piyonların, Kale Muhafızları ve Ejderha Diyarı’ndaki fillerin yürüyüş sesleri yumuşatıldı. Piyonlar bir veya iki kare ilerlediğinde adım süresi aynı kalıyor.
- Taş alarak şah çektiğinizde vuruşun ardından şah uyarısı duyulur. Bu kural açarak şah ve geçerken alma için de geçerlidir. Düelloları kapattığınızda aynı uyarı hamle anında çalar.
- Android’de hızlı hamle geçişlerinde önceki 3B efekt yeni ses başladığında durur. MP4 kaydı da aynı zamanlamayı kullanır.
- Linux’ta güncellenen sesler önceki dosyayla aynı boyutta olsa da yenilenir.

## Tahta

- Geçerken almada alınan piyon düelloya kadar kendi karesinde kalır.
- Uygulama açıldığında seçili 3B ordu önceden yüklenir. Yükleme sırasında Minyatürler’in kısa süreli görünmesi giderildi.

## Kurulum

- **Android** — `Chess.Library.10.15.1.Android.apk` dosyasını mevcut Chess Library uygulamasının üzerine kurabilirsiniz. APK, arm64, arm32 ve x86_64 desteği içerir. Chess 3D Test paketleri ayrı uygulamalardır.
- **Windows** — `Chess.Library.10.15.1.Kurulum.exe` ile kurun veya taşınabilir Windows arşivini açıp `ChessLibrary.exe` dosyasını çalıştırın.
- **Linux x86-64** — Linux arşivini açıp `chess_library` dosyasını çalıştırın. Uygulama menüsüne eklemek için aynı klasörde `./desktop-entry.sh` komutunu çalıştırabilirsiniz.

Android paketinin imzası 10.15.0 ile karşılaştırıldı. Son yayın paketi fiziksel Android cihazda denenmedi.

**Windows’ta bilinen sorun** — Windows kurulum ve açılış denemesi başarılı oldu. Kapatma denemesinde pencere kapandıktan sonra uygulama çöktü (0xC0000409). Windows olay günlüğünde `Windows.Media.dll` ve `ucrtbase.dll` hataları kaydedildi. Önceki sürümlerde de görülen bu kapanış sorunu devam ediyor.
