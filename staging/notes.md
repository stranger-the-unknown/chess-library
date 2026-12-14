# Chess Library 11.1

## Reels ve Shorts için dikey kayıt

Android ve Linux’ta bir oyunu veya açılışı açıp **⋮ → Reels / Shorts** seçeneğine dokunun. Uygulama hamleleri seçtiğiniz hızda oynatır ve 1080 × 1920 piksel (9:16) MP4 dosyası kaydeder. Bilgisayarda yatay pencere kullanırken de dikey video oluşturabilirsiniz.

- Tahta, oyuncu adları ve hamle şeridi aynı kadraja sığar. Alt kısımda sosyal medya düğmeleri ve açıklama için boşluk kalır.
- Hamle şeridi yalnızca oynanan hamleleri ve ilerlemeyi gösterir. Motor varyantları ve oynatma düğmeleri kayıtta görünmez.
- **Sonucu oyunun sonunda göster** açıksa sonuç kartı son düellonun ardından belirir ve tahta yer değiştirmez.
- **Ekran kaydı al** seçeneği ekranın veya pencerenin en boy oranını korur. Dikey kayıt için Android’de 1080 × 1920 H.264 kodlama desteği, Linux’ta X11 ve GStreamer’ın `videocrop` bileşeni gerekir.

## Tahta, animasyonlar ve sesler

- Bulmaca önizlemeleri ve pozisyon düzenleyicisi seçtiğiniz 3B tahta açısını ve taş takımını kullanır. 2B görünüm de kullanılabilir.
- 2B ve 3B rok animasyonlarında önce şah harekete geçer. Kale kısa bir gecikmeyle kavis çizerek ona katılır.
- Ejderhanın alevi ağız hareketini izler. Okçu, büyücü, helikopter ve dron efektlerinin konumları düzeltildi.
- Modern orduda piyona ritmik yürüyüş ve seri atış sesleri, tanka motor ve palet sesleri eklendi. Taş alma sahnelerinde görüntü ve sesler birlikte ilerler.

## Kurulum

- **Android** için `Chess.Library.11.1.0.Android.apk` dosyasını mevcut uygulamanın üzerine kurabilirsiniz. Paket arm64, arm32 ve x86_64 destekler. **Chess 11.1 Test** ve **Chess 11.1 Video** ayrı uygulamalardır.
- **Windows** için `Chess.Library.11.1.0.Kurulum.exe` dosyasını çalıştırın veya taşınabilir Windows arşivini açıp `ChessLibrary.exe` dosyasını çalıştırın.
- **Linux x86-64** için Linux arşivini açıp `chess_library` dosyasını çalıştırın. Uygulama menüsüne eklemek için aynı klasörde `./desktop-entry.sh` komutunu çalıştırabilirsiniz.

Android paketinin imzası 11.0.0 ile karşılaştırıldı. Bu sürüm fiziksel bir Android cihazda denenmedi.

## Windows’ta bilinen kapanış sorunu

Windows’ta kurulum ve açılış başarılı oldu. Kapatma testinde pencere kapandıktan sonra uygulama `0xC0000409` hatasıyla sonlandı. Önceki sürümde de görülen bu sorunda Windows olay günlüğü `Windows.Media.dll` ve `ucrtbase.dll` modüllerini gösteriyor.
