# Chess Library 11.3

## İnteraktif kitaplar

**Oyna → İnteraktif kitaplar** ile kendi satranç kitaplarınızı tahtada çalışabilirsiniz. Kitaplık başlangıçta boştur. **Dosyadan ekle** ile Chess Library biçimindeki JSON veya TXT dosyanızı seçin ya da **JSON yapıştır** ile metni doğrudan ekleyin.

- Hamlelere dokunarak konumu inceleyin, metin içindeki örnek varyantları açın ve soruları tahtada çözün.
- Kendi hamlelerinizi deneyin, motorla analiz edin ve **Kitaba dön** ile asıl konuma dönün. Deneme hamleleri okuma ilerlemenizi değiştirmez.
- Ekran yönü, tahta konumu ve yazı boyutu tüm kitaplar için ortaktır. Dikey veya yatay okumayı kendiniz seçebilirsiniz.
- Tahtaya hangi taraftan bakacağınızı her kitap için ayrı seçebilirsiniz. **Oyuncunun gözünden oku** ile seçtiğiniz oyuncunun taşları, rengi değiştiğinde de altta kalır. Bu özellik için bölümde oyuncu adları bulunmalıdır.
- Kitaplar, kaldığınız yer ve okuma ayarları tam yedeklemeye dahildir. Kitaplıktan sildiğiniz bir kitabın kaynak dosyası korunur.

[Örnek Türkçe kitap](https://raw.githubusercontent.com/stranger-the-unknown/chess-library/v11.3.0/examples/books/f7_tr.json) · [Yapay zekâya kitap yazdırma şablonu](https://github.com/stranger-the-unknown/chess-library/blob/v11.3.0/Kitap-Istegi-11.3.txt)

## Oyna ve analiz

- Her yeni oturum **Oyna** sekmesinde başlar. Arka plandan dönünce açık ekran korunur.
- Oyna ekranındaki boşluklar telefon boyutuna göre ayarlanır. **PGN yükle** yerinde kaldı. **Körleme satranç** için serbest tahtada veya motora karşı oynarken **⋮ → Körleme satranç** seçeneğini kullanın.
- Kurduğunuz bir pozisyonu analiz tahtasında açtığınızda motor satırına dokunarak varyantı deneyebilirsiniz.
- Android’de ses tuşlarını kullandıktan sonraki ilk hamle sesine yumuşak bir başlangıç eklendi.

## Kurulum

- **Android** için `Chess.Library.11.3.0.Android.apk` dosyasını 11.2’nin üzerine kurabilirsiniz. İmza önceki sürümle karşılaştırıldı. Deneme sürümleri ayrı uygulamalardır ve verileri kendiliğinden taşınmaz. Paket fiziksel telefonda denenmedi.
- **Windows** için `Chess.Library.11.3.0.Kurulum.exe` dosyasını çalıştırın veya taşınabilir ZIP’i açıp `ChessLibrary.exe` dosyasını çalıştırın.
- **Linux x86-64** için tar.gz arşivini açıp `chess_library` dosyasını çalıştırın. Uygulama menüsüne eklemek için aynı klasörde `./desktop-entry.sh` komutunu çalıştırabilirsiniz.

## Windows’ta bilinen kapanış sorunu

Kurulum ve açılış testleri geçti. Kapatma testinde pencere kapandıktan sonra uygulama önceki sürümde de görülen `0xC0000409` hatasıyla sonlandı. Windows olay günlüğü ses oynatıcısıyla ilişkili `Windows.Media.dll` modülünü gösterdi.
