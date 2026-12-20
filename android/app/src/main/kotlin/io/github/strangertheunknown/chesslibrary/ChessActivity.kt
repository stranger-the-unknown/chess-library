package io.github.strangertheunknown.chesslibrary

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.view.KeyEvent
import android.media.projection.MediaProjectionConfig
import android.media.projection.MediaProjectionManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Uygulamanın tek etkinliği. 10.12.0'a kadar adı `MainActivity` idi; o ad
 * artık başlatıcı girdilerinden birinin (bkz. [AppIcon], manifest).
 */
class ChessActivity : FlutterActivity() {
    private val channelName = "chess_library/native"

    /** Hamle sesleri (bkz. [GameSounds]); Dart'taki `AndroidSound`. */
    private val soundChannelName = "chess_library/sound"
    private var sounds: GameSounds? = null

    /** Ekran kaydı (bkz. [RecordService], [Capture]); Dart'ta `ScreenRecording`. */
    private val recordChannelName = "chess_library/record"
    private var recordChannel: MethodChannel? = null

    /** "prepare" isteğinin bekleyen cevabı (izin ve onay pencereleri). */
    private var pendingPrepare: MethodChannel.Result? = null

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        // Refresh Flutter's keyboard and system-bar metrics after task switches.
        if (hasFocus) window.decorView.requestApplyInsets()
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.action == KeyEvent.ACTION_DOWN && event.keyCode in
            listOf(KeyEvent.KEYCODE_VOLUME_DOWN, KeyEvent.KEYCODE_VOLUME_UP, KeyEvent.KEYCODE_VOLUME_MUTE)
        ) sounds?.volumeKey()
        return super.dispatchKeyEvent(event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "nativeLibraryDir" -> {
                        result.success(applicationInfo.nativeLibraryDir)
                    }
                    "stockfishPath" -> {
                        val dir = applicationInfo.nativeLibraryDir ?: ""
                        val f = File(dir, "libstockfish.so")
                        result.success(if (f.exists()) f.absolutePath else null)
                    }
                    else -> result.notImplemented()
                }
            }

        volumeControlStream = AudioManager.STREAM_MUSIC
        val gameSounds = GameSounds(applicationContext)
        sounds = gameSounds
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, soundChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "load" -> {
                        val map = call.argument<Map<String, String>>("sounds") ?: emptyMap()
                        result.success(gameSounds.load(map))
                    }
                    "play" -> {
                        val name = call.argument<String>("name") ?: ""
                        result.success(gameSounds.play(
                            name,
                            call.argument<Boolean>("watching2d") == true,
                            call.argument<Int>("balance") ?: 0
                        ))
                    }
                    "failures" -> result.success(gameSounds.failures())
                    else -> result.notImplemented()
                }
            }

        // Uygulamanın simgesi (bkz. [AppIcon]); Dart'ta `AppIcon`.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "chess_library/icon")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "set" -> try {
                        result.success(AppIcon.set(this, call.arguments as? String ?: ""))
                    } catch (e: Exception) {
                        result.error("icon", e.message ?: e.toString(), null)
                    }
                    "current" -> result.success(AppIcon.current(this))
                    else -> result.notImplemented()
                }
            }

        Capture.appContext = applicationContext
        val record = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, recordChannelName)
        recordChannel = record
        Capture.onStoppedOutside = { saved, incomplete ->
            record.invokeMethod("stopped", stopResult(saved, incomplete))
        }
        record.setMethodCallHandler { call, result ->
            when (call.method) {
                // Uygulamanın kendi sesini yakalamak Android 10 ister.
                "supported" -> result.success(Build.VERSION.SDK_INT >= 29)
                "prepare" -> prepare(result)
                "begin" -> {
                    val name = call.argument<String>("name") ?: "Chess Library"
                    val vertical = call.argument<Boolean>("vertical") == true
                    result.success(Capture.begin(this, name, gameSounds, vertical))
                }
                "stop" -> Capture.finish { saved, incomplete ->
                    result.success(stopResult(saved, incomplete))
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * Kaydın sonucu Dart'a: kaydedilen yol (ya da null) ve kaydın sonunun
     * eksik olabileceği ([Mp4Writer.incomplete]).
     */
    private fun stopResult(saved: String?, incomplete: Boolean): Map<String, Any?> =
        mapOf("path" to saved, "incomplete" to incomplete)

    /**
     * Android'in "ekranı kaydetsin mi?" penceresi. Cevap: "ok",
     * "cancelled" ya da hata metni. (Ses kaydı izni 10.10.1'den beri
     * gerekmiyor: videonun sesi uygulamanın kendi seslerinden üretiliyor.)
     */
    private fun prepare(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 29) {
            result.success("unsupported")
            return
        }
        pendingPrepare?.success("cancelled")
        pendingPrepare = result
        if (shouldAskForNotifications()) {
            // Sonuç onRequestPermissionsResult'a geliyor; cevap ne olursa
            // olsun kayıt onayına geçiliyor.
            @Suppress("NewApi")
            requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQUEST_NOTIFICATIONS,
            )
            return
        }
        askToCapture()
    }

    /**
     * Bildirim izni sorulsun mu? Android 13+ sürümlerinde kayıt bildirimi
     * ("Durdur") yalnızca bu izinle görünüyor. **Bir kez** soruluyor, ilk
     * kayıttan önce: reddedilirse bir daha sorulmuyor (telefonun
     * ayarlarından açılabilir), her kayıtta araya girmiyor.
     */
    private fun shouldAskForNotifications(): Boolean {
        if (Build.VERSION.SDK_INT < 33) return false
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        val prefs = getSharedPreferences("chess_library_native", Context.MODE_PRIVATE)
        if (prefs.getBoolean("notificationsAsked", false)) return false
        prefs.edit().putBoolean("notificationsAsked", true).apply()
        return true
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_NOTIFICATIONS && pendingPrepare != null) {
            askToCapture()
        }
    }

    /**
     * Android'in "ekranı kaydetsin mi?" penceresi.
     *
     * Android 14+ pencerede "tek bir uygulama" da sunuyor; uygulama kendi
     * kendini seçince kayıt hemen kesiliyordu ("failing to set
     * ContentRecordingSession": uygulama zaten açık olduğu için seçimin
     * bağlandığı görev bulunamıyor; öykünücüde Android 15'te görüldü).
     * Bu yüzden pencere doğrudan tüm ekran kaydıyla açılıyor — telefonun
     * kendi kaydedicisindeki gibi.
     */
    private fun askToCapture() {
        val manager = getSystemService(MediaProjectionManager::class.java)
        val intent = if (Build.VERSION.SDK_INT >= 34) {
            manager.createScreenCaptureIntent(MediaProjectionConfig.createConfigForDefaultDisplay())
        } else {
            manager.createScreenCaptureIntent()
        }
        @Suppress("DEPRECATION")
        startActivityForResult(intent, REQUEST_CAPTURE)
    }

    @Deprecated("FlutterActivity bir ComponentActivity değil")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_CAPTURE) return
        val result = pendingPrepare ?: return
        pendingPrepare = null
        if (resultCode != RESULT_OK || data == null) {
            result.success("cancelled")
            return
        }
        Capture.onPrepared = { error -> result.success(error ?: "ok") }
        val service = Intent(this, RecordService::class.java)
            .putExtra(RecordService.EXTRA_CODE, resultCode)
            .putExtra(RecordService.EXTRA_DATA, data)
        startForegroundService(service)
    }

    companion object {
        private const val REQUEST_CAPTURE = 4102
        private const val REQUEST_NOTIFICATIONS = 4103
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        sounds?.release()
        sounds = null
        Capture.onStoppedOutside = null
        Capture.finish()
        recordChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
