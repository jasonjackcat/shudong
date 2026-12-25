package chat.fluffy.fluffychat

import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor.DartEntrypoint

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.app.Notification
import android.app.NotificationManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.telecom.CallAudioState
import com.hiennv.flutter_callkit_incoming.CallkitConnection
import android.webkit.MimeTypeMap
import java.io.File
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        prepareSharedFiles(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        prepareSharedFiles(intent)
        super.onNewIntent(intent)
    }

    // Wumii: copies files shared from other apps into our own cache before the
    // share plugin sees them. The plugin opens files from the "Files" app by
    // their path, which Android does not allow, and crashes the app when a
    // file can not be read.
    private fun prepareSharedFiles(intent: Intent?) {
        if (intent == null) return
        if (intent.action != Intent.ACTION_SEND && intent.action != Intent.ACTION_SEND_MULTIPLE) return
        // Reopened from the recent apps list: that share was handled already.
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) {
            intent.action = Intent.ACTION_MAIN
            return
        }
        @Suppress("DEPRECATION")
        val uris: List<Uri> = if (intent.action == Intent.ACTION_SEND) {
            listOfNotNull(intent.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
        } else {
            intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM).orEmpty()
        }
        if (uris.isEmpty()) return

        val folder = File(cacheDir, "wumii_shared")
        val dayAgo = System.currentTimeMillis() - 86_400_000
        folder.listFiles()?.filter { it.lastModified() < dayAgo }?.forEach { it.deleteRecursively() }

        val copies = ArrayList(uris.mapIndexedNotNull { i, uri -> copySharedFile(uri, folder, i) })
        when {
            intent.action == Intent.ACTION_SEND_MULTIPLE && copies.isNotEmpty() ->
                intent.putParcelableArrayListExtra(Intent.EXTRA_STREAM, copies)
            copies.isNotEmpty() -> intent.putExtra(Intent.EXTRA_STREAM, copies.first())
            // Nothing readable, but there may still be text to share.
            intent.action == Intent.ACTION_SEND && intent.hasExtra(Intent.EXTRA_TEXT) ->
                intent.removeExtra(Intent.EXTRA_STREAM)
            else -> intent.action = Intent.ACTION_MAIN
        }
    }

    private fun copySharedFile(uri: Uri, folder: File, index: Int): Uri? = try {
        // Only content from other apps, never a path into our own files.
        require(uri.scheme == "content")
        var name = contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }
            ?.let { File(it).name }
            ?.takeIf { it.isNotBlank() && it != "." && it != ".." } ?: "file"
        if (!name.contains('.')) {
            MimeTypeMap.getSingleton().getExtensionFromMimeType(contentResolver.getType(uri))
                ?.let { name = "$name.$it" }
        }
        val target = File(File(folder, "${System.currentTimeMillis()}_$index").apply { mkdirs() }, name)
        contentResolver.openInputStream(uri)!!.use { input ->
            target.outputStream().use { input.copyTo(it) }
        }
        Uri.fromFile(target)
    } catch (e: Exception) {
        android.util.Log.w("Wumii", "Unable to read a shared file", e)
        null
    }


    // Wumii: opening the app (from the icon, not only by tapping the
    // notification) clears the message notifications, the way LINE does.
    // Done here as well as in Dart, because the Dart side does not always get
    // the "resumed" signal when a push started the app in the background.
    // Only message notifications: an incoming-call notification stays.
    override fun onResume() {
        super.onResume()
        try {
            val nm = getSystemService(NotificationManager::class.java) ?: return
            for (sbn in nm.activeNotifications) {
                if (sbn.notification.category == Notification.CATEGORY_MESSAGE) {
                    nm.cancel(sbn.tag, sbn.id)
                }
            }
        } catch (e: Exception) {
            // Never let this stop the app from opening.
        }
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine? {
        return provideEngine(getApplicationContext())
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        // do nothing, because the engine was been configured in provideEngine
    }

    // Prevent Flutter engine gets destroyed on back button close.
    override fun createFlutterFragment(): FlutterFragment =
        super.createFlutterFragment().apply {
            arguments?.putBoolean("destroy_engine_with_fragment", false)
        }

    companion object {
        var engine: FlutterEngine? = null
        fun provideEngine(context: Context): FlutterEngine {
            engine?.let { return it }
            // Wumii: emulators on PCs (x86) emulate Vulkan badly: the screen
            // turns half black or freezes. Use the older Skia (OpenGL) renderer
            // there instead ("--impeller-backend" is ignored in release builds).
            // Real phones (ARM) keep the default.
            val isX86 = Build.SUPPORTED_ABIS.firstOrNull()?.startsWith("x86") == true
            val engineArgs = if (isX86) arrayOf("--enable-impeller=false") else emptyArray()
            val eng = FlutterEngine(context, engineArgs, true, false)
            engine = eng
            registerDownloadsChannel(eng, context.applicationContext)
            registerCrashChannel(eng, context.applicationContext)
            registerCallAudioChannel(eng, context.applicationContext)
            installCrashCatcher(context.applicationContext)
            return eng
        }

        // Wumii: an answered call is a self-managed Android Telecom call
        // (flutter_callkit_incoming). Telecom routes such a voice call to the
        // earpiece when it becomes active, which overrides the loudspeaker
        // that the call screen asked for, so the person who answered heard
        // the other side much quieter than the caller did. The plugin's own
        // "setAudioRoute" does nothing on Android, so route it here.
        // Wumii: turns the screen off while the phone is held at the ear
        // during a voice call on the earpiece, so the cheek cannot press
        // buttons (like a normal phone call).
        private var proximityLock: PowerManager.WakeLock? = null

        private fun setProximityScreenOff(context: Context, on: Boolean) {
            if (on) {
                if (proximityLock?.isHeld == true) return
                val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
                if (!pm.isWakeLockLevelSupported(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK)) return
                proximityLock = pm.newWakeLock(
                    PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK, "wumii:call_proximity"
                ).apply {
                    setReferenceCounted(false)
                    // Safety net in case the call screen never turns it off.
                    acquire(4 * 60 * 60 * 1000L)
                }
            } else {
                proximityLock?.let {
                    if (it.isHeld) it.release(PowerManager.RELEASE_FLAG_WAIT_FOR_NO_PROXIMITY)
                }
                proximityLock = null
            }
        }

        private fun registerCallAudioChannel(eng: FlutterEngine, context: Context) {
            MethodChannel(eng.dartExecutor.binaryMessenger, "com.jasonjackcat.wumii/call_audio")
                .setMethodCallHandler { call, result ->
                    if (call.method == "setProximityScreenOff") {
                        try {
                            setProximityScreenOff(context, call.argument<Boolean>("on") ?: false)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                        return@setMethodCallHandler
                    }
                    if (call.method != "setSpeaker" || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                    val callId = call.argument<String>("callId")
                    val on = call.argument<Boolean>("on") ?: true
                    val onlyFromEarpiece = call.argument<Boolean>("onlyFromEarpiece") ?: false
                    try {
                        val conn = callId?.let { CallkitConnection.find(it) }
                        if (conn == null) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        @Suppress("DEPRECATION")
                        val route = conn.callAudioState?.route
                        if (onlyFromEarpiece && route != null && route != CallAudioState.ROUTE_EARPIECE) {
                            // A headset, Bluetooth or the loudspeaker is already in use.
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        @Suppress("DEPRECATION")
                        conn.setAudioRoute(
                            if (on) CallAudioState.ROUTE_SPEAKER else CallAudioState.ROUTE_WIRED_OR_EARPIECE
                        )
                        result.success(true)
                    } catch (e: Exception) {
                        result.success(false)
                    }
                }
        }

        // Wumii: saves a small text file (the recovery key) into the public
        // "Download/Wumii" folder, so it is still there after the app is removed.
        private fun registerDownloadsChannel(eng: FlutterEngine, context: Context) {
            MethodChannel(eng.dartExecutor.binaryMessenger, "com.jasonjackcat.wumii/downloads")
                .setMethodCallHandler { call, result ->
                    if (call.method != "saveText") {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                    val name = call.argument<String>("name")
                    val text = call.argument<String>("text")
                    if (name == null || text == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    try {
                        val values = ContentValues().apply {
                            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
                            put(MediaStore.MediaColumns.MIME_TYPE, "text/plain")
                            put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Wumii")
                        }
                        val resolver = context.contentResolver
                        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                        if (uri == null) {
                            result.success(null)
                            return@setMethodCallHandler
                        }
                        resolver.openOutputStream(uri)?.use { it.write(text.toByteArray(Charsets.UTF_8)) }
                        result.success(Environment.DIRECTORY_DOWNLOADS + "/Wumii/" + name)
                    } catch (e: Exception) {
                        result.success(null)
                    }
                }
        }

        private const val JAVA_CRASH_FILE = "wumii_java_crash.txt"
        private var crashCatcherInstalled = false

        // Wumii: when the app crashes in Java/Kotlin code, write the error and
        // its stack trace to a file first, so the next crash report can say
        // what went wrong (Android itself only records "crash").
        fun installCrashCatcher(context: Context) {
            if (crashCatcherInstalled) return
            crashCatcherInstalled = true
            val previous = Thread.getDefaultUncaughtExceptionHandler()
            Thread.setDefaultUncaughtExceptionHandler { thread, error ->
                try {
                    val text = StringBuilder()
                        .append(android.os.Process.myPid()).append(' ')
                        .append(System.currentTimeMillis()).append('\n')
                        .append("thread: ").append(thread.name).append('\n')
                        .append(android.util.Log.getStackTraceString(error))
                        .toString()
                    java.io.File(context.filesDir, JAVA_CRASH_FILE)
                        .writeText(text.take(12000), Charsets.UTF_8)
                } catch (_: Throwable) {
                }
                previous?.uncaughtException(thread, error)
            }
        }

        private fun readJavaCrash(context: Context, pid: Int, crashTime: Long): String? {
            return try {
                val file = java.io.File(context.filesDir, JAVA_CRASH_FILE)
                if (!file.exists()) return null
                val text = file.readText(Charsets.UTF_8)
                val header = text.substringBefore('\n').split(' ')
                val writtenPid = header.getOrNull(0)?.toIntOrNull() ?: return null
                val written = header.getOrNull(1)?.toLongOrNull() ?: return null
                // Only use it if it belongs to this crash: same process, and
                // written before Android recorded the end of that process
                // (which can be much later when a crash dialog was shown).
                if (writtenPid != pid) return null
                if (written > crashTime + 5_000 || crashTime - written > 86_400_000) return null
                text.substringAfter('\n')
            } catch (_: Exception) {
                null
            }
        }

        // Readable text pieces of a native crash record (it is binary data):
        // the abort message and the names of the functions in the backtrace.
        private fun printableStrings(bytes: ByteArray, n: Int): String {
            val out = StringBuilder()
            val run = StringBuilder()
            fun flush() {
                if (run.length >= 6) out.append(run).append('\n')
                run.setLength(0)
            }
            for (i in 0 until n) {
                val c = bytes[i].toInt() and 0xff
                if (c in 0x20..0x7e) run.append(c.toChar()) else flush()
                if (out.length > 6000) break
            }
            flush()
            return out.toString()
        }

        // Wumii: tells the app why its process ended the last times (crash,
        // native crash, "not responding", ...), so it can send a crash report
        // after it is opened again. Android 11+ only.
        private fun registerCrashChannel(eng: FlutterEngine, context: Context) {
            MethodChannel(eng.dartExecutor.binaryMessenger, "com.jasonjackcat.wumii/crash")
                .setMethodCallHandler { call, result ->
                    if (call.method != "getExitReasons") {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
                        result.success(emptyList<Map<String, Any?>>())
                        return@setMethodCallHandler
                    }
                    try {
                        val since = (call.argument<Number>("since") ?: 0).toLong()
                        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                        val infos = am.getHistoricalProcessExitReasons(context.packageName, 0, 10)
                        result.success(infos.filter { it.timestamp > since }.map { exitInfoToMap(context, it) })
                    } catch (e: Exception) {
                        result.success(emptyList<Map<String, Any?>>())
                    }
                }
        }

        private fun exitInfoToMap(context: Context, info: ApplicationExitInfo): Map<String, Any?> {
            val reason = when (info.reason) {
                ApplicationExitInfo.REASON_CRASH -> "crash"
                ApplicationExitInfo.REASON_CRASH_NATIVE -> "crash_native"
                ApplicationExitInfo.REASON_ANR -> "anr"
                ApplicationExitInfo.REASON_INITIALIZATION_FAILURE -> "initialization_failure"
                ApplicationExitInfo.REASON_LOW_MEMORY -> "low_memory"
                ApplicationExitInfo.REASON_EXIT_SELF -> "exit_self"
                ApplicationExitInfo.REASON_SIGNALED -> "signaled"
                ApplicationExitInfo.REASON_USER_REQUESTED -> "user_requested"
                ApplicationExitInfo.REASON_USER_STOPPED -> "user_stopped"
                ApplicationExitInfo.REASON_OTHER -> "other"
                else -> "reason_${info.reason}"
            }
            var trace: String? = null
            try {
                when (info.reason) {
                    ApplicationExitInfo.REASON_CRASH ->
                        trace = readJavaCrash(context, info.pid, info.timestamp)
                    ApplicationExitInfo.REASON_ANR, ApplicationExitInfo.REASON_CRASH_NATIVE ->
                        info.traceInputStream?.use { stream ->
                            val buf = ByteArray(64000)
                            var n = 0
                            while (n < buf.size) {
                                val r = stream.read(buf, n, buf.size - n)
                                if (r <= 0) break
                                n += r
                            }
                            trace = if (info.reason == ApplicationExitInfo.REASON_ANR) {
                                String(buf, 0, minOf(n, 8000), Charsets.UTF_8)
                            } else {
                                printableStrings(buf, n)
                            }
                        }
                }
            } catch (e: Exception) {
                trace = null
            }
            return mapOf(
                "timestamp" to info.timestamp,
                "reason" to reason,
                "description" to info.description,
                "process" to info.processName,
                "importance" to info.importance,
                "status" to info.status,
                "trace" to trace,
            )
        }

        // Make push services run in the same engine.
        // https://codeberg.org/UnifiedPush/flutter-connector/src/branch/main/unifiedpush_android/android/src/main/kotlin/org/unifiedpush/flutter/connector/UnifiedPushService.kt#L17-L32
        fun provideRunningEngine(context: Context): FlutterEngine {
            var eng = engine
            if (eng == null) {
                eng = provideEngine(context)
                eng.getLocalizationPlugin().sendLocalesToFlutter(
                    context.getResources().getConfiguration())
                eng.getDartExecutor().executeDartEntrypoint(
                    DartEntrypoint.createDefault())
            }
            return eng
        }
    }
}
