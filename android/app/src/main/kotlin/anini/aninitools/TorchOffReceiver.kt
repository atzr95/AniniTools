package anini.aninitools

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.hardware.camera2.CameraManager
import android.util.Log

/// Ends the auto-off time while the phone sleeps. The app shows it on return.
class TorchOffReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val cameras = context.getSystemService(CameraManager::class.java)
        try {
            for (id in cameras.cameraIdList) {
                try {
                    cameras.setTorchMode(id, false)
                } catch (_: IllegalArgumentException) {
                    // This camera has no torch.
                }
            }
        } catch (e: Exception) {
            Log.w("AniniTools", "Could not turn the torch off", e)
        }
    }
}
