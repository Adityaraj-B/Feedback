package com.feedbackcollector.app

import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

/**
 * Extends [FlutterFragmentActivity] (required by `local_auth` for the
 * BiometricPrompt) and registers the scoped-storage MediaStore channel.
 */
class MainActivity : FlutterFragmentActivity() {
    private var mediaStoreChannel: MediaStoreChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mediaStoreChannel = MediaStoreChannel(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == MediaStoreChannel.LEGACY_STORAGE_REQUEST) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            mediaStoreChannel?.onLegacyPermissionResult(granted)
        }
    }
}
