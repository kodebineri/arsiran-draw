package com.kodebineri.arsir.draw

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private val channelName = "com.kodebineri.arsir.draw/open_with"
    private var channel: MethodChannel? = null
    private val pendingFiles = mutableListOf<String>()
    private var copyCounter = 0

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
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        handleIntent(intent, fromNewIntent = false)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIntent(intent, fromNewIntent = true)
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
