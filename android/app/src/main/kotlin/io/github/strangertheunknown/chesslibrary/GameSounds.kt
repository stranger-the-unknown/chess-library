package io.github.strangertheunknown.chesslibrary

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import android.media.AudioManager
import java.io.File
import java.io.FileInputStream
import java.io.RandomAccessFile
import android.util.Log
import android.os.Build
import io.flutter.FlutterInjector

/**
 * Hamle sesleri: Android'in kısa sesler için olan SoundPool'u.
 *
 * 10.9.0'a kadar her ses ayrı bir just_audio (ExoPlayer) oynatıcısıyla,
 * her çalışta başa sarılıp yeniden başlatılarak çalıyordu. Ekran kaydı
 * alınırken (işlemci görüntü kodlamakla meşgulken) bu başlangıçlar bazı
 * hamlelerde aksıyor ve kayıtta cızırtı oluyordu; aynı kayıtla YouTube'un
 * sesi temizdi. SoundPool sesleri açılışta bir kez çözüp bellekte tutuyor
 * ve her çalışta yalnızca hazır örneği karıştırıyor.
 *
 * Ses türü bilerek "oyun" (USAGE_GAME): Android'in ekran kaydı
 * (AudioPlaybackCapture) yalnızca medya, oyun ve bilinmeyen türleri
 * yakalıyor. "Arayüz sesi" (ASSISTANCE_SONIFICATION) seçilseydi hamle
 * sesleri kayda hiç girmezdi. Oyun sesi medya ses düzeyini izliyor
 * (just_audio'daki gibi) ve ses odağı istemiyor: çalan müzik durmuyor.
 */
class GameSounds(private val context: Context) {
    private val pool: SoundPool = SoundPool.Builder()
        // Hamle + alma, şah gibi üst üste gelen sesler için pay.
        .setMaxStreams(4)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        .build()

    /** Ses adı → SoundPool örnek kimliği. */
    private val samples = HashMap<String, Int>()
    private val guarded = HashMap<Int, Int>()
    private val watch = HashMap<Int, Int>()
    private val balanced = HashMap<Int, Int>()
    private val handheld = listOf(Build.MODEL, Build.DEVICE, Build.PRODUCT).any {
        it.replace("-", "").replace(" ", "").contains("RG505", ignoreCase = true)
    }
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private fun mediaLevel() = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
    private val transition = VolumeTransition(mediaLevel())
    fun volumeKey() = transition.volumeKey()

    /**
     * Ses adı → çözülmüş PCM (16 bit, tek kanal, 44,1 kHz; WAV
     * kopyalarından). Ekran kaydında videonun ses izi bunlardan
     * oluşturuluyor (bkz. [Mp4Writer]).
     */
    private val pcm = HashMap<String, ShortArray>()

    /**
     * Çalınan her sesin adı ve çalındığı an (System.nanoTime). Kayıt
     * sürerken [Mp4Writer] dinliyor.
     */
    @Volatile var onPlayed: ((String, Long) -> Unit)? = null

    /** Ekran kaydının ses izi için: sesin PCM'i. */
    fun pcmOf(name: String): ShortArray? = pcm[name]

    /** Örnek kimliği → ses adı. */
    private fun nameOf(sample: Int): String? =
        samples.entries.firstOrNull { it.value == sample }?.key

    /** Çözülüp çalınmaya hazır örnekler. */
    private val ready = HashSet<Int>()

    /** Çözülemeyen sesler (ad → durum kodu). */
    private val failed = HashMap<String, Int>()

    /**
     * Hazır olmadan çalınması istenen örnek: hazır olunca çalınıyor.
     * Uygulama açılır açılmaz yapılan ilk hamlenin sesi yutulmasın.
     */
    private var pending: Triple<Int, Boolean, Int>? = null
    private var cinematicStream = 0

    init {
        pool.setOnLoadCompleteListener { _, sampleId, status ->
            if (status == 0) {
                ready.add(sampleId)
                val request = pending
                if (request != null && request.first == sampleId) {
                    pending = null
                    start(sampleId, request.second, request.third)
                }
            } else {
                // An optional padded copy may fail independently. The original
                // remains ready and must still be usable.
                val name = nameOf(sampleId) ?: return@setOnLoadCompleteListener
                failed[name] = status
                Log.w(TAG, "çözülemedi: $name (durum $status)")
            }
        }
    }

