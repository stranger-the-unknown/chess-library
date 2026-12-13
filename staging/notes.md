# Chess Library 11

Motorun önerdiği hamleleri kendi hızınızda izleyebilir, 3B tahtada düello başlamadan önce hangi taşın nereye gideceğini görebilirsiniz.

## Motor varyantlarını deneme

- Bir hamleye kadar oynattığınızda da tüm varyantı seçtiğinizde de 2B ve 3B tahtalar seçili izleme hızını kullanır. Bir düello sürüyorsa sonraki hamle animasyonun bitmesini bekler.
- 3B’de taş alındığında yarıda kesilen varyantlar artık seçtiğiniz hamleye kadar devam eder. Motor son konumu analiz eder. Deneme hamleleri kayıtlı oyunu değiştirmez.
- Hız menüsü açıkken deneme hattı bekler. Geri aldığınızda otomatik ilerleme durur.

## 3B oyun izleme ve kayıt

- Oyun ve açılış izlerken veya kaydederken düellodan önce 0,4 saniye beklenir. Peş peşe taş alındığında ikinci ve sonraki alımlarda bu süre 0,6 saniyeye çıkar.
- Son hamle vurgusu açıksa çıkış ve hedef karelerini düellodan önce görebilirsiniz. Bu sırada taşlar yerlerinde kalır. Ses ve animasyon birlikte başlar.
- Elle oynanan hamlelere ve düelloların kapalı olduğu oyunlara ek bekleme süresi uygulanmaz.

Uygulamanın Hakkında bölümünde sürüm adı **11** olarak görünür.

## Kurulum

- **Android** için `Chess.Library.11.0.0.Android.apk` dosyasını mevcut Chess Library uygulamasının üzerine kurabilirsiniz. Paket arm64, arm32 ve x86_64 destekler. Chess 11 Test ayrı bir uygulamadır.
- **Windows** için `Chess.Library.11.0.0.Kurulum.exe` dosyasını çalıştırın veya taşınabilir Windows arşivini açıp `ChessLibrary.exe` dosyasını çalıştırın.
- **Linux x86-64** için Linux arşivini açıp `chess_library` dosyasını çalıştırın. Uygulama menüsüne eklemek için aynı klasörde `./desktop-entry.sh` komutunu çalıştırabilirsiniz.

Android paketinin imzası 10.15.1 ile karşılaştırıldı. Bu sürüm fiziksel bir Android cihazda denenmedi.

## Windows’ta bilinen sorun

Kurulum ve açılış testi başarılı oldu. Kapatma testinde pencere kapandıktan sonra uygulama çöktü (`0xC0000409`). Önceki sürümde de görülen bu hatayla ilgili olarak Windows olay günlüğünde `Windows.Media.dll` ve `ucrtbase.dll` kayıtları bulunuyor.
