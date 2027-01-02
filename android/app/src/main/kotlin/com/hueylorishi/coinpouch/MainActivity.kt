package com.hueylorishi.coinpouch

import android.Manifest
import android.app.AlarmManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.UUID

/**
 * Main Flutter activity for CoinPouch (`com.hueylorishi.coinpouch`).
 *
 * - Extends [FlutterFragmentActivity] as required by `local_auth` biometric prompts.
 * - Exposes a lightweight Android Share Intent bridge (`com.hueylorishi.coinpouch/share_intent` and
 *   `com.hueylorishi.coinpouch/share_intent_events`) for `ACTION_SEND` and `ACTION_SEND_MULTIPLE`
 *   incoming image MIME types, PDF e-invoices (`application/pdf`), and CSV/XLSX bill
 *   statements (plus `.xls` / `.zip` so Flutter can surface friendly guidance), avoiding
 *   third-party share-intent plugin incompatibilities on Flutter 3.50 / AGP 9.
 * - Exposes an offline streaming Mandarin ASR bridge (`com.hueylorishi.coinpouch/speech_input` and
 *   `com.hueylorishi.coinpouch/speech_input_events`) backed by [OfflineVoiceRecognizer] (sherpa-onnx)
 *   for 100% on-device voice bookkeeping without OEM RecognitionService dependencies.
 */
