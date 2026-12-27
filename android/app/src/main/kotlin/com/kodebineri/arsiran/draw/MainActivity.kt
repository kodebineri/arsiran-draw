package com.kodebineri.arsiran.draw

import android.content.ClipData
import android.content.ClipDescription
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.DragEvent
import android.view.View
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.security.MessageDigest

class MainActivity : FlutterFragmentActivity() {
    private val channelName = "com.kodebineri.arsiran.draw/open_with"
    private val dragDropChannelName = "com.kodebineri.arsiran.draw/drag_drop"
    private val accessChannelName = "com.kodebineri.arsiran.draw/access"
    private val pushChannelName = "com.kodebineri.arsiran.draw/push"
    private var channel: MethodChannel? = null
    private var dragDropChannel: MethodChannel? = null
    private var accessChannel: MethodChannel? = null
    private var pushChannel: MethodChannel? = null
    private val pendingFiles = mutableListOf<String>()
    private var copyCounter = 0
    private val dragListener = View.OnDragListener { _, event ->
        handleDragEvent(event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        channel?.setMethodCallHandler { call, result ->
            if (call.method == "getPendingFiles") {
                val files = pendingFiles.toList()
                pendingFiles.clear()
                result.success(files)
            } else {
                result.notImplemented()
            }
        }
        dragDropChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            dragDropChannelName
        )
        accessChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            accessChannelName
        )
        accessChannel?.setMethodCallHandler { call, result ->
            if (call.method == "getSigningInfo") {
                result.success(
                    mapOf(
                        "packageName" to packageName,
                        "sha1s" to signingSha1s()
                    )
                )
            } else {
                result.notImplemented()
            }
        }
        pushChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            pushChannelName
        )
        pushChannel?.setMethodCallHandler { call, result ->
            if (call.method == "isGooglePlayServicesAvailable") {
                result.success(isGooglePlayServicesAvailable())
            } else {
                result.notImplemented()
            }
        }
    }

    private fun isGooglePlayServicesAvailable(): Boolean {
        return try {
            // Checks installed + enabled + sufficient Play services version.
            val status = GoogleApiAvailability.getInstance()
                .isGooglePlayServicesAvailable(this)
            status == ConnectionResult.SUCCESS
        } catch (_: Throwable) {
            false
        }
    }

    private fun signingSha1s(): List<String> {
        val hashes = mutableListOf<String>()
        try {
            val signatures: Array<Signature>? = if (Build.VERSION.SDK_INT >= 28) {
                val info = packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNING_CERTIFICATES
                )
                val signingInfo = info.signingInfo
                if (signingInfo != null) {
                    if (signingInfo.hasMultipleSigners()) {
                        signingInfo.apkContentsSigners
                    } else {
                        signingInfo.signingCertificateHistory
                    }
                } else {
                    null
                }
            } else {
                @Suppress("DEPRECATION")
                val info = packageManager.getPackageInfo(
                    packageName,
                    PackageManager.GET_SIGNATURES
                )
                @Suppress("DEPRECATION")
                info.signatures
            }
            signatures?.forEach { signature ->
                val digest = MessageDigest.getInstance("SHA-1")
                    .digest(signature.toByteArray())
                hashes.add(digest.joinToString("") { byte -> "%02X".format(byte) })
            }
        } catch (_: Exception) {
            // Fall through with whatever hashes were collected.
        }
        return hashes.distinct()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIntent(intent, fromNewIntent = false)
        val dropTarget = findViewById<View>(android.R.id.content) ?: window.decorView
        dropTarget.setOnDragListener(dragListener)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent, fromNewIntent = true)
    }

    private fun handleDragEvent(event: DragEvent): Boolean {
        return when (event.action) {
            DragEvent.ACTION_DRAG_STARTED -> {
                isSupportedDrag(event.clipDescription, event.clipData)
            }
            DragEvent.ACTION_DRAG_ENTERED,
            DragEvent.ACTION_DRAG_LOCATION -> {
                sendDragEvent("hover", toLogicalX(event.x), toLogicalY(event.y), null)
                true
            }
            DragEvent.ACTION_DRAG_EXITED -> {
                sendDragEvent("leave", toLogicalX(event.x), toLogicalY(event.y), null)
                true
            }
            DragEvent.ACTION_DROP -> {
                val uris = extractDragUris(event)
                val logicalX = toLogicalX(event.x)
                val logicalY = toLogicalY(event.y)
                val paths = uris.mapNotNull { copyUriToCache(it) }
                sendDragEvent("drop", logicalX, logicalY, paths)
                true
            }
            DragEvent.ACTION_DRAG_ENDED -> {
                sendDragEvent("leave", toLogicalX(event.x), toLogicalY(event.y), null)
                true
            }
            else -> false
        }
    }

    private fun toLogicalX(x: Float): Double =
        x.toDouble() / (resources.displayMetrics.density.takeIf { it > 0f } ?: 1f).toDouble()

    private fun toLogicalY(y: Float): Double =
        y.toDouble() / (resources.displayMetrics.density.takeIf { it > 0f } ?: 1f).toDouble()

    private fun sendDragEvent(
        type: String,
        logicalX: Double,
        logicalY: Double,
        paths: List<String>?
    ) {
        val payload = HashMap<String, Any?>()
        payload["type"] = type
        payload["x"] = logicalX
        payload["y"] = logicalY
        if (paths != null) payload["paths"] = paths
        runOnUiThread {
            dragDropChannel?.invokeMethod("dragEvent", payload)
        }
    }

    private fun isSupportedDrag(
        description: ClipDescription?,
        clipData: ClipData?
    ): Boolean {
        if (description != null) {
            for (index in 0 until description.mimeTypeCount) {
                val mime = description.getMimeType(index)?.lowercase() ?: continue
                if (isSupportedMime(mime, clipData)) return true
            }
        }
        if (clipData != null) {
            for (index in 0 until clipData.itemCount) {
                val item = clipData.getItemAt(index)
                if (item.uri != null) return true
                val text = item.text?.toString() ?: continue
                if (text.contains("content://") || text.contains("file://")) return true
            }
        }
        return false
    }

    private fun isSupportedMime(mime: String, clipData: ClipData?): Boolean {
        if (mime.startsWith("image/")) return true
        if (mime in setOf(
                "application/pdf",
                "application/postscript",
                "application/eps",
                "application/x-eps",
                "application/illustrator",
                "application/x-illustrator",
                "application/vnd.adobe.illustrator",
                "image/vnd.adobe.illustrator",
                "application/photoshop",
                "application/psd",
                "application/x-photoshop",
                "application/x-psd",
                "image/vnd.adobe.photoshop"
            )
        ) return true
        if (mime == "application/octet-stream" ||
            mime == "*/*" ||
            mime == "text/uri-list"
        ) {
            if (clipData == null) return false
            for (index in 0 until clipData.itemCount) {
                if (clipData.getItemAt(index).uri != null) return true
                val text = clipData.getItemAt(index).text?.toString() ?: continue
                if (text.contains("content://") || text.contains("file://")) return true
            }
        }
        return false
    }

    private fun extractDragUris(event: DragEvent): List<Uri> {
        val uris = mutableListOf<Uri>()
        val clipData = event.clipData
        if (clipData != null) {
            for (index in 0 until clipData.itemCount) {
                val item = clipData.getItemAt(index)
                val uri = item.uri
                if (uri != null) {
                    uris.add(uri)
                } else {
                    val text = item.text?.toString()
                    if (!text.isNullOrBlank()) {
                        for (part in text.split(Regex("\\s+"))) {
                            if (part.startsWith("content://") || part.startsWith("file://")) {
                                try {
                                    uris.add(Uri.parse(part))
                                } catch (_: Exception) {
                                    // Ignore malformed URI text entries.
                                }
                            }
                        }
                    }
                }
            }
        }
        return uris.distinct()
    }

    private fun handleIntent(intent: Intent?, fromNewIntent: Boolean) {
        if (intent == null) return
        val uris = extractUris(intent)
        if (uris.isEmpty()) return
        val paths = uris.mapNotNull { copyUriToCache(it) }
        if (paths.isEmpty()) return
        if (fromNewIntent && channel != null) {
            channel?.invokeMethod("openFiles", paths)
        } else {
            pendingFiles.addAll(paths)
        }
    }

    private fun extractUris(intent: Intent): List<Uri> {
        val uris = mutableListOf<Uri>()
        val action = intent.action
        when (action) {
            Intent.ACTION_VIEW -> {
                intent.data?.let { uris.add(it) }
            }
            Intent.ACTION_SEND -> {
                val stream = if (Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
                }
                if (stream != null) uris.add(stream)
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val streams = if (Build.VERSION.SDK_INT >= 33) {
                    intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                } else {
                    @Suppress("DEPRECATION")
                    intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
                }
                if (streams != null) uris.addAll(streams)
            }
        }
        val clipData = intent.clipData
        if (clipData != null) {
            for (index in 0 until clipData.itemCount) {
                val uri = clipData.getItemAt(index).uri
                if (uri != null && !uris.contains(uri)) uris.add(uri)
            }
        }
        return uris.distinct()
    }

    private fun sanitizeFileName(raw: String): String {
        var name = raw.replace(Regex("[\\\\/:*?\"<>|\\x00-\\x1F]"), "_").trim()
        if (name.isEmpty() || name == "." || name == "..") name = "opened_file"
        return name.take(120)
    }

    private fun extensionForMime(mime: String?): String? {
        return when (mime?.lowercase()) {
            "image/png" -> ".png"
            "image/jpeg" -> ".jpg"
            "image/webp" -> ".webp"
            "image/gif" -> ".gif"
            "image/bmp" -> ".bmp"
            "image/svg+xml" -> ".svg"
            "application/pdf" -> ".pdf"
            "application/postscript",
            "application/eps",
            "application/x-eps",
            "image/eps",
            "image/x-eps" -> ".eps"
            "application/illustrator",
            "application/x-illustrator",
            "application/vnd.adobe.illustrator",
            "image/vnd.adobe.illustrator" -> ".ai"
            "image/photoshop",
            "image/x-photoshop",
            "image/x-psd",
            "application/photoshop",
            "application/psd",
            "application/x-photoshop",
            "application/x-psd" -> ".psd"
            else -> null
        }
    }

    private fun copyUriToCache(uri: Uri): String? {
        var displayName: String? = null
        try {
            contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (index >= 0) displayName = cursor.getString(index)
                }
            }
        } catch (_: Exception) {
            // Fall back to the URI path below.
        }
        var name = displayName?.takeIf { it.isNotBlank() }
            ?: uri.lastPathSegment?.substringAfterLast('/')?.takeIf { it.isNotBlank() }
            ?: "opened_file"
        name = sanitizeFileName(name)
        if (!name.contains('.')) {
            val ext = extensionForMime(contentResolver.getType(uri))
            if (ext != null) name += ext
        }
        copyCounter++
        val dir = File(cacheDir, "open_with").apply { mkdirs() }
        val subdir = File(dir, "${System.currentTimeMillis()}_$copyCounter").apply { mkdirs() }
        val target = File(subdir, name)
        try {
            val input = contentResolver.openInputStream(uri)
            if (input != null) {
                input.use { source ->
                    FileOutputStream(target).use { output ->
                        source.copyTo(output)
                    }
                }
            } else if (uri.scheme == "file" && uri.path != null) {
                val sourceFile = File(uri.path!!)
                if (!sourceFile.exists()) return null
                sourceFile.inputStream().use { source ->
                    FileOutputStream(target).use { output ->
                        source.copyTo(output)
                    }
                }
            } else {
                return null
            }
            if (target.length() <= 0L) {
                target.delete()
                return null
            }
            return target.absolutePath
        } catch (_: Exception) {
            target.delete()
            return null
        }
    }
}
