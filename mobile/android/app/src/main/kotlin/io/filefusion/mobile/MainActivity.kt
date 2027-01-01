package io.filefusion.mobile

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PersistableBundle
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.view.WindowManager
import androidx.core.content.IntentCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterFragmentActivity() {
    private lateinit var channel: MethodChannel
    private val clipboard by lazy { getSystemService(ClipboardManager::class.java) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "filefusion/phone")
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // Blocks screenshots and hides the screen in the recent apps list
                "secure" -> {
                    if (call.arguments == true) {
                        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    } else {
                        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    }
                    result.success(null)
                }
                "copySecret" -> {
                    val clip = ClipData.newPlainText("", call.arguments as String)
                    clip.description.extras = PersistableBundle().apply { putBoolean("android.content.extra.IS_SENSITIVE", true) }
                    clipboard.setPrimaryClip(clip)
                    result.success(null)
                }
                // Left alone if something else was copied since. Android hides the clipboard
                // from apps in the background, so then it is cleared without checking.
                "clearSecret" -> {
                    val current = clipboard.primaryClip?.getItemAt(0)?.text?.toString()
                    if (current == null || current == call.arguments) {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) clipboard.clearPrimaryClip()
                        else clipboard.setPrimaryClip(ClipData.newPlainText("", ""))
                    }
                    result.success(null)
                }
                "takeShared" -> takeShared(result)
                // False on Android 9 and older, where this would need a storage permission
                "saveToDownloads" -> {
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                        result.success(false)
                    } else {
                        thread {
                            try {
                                saveToDownloads(call.argument("path")!!, call.argument("name")!!, call.argument("type"))
                                runOnUiThread { result.success(true) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("save_failed", e.message, null) }
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        channel.invokeMethod("shared", null)
    }

    /** What another app shared: {"text": ...} or {"files": [{"path", "name"}]}. Null if nothing. */
    private fun takeShared(result: MethodChannel.Result) {
        val shared = intent
        val isShare = shared?.action == Intent.ACTION_SEND || shared?.action == Intent.ACTION_SEND_MULTIPLE
        // Reopening from the recent apps list delivers the old share again
        if (!isShare || shared.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return result.success(null)
        intent = Intent(Intent.ACTION_MAIN)

        // Only content from other apps: a file path or our own provider could point at private data
        val uris = (if (shared.action == Intent.ACTION_SEND) {
            listOfNotNull(IntentCompat.getParcelableExtra(shared, Intent.EXTRA_STREAM, Uri::class.java))
        } else {
            IntentCompat.getParcelableArrayListExtra(shared, Intent.EXTRA_STREAM, Uri::class.java).orEmpty()
        }).filter { it.scheme == "content" && it.authority?.contains(packageName) == false }
        if (uris.isEmpty()) return result.success(mapOf("text" to (shared.getStringExtra(Intent.EXTRA_TEXT) ?: "")))

        thread {
            try {
                val files = uris.mapIndexed { i, uri ->
                    val target = File(cacheDir, "shared-${System.nanoTime()}-$i")
                    contentResolver.openInputStream(uri)!!.use { input -> target.outputStream().use { input.copyTo(it) } }
                    mapOf("path" to target.path, "name" to (nameOf(uri) ?: "Shared file"))
                }
                runOnUiThread { result.success(mapOf("files" to files)) }
            } catch (e: Exception) {
                runOnUiThread { result.error("share_failed", e.message, null) }
            }
        }
    }

    private fun nameOf(uri: Uri): String? =
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null }

    @androidx.annotation.RequiresApi(Build.VERSION_CODES.Q)
    private fun saveToDownloads(path: String, name: String, type: String?) {
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            put(MediaStore.Downloads.MIME_TYPE, type ?: "application/octet-stream")
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: error("No storage available")
        try {
            contentResolver.openOutputStream(uri)!!.use { out -> File(path).inputStream().use { it.copyTo(out) } }
            contentResolver.update(uri, ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }, null, null)
        } catch (e: Exception) {
            contentResolver.delete(uri, null, null)
            throw e
        }
    }
}
