# Chess Library 11.2

## Oyun listeleri filtrelerinizi hatırlıyor

Her liste oyuncu, renk, sonuç ve yıl filtrelerini, okundu veya favori seçimini ve oyun numarası aralığını ayrı ayrı saklar. Uygulamayı kapatıp açtığınızda aynı süzülmüş listeye dönersiniz.

- Oyuncu, sonuç ve yıl filtrelerini veya numara aralığını kaldırmak için ilgili şeritteki **×** düğmesine dokunun. Okundu ve favori seçimini kaldırmak için **Tümü** seçeneğini kullanın.
- Arama kutusundaki metin ve ters sıralama geçicidir. Kaydedilen filtreler tam veri yedeğine dahildir.

## 3B taşlar, sesler ve ana ekran

- Terfi penceresinde seçili takımın vezir, kale, fil ve at modelleri adlarıyla birlikte görünür. Dar ekranlarda veya büyük yazı ayarında seçenekler iki sıraya yerleşir.
- Pozisyon düzenleyicisindeki taş paleti ve alınan taşlar satırı da seçili 3B takımı kullanır.
- Dragon Realm piyon ve fil adımları dahil 11 ses efektinin netliği artırıldı. Dragon Realm kale sesi korundu.
- Ana ekrandaki **Motora karşı oyna** kartına yeni bir robot simgesi eklendi.

## Kurulum

- **Android** için `Chess.Library.11.2.0.Android.apk` dosyasını mevcut uygulamanın üzerine kurabilirsiniz. Paket arm64, arm32 ve x86_64 mimarilerini destekler. **Chess 11.2 Test** ayrı bir uygulamadır.
- **Windows** için `Chess.Library.11.2.0.Kurulum.exe` dosyasını çalıştırın veya taşınabilir Windows arşivini açıp `ChessLibrary.exe` dosyasını çalıştırın.
- **Linux x86-64** için Linux arşivini açıp `chess_library` dosyasını çalıştırın. Uygulama menüsüne eklemek için aynı klasörde `./desktop-entry.sh` komutunu çalıştırabilirsiniz.

Android paketinin imzası 11.1.0 ile karşılaştırıldı. Yayın paketi fiziksel bir Android cihazda denenmedi.

## Windows’ta bilinen kapanış sorunu

Kurulum ve açılış testleri geçti. Kapatma testinde pencere kapandıktan sonra uygulama `0xC0000409` koduyla sonlandı. Önceki sürümde de görülen bu hatada Windows olay günlüğü `Windows.Media.dll` ve `ucrtbase.dll` modüllerini gösteriyor.
