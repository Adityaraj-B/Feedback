package com.feedbackcollector.app

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadataRetriever
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Size
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileInputStream
import java.util.concurrent.Executors

/**
 * Writes files into the public Downloads collection using scoped storage.
 *
 *  - API 29+ : MediaStore.Downloads with RELATIVE_PATH (no permission needed).
 *  - API <=28: direct write to the public Downloads dir, guarded by the
 *              WRITE_EXTERNAL_STORAGE runtime permission, then media-scanned.
 *
 * Methods:
 *  - saveToDownloads(sourcePath, displayName, mimeType, subDirectory)
 *      -> { uri: String, path: String }   path is relative, e.g. Download/Feedback/Media/x.jpg
 *  - openUri(uri, mimeType) -> Boolean
 *  - thumbnail(uri, mimeType, size) -> ByteArray? (JPEG)
 *  - deleteUri(uri) -> Boolean   (only files this app created)
 */
class MediaStoreChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "feedback/media_store"
        const val LEGACY_STORAGE_REQUEST = 4021
        private const val ROOT_FOLDER = "Feedback"
    }

    private val channel = MethodChannel(messenger, CHANNEL)
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pendingLegacyAction: ((Boolean) -> Unit)? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "saveToDownloads" -> {
                val sourcePath = call.argument<String>("sourcePath")
                val displayName = call.argument<String>("displayName")
                val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                val subDirectory = call.argument<String>("subDirectory").orEmpty()
                if (sourcePath == null || displayName == null) {
                    result.error("BAD_ARGS", "sourcePath and displayName are required", null)
                    return
                }
                save(sourcePath, displayName, mimeType, subDirectory, result)
            }
            "openUri" -> {
                val uri = call.argument<String>("uri")
                val mimeType = call.argument<String>("mimeType") ?: "*/*"
                if (uri == null) {
                    result.error("BAD_ARGS", "uri is required", null)
                    return
                }
                result.success(open(Uri.parse(uri), mimeType))
            }
            "thumbnail" -> {
                val uri = call.argument<String>("uri")
                val mimeType = call.argument<String>("mimeType") ?: ""
                val size = call.argument<Int>("size") ?: 320
                if (uri == null) {
                    result.error("BAD_ARGS", "uri is required", null)
                    return
                }
                io.execute {
                    val bytes = try {
                        thumbnail(Uri.parse(uri), mimeType, size)
                    } catch (e: Exception) {
                        null
                    }
                    main.post { result.success(bytes) }
                }
            }
            "deleteUri" -> {
                val uri = call.argument<String>("uri")
                if (uri == null) {
                    result.error("BAD_ARGS", "uri is required", null)
                    return
                }
                io.execute {
                    val deleted = try {
                        activity.contentResolver.delete(Uri.parse(uri), null, null) > 0
                    } catch (e: Exception) {
                        // SecurityException if the file is no longer owned by this app.
                        false
                    }
                    main.post { result.success(deleted) }
                }
            }
            else -> result.notImplemented()
        }
    }

    fun onLegacyPermissionResult(granted: Boolean) {
        val action = pendingLegacyAction
        pendingLegacyAction = null
        action?.invoke(granted)
    }

    private fun relativeDir(subDirectory: String): String {
        val parts = listOf(Environment.DIRECTORY_DOWNLOADS, ROOT_FOLDER, subDirectory)
            .filter { it.isNotBlank() }
        return parts.joinToString("/")
    }

    private fun save(
        sourcePath: String,
        displayName: String,
        mimeType: String,
        subDirectory: String,
        result: MethodChannel.Result,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            io.execute {
                try {
                    val saved = saveScoped(sourcePath, displayName, mimeType, subDirectory)
                    main.post { result.success(saved) }
                } catch (e: Exception) {
                    main.post { result.error("SAVE_FAILED", e.message, null) }
                }
            }
            return
        }

        val runLegacy = {
            io.execute {
                try {
                    saveLegacy(sourcePath, displayName, mimeType, subDirectory) { saved ->
                        main.post { result.success(saved) }
                    }
                } catch (e: Exception) {
                    main.post { result.error("SAVE_FAILED", e.message, null) }
                }
            }
        }

        val permission = Manifest.permission.WRITE_EXTERNAL_STORAGE
        if (ContextCompat.checkSelfPermission(activity, permission) == PackageManager.PERMISSION_GRANTED) {
            runLegacy()
        } else {
            if (pendingLegacyAction != null) {
                result.error("PERMISSION_PENDING", "A storage permission request is already running", null)
                return
            }
            pendingLegacyAction = { granted ->
                if (granted) runLegacy()
                else result.error("PERMISSION_DENIED", "Storage permission is required to save files", null)
            }
            ActivityCompat.requestPermissions(activity, arrayOf(permission), LEGACY_STORAGE_REQUEST)
        }
    }

    @androidx.annotation.RequiresApi(Build.VERSION_CODES.Q)
    private fun saveScoped(
        sourcePath: String,
        displayName: String,
        mimeType: String,
        subDirectory: String,
    ): Map<String, String> {
        val resolver = activity.contentResolver
        val relativePath = relativeDir(subDirectory)
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, "$relativePath/")
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val collection = MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = resolver.insert(collection, values)
            ?: throw IllegalStateException("MediaStore refused to create $displayName")
        try {
            resolver.openOutputStream(uri)?.use { out ->
                FileInputStream(File(sourcePath)).use { input -> input.copyTo(out) }
            } ?: throw IllegalStateException("Could not open output stream for $uri")
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
        } catch (e: Exception) {
            resolver.delete(uri, null, null)
            throw e
        }

        // MediaStore may rename on collision (e.g. "file (1).csv"): read back the real name.
        var finalName = displayName
        resolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) finalName = c.getString(0) ?: displayName
        }
        return mapOf("uri" to uri.toString(), "path" to "$relativePath/$finalName")
    }

    @Suppress("DEPRECATION")
    private fun saveLegacy(
        sourcePath: String,
        displayName: String,
        mimeType: String,
        subDirectory: String,
        onDone: (Map<String, String>) -> Unit,
    ) {
        val root = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)
        val dir = listOf(ROOT_FOLDER, subDirectory).filter { it.isNotBlank() }
            .fold(root) { acc, part -> File(acc, part) }
        if (!dir.exists() && !dir.mkdirs()) {
            throw IllegalStateException("Could not create ${dir.absolutePath}")
        }
        var target = File(dir, displayName)
        var counter = 1
        while (target.exists()) {
            val base = displayName.substringBeforeLast('.')
            val ext = displayName.substringAfterLast('.', "")
            target = File(dir, if (ext.isEmpty()) "$base ($counter)" else "$base ($counter).$ext")
            counter++
        }
        File(sourcePath).copyTo(target)
        val relativePath = "${relativeDir(subDirectory)}/${target.name}"
        MediaScannerConnection.scanFile(
            activity,
            arrayOf(target.absolutePath),
            arrayOf(mimeType),
        ) { _, scannedUri ->
            onDone(
                mapOf(
                    "uri" to (scannedUri?.toString() ?: Uri.fromFile(target).toString()),
                    "path" to relativePath,
                ),
            )
        }
    }

    private fun thumbnail(uri: Uri, mimeType: String, size: Int): ByteArray? {
        val bitmap: Bitmap? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            activity.contentResolver.loadThumbnail(uri, Size(size, size), null)
        } else if (mimeType.startsWith("video/")) {
            val retriever = MediaMetadataRetriever()
            try {
                retriever.setDataSource(activity, uri)
                retriever.getFrameAtTime(0)
            } finally {
                retriever.release()
            }
        } else {
            val resolver = activity.contentResolver
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
            var sample = 1
            while (bounds.outWidth / (sample * 2) >= size && bounds.outHeight / (sample * 2) >= size) {
                sample *= 2
            }
            val opts = BitmapFactory.Options().apply { inSampleSize = sample }
            resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, opts) }
        }
        if (bitmap == null) return null
        return ByteArrayOutputStream().use { out ->
            bitmap.compress(Bitmap.CompressFormat.JPEG, 85, out)
            out.toByteArray()
        }
    }

    private fun open(uri: Uri, mimeType: String): Boolean {
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, mimeType)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            activity.startActivity(Intent.createChooser(intent, null).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }
}
