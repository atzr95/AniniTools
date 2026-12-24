package anini.aninitools

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Intent
import android.hardware.camera2.CameraManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Called by lib/services/keep_awake.dart and torch_guard.dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "anini.aninitools/screen")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "keepAwake" -> {
                        val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                        if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                        result.success(null)
                    }
                    "torchOffIn" -> {
                        torchOffIn((call.arguments as Number?)?.toLong())
                        result.success(null)
                    }
                    "torchIsOn" -> torchIsOn(result::success)
                    else -> result.notImplemented()
                }
            }
    }

    /// The default ends the activity and its timers, but Android keeps the torch lit.
    override fun popSystemNavigator(): Boolean = moveTaskToBack(true)

    /// Else Android 16 ends the activity on the first page and never asks the app.
    override fun setFrameworkHandlesBack(frameworkHandlesBack: Boolean) =
        super.setFrameworkHandlesBack(true)

    /// Dart timers stand still while the phone sleeps.
    private fun torchOffIn(milliseconds: Long?) {
        val alarms = getSystemService(AlarmManager::class.java)
        val off = PendingIntent.getBroadcast(
            this, 0, Intent(this, TorchOffReceiver::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        if (milliseconds == null) return alarms.cancel(off)
        alarms.setAndAllowWhileIdle(
            AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + milliseconds, off,
        )
    }

    /// A new callback gets the state of each torch at once.
    private fun torchIsOn(answer: (Boolean) -> Unit) {
        val cameras = getSystemService(CameraManager::class.java)
        val handler = Handler(Looper.getMainLooper())
        var on = false
        val callback = object : CameraManager.TorchCallback() {
            override fun onTorchModeChanged(cameraId: String, enabled: Boolean) {
                on = on || enabled
            }
        }
        cameras.registerTorchCallback(callback, handler)
        handler.postDelayed({
            cameras.unregisterTorchCallback(callback)
            answer(on)
        }, 200)
    }
}