class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val VOICE_LOG_TAG = "CoinPouchVoice"
        private const val PERMISSIONS_LOG_TAG = "CoinPouchPermissions"
        private const val SHARE_METHOD_CHANNEL = "com.hueylorishi.coinpouch/share_intent"
        private const val SHARE_EVENT_CHANNEL = "com.hueylorishi.coinpouch/share_intent_events"
        private const val SPEECH_METHOD_CHANNEL = "com.hueylorishi.coinpouch/speech_input"
        private const val SPEECH_EVENT_CHANNEL = "com.hueylorishi.coinpouch/speech_input_events"
        private const val PERMISSIONS_METHOD_CHANNEL = "com.hueylorishi.coinpouch/permissions"
        private const val SPEECH_PERMISSION_REQUEST_CODE = 9302
        private const val PERMISSION_REQ_MICROPHONE = 9311
        private const val PERMISSION_REQ_CAMERA = 9312
        private const val PERMISSION_REQ_NOTIFICATIONS = 9313
        private const val SHARED_INBOX_DIR = "shared_inbox"

        private val BILL_MIME_TYPES = setOf(
            "text/csv",
            "text/comma-separated-values",
            "application/csv",
            "application/x-csv",
            "text/x-csv",
            "text/x-comma-separated-values",
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            "application/vnd.ms-excel",
            "application/zip",
            "application/x-zip-compressed",
        )

        private val SUPPORTED_EXTENSIONS = setOf(
            ".jpg",
            ".jpeg",
            ".png",
            ".webp",
            ".heic",
            ".heif",
            ".bmp",
            ".gif",
            ".pdf",
            ".csv",
            ".tsv",
            ".xlsx",
            ".xls",
            ".zip",
        )
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var initialSharedFiles: List<Map<String, String>> = emptyList()
    private var eventSink: EventChannel.EventSink? = null
    private var speechEventSink: EventChannel.EventSink? = null
    private var offlineVoiceRecognizer: OfflineVoiceRecognizer? = null

    private var pendingStartSessionResult: MethodChannel.Result? = null
    private var pendingLegacyListenResult: MethodChannel.Result? = null
    private var awaitingSpeechPermissionForLegacy: Boolean = false
    private var pendingPermissionResult: MethodChannel.Result? = null

    private fun getOrCreateOfflineVoiceRecognizer(): OfflineVoiceRecognizer {
        return offlineVoiceRecognizer ?: OfflineVoiceRecognizer(applicationContext) { event ->
            runOnMain {
                speechEventSink?.success(event)
            }
        }.also {
            offlineVoiceRecognizer = it
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val extracted = extractSharedFiles(intent)
        if (extracted.isNotEmpty()) {
            initialSharedFiles = extracted
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SHARE_METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialSharedFiles" -> {
                    val payload = initialSharedFiles
                    initialSharedFiles = emptyList()
                    result.success(payload)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SHARE_EVENT_CHANNEL,
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                }
            },
        )

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SPEECH_EVENT_CHANNEL,
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    speechEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    speechEventSink = null
                }
            },
        )

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SPEECH_METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkAvailability" -> {
                    val hasPermission = hasRecordAudioPermission()
                    Log.i(
                        VOICE_LOG_TAG,
                        "checkAvailability available=true hasPermission=$hasPermission isOfflineEngine=true",
                    )
                    result.success(
                        mapOf(
                            "available" to true,
                            "hasPermission" to hasPermission,
                            "hasRecognitionService" to true,
                            "hasRecognizerActivity" to false,
                            "isOfflineEngine" to true,
                        ),
                    )
                }
                "startSession" -> {
                    handleStartSessionRequest(result)
                }
                "restartSession" -> {
                    runOnMain {
                        if (!hasRecordAudioPermission()) {
                            result.error("PERMISSION_DENIED", "RECORD_AUDIO denied", null)
                            return@runOnMain
                        }
                        Log.i(VOICE_LOG_TAG, "restartSession")
                        getOrCreateOfflineVoiceRecognizer().restartListening()
                        result.success(null)
                    }
                }
                "finishSession" -> {
                    runOnMain {
                        Log.i(VOICE_LOG_TAG, "finishSession")
                        val recognizer = offlineVoiceRecognizer
                        if (recognizer == null) {
                            resolveLegacyListenSuccess(null)
                            result.success(null)
                            return@runOnMain
                        }
                        recognizer.finishListening { text ->
                            runOnMain {
                                resolveLegacyListenSuccess(text)
                                result.success(text)
                            }
                        }
                    }
                }
                "cancelListen" -> {
                    runOnMain {
                        Log.i(VOICE_LOG_TAG, "cancelListen")
                        offlineVoiceRecognizer?.cancelListening()
                        resolvePendingStartSessionSuccess("cancelled")
                        resolveLegacyListenSuccess(null)
                        result.success(null)
                    }
                }
                "openVoiceSettings" -> {
                    result.success(openVoiceSettings())
                }
                "listen" -> {
                    handleLegacyListenRequest(result)
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            PERMISSIONS_METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "checkPermissions" -> {
                    result.success(currentPermissionsMap())
                }
                "requestPermission" -> {
                    val permission = call.argument<String>("permission")
                    handlePermissionRequest(permission, result)
                }
                "openAppSettings" -> {
                    result.success(openAppSettings())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun runOnMain(action: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            action()
        } else {
            mainHandler.post(action)
        }
    }

    private fun hasRecordAudioPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasCameraPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.CAMERA,
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasNotificationsPermission(): Boolean {
        val enabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
        val runtimeGranted = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
        return enabled && runtimeGranted
    }

    private fun hasExactAlarmPermission(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.ALARM_SERVICE) as? AlarmManager)
                ?.canScheduleExactAlarms() == true
        } else {
            true
        }
    }

    private fun currentPermissionsMap(): Map<String, Boolean> {
        return mapOf(
            "microphone" to hasRecordAudioPermission(),
            "camera" to hasCameraPermission(),
            "notifications" to hasNotificationsPermission(),
            "exactAlarm" to hasExactAlarmPermission(),
        )
    }

    private fun openAppSettings(): Boolean {
        val appDetailsIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:$packageName")
        }
        return try {
            startActivity(appDetailsIntent)
            true
        } catch (e: Exception) {
            Log.w(PERMISSIONS_LOG_TAG, "Failed to open app details settings: ${e.message}")
            false
        }
    }

    private fun openAppNotificationSettings(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val notifIntent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            }
            try {
                startActivity(notifIntent)
                return true
            } catch (e: Exception) {
                Log.w(PERMISSIONS_LOG_TAG, "Failed to open notification settings: ${e.message}")
            }
        }
        return openAppSettings()
    }

    private fun resolvePendingPermissionResult() {
        val pending = pendingPermissionResult ?: return
        pendingPermissionResult = null
        pending.success(currentPermissionsMap())
    }

    private fun handlePermissionRequest(permission: String?, result: MethodChannel.Result) {
        runOnMain {
            when (permission) {
                "microphone" -> {
                    if (hasRecordAudioPermission()) {
                        result.success(currentPermissionsMap())
                        return@runOnMain
                    }
                    resolvePendingPermissionResult()
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.RECORD_AUDIO),
                        PERMISSION_REQ_MICROPHONE,
                    )
                }
                "camera" -> {
                    if (hasCameraPermission()) {
                        result.success(currentPermissionsMap())
                        return@runOnMain
                    }
                    resolvePendingPermissionResult()
                    pendingPermissionResult = result
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.CAMERA),
                        PERMISSION_REQ_CAMERA,
                    )
                }
                "notifications" -> {
                    if (hasNotificationsPermission()) {
                        result.success(currentPermissionsMap())
                        return@runOnMain
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        val runtimeGranted = ContextCompat.checkSelfPermission(
                            this,
                            Manifest.permission.POST_NOTIFICATIONS,
                        ) == PackageManager.PERMISSION_GRANTED
                        if (!runtimeGranted) {
                            resolvePendingPermissionResult()
                            pendingPermissionResult = result
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                                PERMISSION_REQ_NOTIFICATIONS,
                            )
                            return@runOnMain
                        }
                    }
                    if (!NotificationManagerCompat.from(this).areNotificationsEnabled()) {
                        openAppNotificationSettings()
                    }
                    result.success(currentPermissionsMap())
                }
                "exactAlarm" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !hasExactAlarmPermission()) {
                        val exactAlarmIntent = Intent(
                            Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                            Uri.parse("package:$packageName"),
                        )
                        try {
                            startActivity(exactAlarmIntent)
                        } catch (e: Exception) {
                            Log.w(
                                PERMISSIONS_LOG_TAG,
                                "Failed to open exact alarm settings, falling back: ${e.message}",
                            )
                            openAppSettings()
                        }
                    }
                    result.success(currentPermissionsMap())
                }
                else -> {
                    result.error(
                        "INVALID_ARGUMENT",
                        "Unsupported permission: $permission",
                        null,
                    )
                }
            }
        }
    }

    private fun openVoiceSettings(): Boolean {
        val appDetailsIntent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.parse("package:$packageName")
        }
        try {
            startActivity(appDetailsIntent)
            return true
        } catch (e: Exception) {
            Log.w(VOICE_LOG_TAG, "Failed to open app details settings: ${e.message}")
        }

        val voiceInputIntent = Intent(Settings.ACTION_VOICE_INPUT_SETTINGS)
        return try {
            startActivity(voiceInputIntent)
            true
        } catch (e: Exception) {
            Log.w(VOICE_LOG_TAG, "Failed to open voice input settings: ${e.message}")
            false
        }
    }

    private fun handleStartSessionRequest(result: MethodChannel.Result) {
        runOnMain {
            resolvePendingStartSessionSuccess("cancelled")
            if (!hasRecordAudioPermission()) {
                Log.i(VOICE_LOG_TAG, "startSession: RECORD_AUDIO not granted, requesting permission")
                pendingStartSessionResult = result
                awaitingSpeechPermissionForLegacy = false
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.RECORD_AUDIO),
                    SPEECH_PERMISSION_REQUEST_CODE,
                )
                return@runOnMain
            }

            Log.i(VOICE_LOG_TAG, "startSession: starting offline recognizer")
            getOrCreateOfflineVoiceRecognizer().startListening()
            result.success("ok")
        }
    }

    private fun handleLegacyListenRequest(result: MethodChannel.Result) {
        runOnMain {
            resolveLegacyListenSuccess(null)
            if (!hasRecordAudioPermission()) {
                Log.i(VOICE_LOG_TAG, "listen: RECORD_AUDIO not granted, requesting permission")
                pendingLegacyListenResult = result
                awaitingSpeechPermissionForLegacy = true
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.RECORD_AUDIO),
                    SPEECH_PERMISSION_REQUEST_CODE,
                )
                return@runOnMain
            }

            Log.i(VOICE_LOG_TAG, "listen: starting offline recognizer (awaiting finishSession or cancelListen)")
            pendingLegacyListenResult = result
            getOrCreateOfflineVoiceRecognizer().startListening()
        }
    }

    private fun resolvePendingStartSessionSuccess(value: String?) {
        val pending = pendingStartSessionResult ?: return
        pendingStartSessionResult = null
        pending.success(value)
    }

    private fun resolvePendingStartSessionError(code: String, message: String) {
        val pending = pendingStartSessionResult ?: return
        pendingStartSessionResult = null
        pending.error(code, message, null)
    }

    private fun resolveLegacyListenSuccess(value: String?) {
        val pending = pendingLegacyListenResult ?: return
        pendingLegacyListenResult = null
        awaitingSpeechPermissionForLegacy = false
        pending.success(value)
    }

    private fun resolveLegacyListenError(code: String, message: String) {
        val pending = pendingLegacyListenResult ?: return
        pendingLegacyListenResult = null
        awaitingSpeechPermissionForLegacy = false
        pending.error(code, message, null)
    }

    @Suppress("DEPRECATION")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == SPEECH_PERMISSION_REQUEST_CODE) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            Log.i(VOICE_LOG_TAG, "onRequestPermissionsResult RECORD_AUDIO granted=$granted")

            runOnMain {
                if (pendingStartSessionResult != null) {
                    if (granted) {
                        getOrCreateOfflineVoiceRecognizer().startListening()
                        resolvePendingStartSessionSuccess("ok")
                    } else {
                        resolvePendingStartSessionError("PERMISSION_DENIED", "RECORD_AUDIO denied")
                    }
                } else if (awaitingSpeechPermissionForLegacy && pendingLegacyListenResult != null) {
                    awaitingSpeechPermissionForLegacy = false
                    if (granted) {
                        getOrCreateOfflineVoiceRecognizer().startListening()
                    } else {
                        resolveLegacyListenError("PERMISSION_DENIED", "RECORD_AUDIO denied")
                    }
                }
            }
            return
        }
        if (requestCode == PERMISSION_REQ_MICROPHONE ||
            requestCode == PERMISSION_REQ_CAMERA ||
            requestCode == PERMISSION_REQ_NOTIFICATIONS
        ) {
            runOnMain {
                resolvePendingPermissionResult()
            }
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        resolvePendingPermissionResult()
        resolvePendingStartSessionSuccess("cancelled")
        resolveLegacyListenSuccess(null)
        offlineVoiceRecognizer?.release()
        offlineVoiceRecognizer = null
        speechEventSink = null
        super.onDestroy()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val extracted = extractSharedFiles(intent)
        if (extracted.isNotEmpty()) {
            val sink = eventSink
            if (sink != null) {
                sink.success(extracted)
            } else {
                initialSharedFiles = extracted
            }
        }
    }

    private fun extractSharedFiles(intent: Intent?): List<Map<String, String>> {
        if (intent == null) return emptyList()
        val action = intent.action ?: return emptyList()
        if (action != Intent.ACTION_SEND && action != Intent.ACTION_SEND_MULTIPLE) {
            return emptyList()
        }

        val uris = mutableListOf<Uri>()
        when (action) {
            Intent.ACTION_SEND -> {
                val uri = getParcelableExtraCompat(intent, Intent.EXTRA_STREAM)
                if (uri != null) {
                    uris.add(uri)
                }
            }
            Intent.ACTION_SEND_MULTIPLE -> {
                val list = getParcelableArrayListExtraCompat(intent, Intent.EXTRA_STREAM)
                if (list != null) {
                    uris.addAll(list)
                }
            }
        }

        if (uris.isEmpty()) return emptyList()

        val inboxDir = File(cacheDir, SHARED_INBOX_DIR)
        if (!inboxDir.exists()) {
            inboxDir.mkdirs()
        }

        val results = mutableListOf<Map<String, String>>()
        for (uri in uris) {
            val copied = copyUriToInbox(uri, intent.type, inboxDir)
            if (copied != null) {
                results.add(copied)
            }
        }
        return results
    }

    private fun copyUriToInbox(
        uri: Uri,
        fallbackMimeType: String?,
        inboxDir: File,
    ): Map<String, String>? {
        return try {
            val resolvedMime = contentResolver.getType(uri)
                ?: fallbackMimeType
                ?: "application/octet-stream"
            val originalName = queryDisplayName(uri) ?: defaultFileNameForMime(resolvedMime)
            if (!isSupportedSharedAttachment(resolvedMime, originalName)) {
                return null
            }

            val safeName = sanitizeFilename(originalName, resolvedMime)
            val targetFile = File(inboxDir, "${UUID.randomUUID()}_$safeName")

            contentResolver.openInputStream(uri)?.use { input ->
                FileOutputStream(targetFile).use { output ->
                    input.copyTo(output)
                }
            } ?: return null

            mapOf(
                "path" to targetFile.absolutePath,
                "mimeType" to resolvedMime,
                "originalName" to originalName,
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun isSupportedSharedAttachment(mimeType: String, originalName: String): Boolean {
        val normalizedMime = mimeType.substringBefore(';').trim().lowercase()
        val lowerName = originalName.lowercase()

        if (normalizedMime.startsWith("image/") ||
            normalizedMime == "application/pdf" ||
            normalizedMime in BILL_MIME_TYPES
        ) {
            return true
        }

        if (SUPPORTED_EXTENSIONS.any { lowerName.endsWith(it) }) {
            return true
        }

        // Many Chinese Android apps share CSV bills as text/plain (with .csv, .txt, or no ext).
        if (normalizedMime == "text/plain") {
            return lowerName.endsWith(".csv") ||
                lowerName.endsWith(".tsv") ||
                lowerName.endsWith(".txt") ||
                !lowerName.contains('.')
        }

        return false
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) cursor.getString(idx) else null
                    } else {
                        null
                    }
                }
        } catch (_: Exception) {
            null
        }
    }

    private fun defaultFileNameForMime(mimeType: String): String {
        val normalizedMime = mimeType.substringBefore(';').trim().lowercase()
        return when {
            normalizedMime == "application/pdf" -> "shared_invoice.pdf"
            normalizedMime.startsWith("image/") -> "shared_receipt.jpg"
            normalizedMime in setOf(
                "text/csv",
                "text/comma-separated-values",
                "application/csv",
                "application/x-csv",
                "text/x-csv",
                "text/x-comma-separated-values",
                "text/plain",
            ) -> "shared_bill.csv"
            normalizedMime == "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" ->
                "shared_bill.xlsx"
            normalizedMime == "application/vnd.ms-excel" -> "shared_bill.xls"
            normalizedMime in setOf("application/zip", "application/x-zip-compressed") ->
                "shared_bill.zip"
            else -> "shared_attachment.bin"
        }
    }

    private fun sanitizeFilename(name: String, mimeType: String): String {
        val dotIndex = name.lastIndexOf('.')
        val rawStem = if (dotIndex > 0) name.substring(0, dotIndex) else name
        val rawExt = if (dotIndex > 0 && dotIndex < name.length - 1) {
            name.substring(dotIndex).lowercase()
        } else {
            val fallback = defaultFileNameForMime(mimeType)
            val fallbackDot = fallback.lastIndexOf('.')
            if (fallbackDot >= 0) fallback.substring(fallbackDot) else ""
        }

        val cleanStem = rawStem
            .replace(Regex("[^A-Za-z0-9_-]"), "_")
            .trim('_')
            .ifBlank { "attachment" }
            .take(64)
        val cleanExt = rawExt.replace(Regex("[^A-Za-z0-9.]"), "").take(12)
        return "$cleanStem$cleanExt"
    }

    @Suppress("DEPRECATION")
    private fun getParcelableExtraCompat(intent: Intent, name: String): Uri? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(name, Uri::class.java)
        } else {
            intent.getParcelableExtra(name)
        }
    }

    @Suppress("DEPRECATION")
    private fun getParcelableArrayListExtraCompat(intent: Intent, name: String): ArrayList<Uri>? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableArrayListExtra(name, Uri::class.java)
        } else {
            intent.getParcelableArrayListExtra(name)
        }
    }
}