    /**
     * Sesleri yükler: [sounds] ad → Flutter varlık yolu
     * ("assets/sounds/wav/move-self.wav"). Açılamayanların adlarını döner;
     * çözme sonucu sonradan gelir ([failures]).
     */
    fun load(sounds: Map<String, String>): List<String> {
        val loader = FlutterInjector.instance().flutterLoader()
        val missing = ArrayList<String>()
        for ((name, asset) in sounds) {
            if (samples.containsKey(name)) continue
            try {
                val key = loader.getLookupKeyForAsset(asset)
                context.assets.openFd(key).use { fd ->
                    samples[name] = pool.load(fd, 1)
                }
                context.assets.open(key).use { stream ->
                    readWav(stream.readBytes())?.let { pcm[name] = it }
                }
            } catch (e: Exception) {
                Log.w(TAG, "açılamadı: $asset", e)
                missing.add(name)
            }
        }
        loadCopies(guarded, samples, VolumeTransition::guardedWav)
        val moves = samples.filterKeys { it in WATCH_CUES }
        loadCopies(watch, moves, VolumeTransition::watchWav)
        loadCopies(balanced, moves, VolumeTransition::balancedWav)
        Log.i(TAG, "yüklendi: ${samples.size}, açılamayan: ${missing.size}")
        return missing
    }

    // SoundPool takes a duplicate of the file descriptor on load. Pack
    // the copies into one temporary file, never opening files at move time.
    private fun loadCopies(
        copies: MutableMap<Int, Int>,
        sources: Map<String, Int>,
        encode: (ShortArray) -> ByteArray
    ) {
        if (copies.isNotEmpty()) return
        try {
            val file = File.createTempFile("move-onset", ".wav", context.cacheDir)
            try {
                val slices = mutableListOf<Triple<Int, Long, Long>>()
                RandomAccessFile(file, "rw").use { out ->
                    for ((name, id) in sources) {
                        val wav = encode(pcm[name] ?: continue)
                        val offset = out.filePointer
                        out.write(wav)
                        slices.add(Triple(id, offset, wav.size.toLong()))
                    }
                }
                // Each asynchronous decoder gets an independent file position.
                for ((id, offset, length) in slices) {
                    FileInputStream(file).use { input ->
                        val copy = pool.load(input.fd, offset, length, 1)
                        if (copy != 0) copies[id] = copy
                    }
                }
            } finally {
                file.delete()
            }
        } catch (error: Exception) {
            Log.w(TAG, "Yumuşak başlangıç yüklenemedi", error)
        }
    }

    /** Sesi çalar. Ses yoksa ya da çözülemediyse false. */
    fun play(name: String, watching2d: Boolean = false, balance: Int = 0): Boolean {
        val sample = samples[name] ?: return false
        if (failed.containsKey(name)) return false
        if (sample !in ready) {
            pending = Triple(sample, watching2d, balance)
            return true
        }
        pending = null
        return start(sample, watching2d, balance)
    }

    /** Çözülemeyen sesler; ayarlar ekranı söylüyor. */
    fun failures(): List<String> = failed.keys.sorted()

    private fun start(sample: Int, watching2d: Boolean, balance: Int): Boolean {
        val name = nameOf(sample) ?: return false
        // A new move can interrupt a duel. Never leave its approach or
        // impact playing under the next move, even if the user switched to 2D.
        if (cinematicStream != 0) {
            pool.stop(cinematicStream)
            cinematicStream = 0
        }
        val copy = when {
            transition.changed(mediaLevel()) -> guarded[sample]
            (balance == 1 || (balance == 0 && handheld)) && sample in balanced ->
                balanced[sample]
            watching2d -> watch[sample]
            else -> null
        }
        val selected = if (copy != null && copy in ready) copy else sample
        var stream = pool.play(selected, 1f, 1f, 1, 0, 1f)
        if (stream == 0 && selected != sample) {
            stream = pool.play(sample, 1f, 1f, 1, 0, 1f)
        }
        if (stream == 0) {
            Log.w(TAG, "çalınamadı: örnek $sample")
            return false
        }
        if (name.startsWith("3d-")) cinematicStream = stream
        onPlayed?.invoke(name, System.nanoTime())
        return true
    }

    /**
     * WAV'ın "data" bölümünü 16 bit örneklere çevirir. Uygulamanın kendi
     * dosyaları: 16 bit, tek kanal, 44,1 kHz (tools/assets/make_sounds.py).
     */
    private fun readWav(bytes: ByteArray): ShortArray? {
        val buffer = java.nio.ByteBuffer.wrap(bytes).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        if (bytes.size < 12 || String(bytes, 0, 4) != "RIFF" || String(bytes, 8, 4) != "WAVE") {
            return null
        }
        var offset = 12
        while (offset + 8 <= bytes.size) {
            val id = String(bytes, offset, 4)
            val size = buffer.getInt(offset + 4)
            if (id == "data") {
                val count = minOf(size, bytes.size - offset - 8) / 2
                val out = ShortArray(count)
                for (i in 0 until count) out[i] = buffer.getShort(offset + 8 + i * 2)
                return out
            }
            offset += 8 + size + (size and 1)
        }
        return null
    }

    fun release() = pool.release()

    companion object {
        private const val TAG = "ChessLibrarySound"
        private val WATCH_CUES = setOf(
            "move-self", "move-opponent", "move-check", "capture", "castle", "promote", "game-end"
        )
    }
}
