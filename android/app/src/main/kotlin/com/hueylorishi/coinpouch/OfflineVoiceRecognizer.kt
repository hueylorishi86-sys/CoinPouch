package com.hueylorishi.coinpouch

import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import com.k2fsa.sherpa.onnx.FeatureConfig
import com.k2fsa.sherpa.onnx.OnlineModelConfig
import com.k2fsa.sherpa.onnx.OnlineRecognizer
import com.k2fsa.sherpa.onnx.OnlineRecognizerConfig
import com.k2fsa.sherpa.onnx.OnlineStream
import com.k2fsa.sherpa.onnx.OnlineZipformer2CtcModelConfig
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicLong
import kotlin.math.min
import kotlin.math.sqrt

/**
 * Offline streaming Mandarin ASR engine backed by Apache-2.0 k2-fsa sherpa-onnx.
 *
 * Uses a cached [OnlineRecognizer] configured with the quantized streaming Zipformer2 CTC
 * Mandarin model bundled under assets/asr/zh_ctc so subsequent sessions start in under 20 ms
 * without any network call or OEM SpeechRecognizer dependency.
 */
class OfflineVoiceRecognizer(
    context: Context,
    private val onEvent: (Map<String, Any?>) -> Unit,
) {
    companion object {
        private const val TAG = "CoinPouchVoice"
        private const val SAMPLE_RATE = 16000
        private const val FEATURE_DIM = 80
        private const val NUM_THREADS = 2
        private const val MIN_BUFFER_SHORTS = 3200
        private const val READ_CHUNK_SHORTS = 1600
        private const val TAIL_SILENCE_SAMPLES = 5600 // 0.35s at 16 kHz
        private const val RMS_THROTTLE_MS = 100L
        private const val ASSET_MODEL_PATH = "asr/zh_ctc/model.int8.onnx"
        private const val ASSET_TOKENS_PATH = "asr/zh_ctc/tokens.txt"
        private const val LOCAL_MODEL_DIR = "asr/zh_ctc"
    }

    private val appContext: Context = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val asrExecutor: ExecutorService = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "CoinPouchOfflineAsr").apply {
            isDaemon = true
        }
    }

    private val sessionSeq = AtomicLong(0L)
    private val activeSessionId = AtomicLong(0L)
    private val shouldFinishSession = AtomicBoolean(false)
    private val released = AtomicBoolean(false)

    private val stateLock = Any()
    private var pendingFinishSessionId: Long = 0L
    private var pendingFinishCallback: ((String?) -> Unit)? = null

    private val recordLock = Any()
    private var activeAudioRecord: AudioRecord? = null

    // Owned exclusively by asrExecutor once created.
    private var cachedRecognizer: OnlineRecognizer? = null

    fun startListening() {
        if (released.get()) {
            Log.w(TAG, "startListening ignored: recognizer already released")
            return
        }
        val oldCallback = clearPendingFinishCallback()
        oldCallback?.let { deliverCompletion(it, null) }

        val sessionId = sessionSeq.incrementAndGet()
        activeSessionId.set(sessionId)
        shouldFinishSession.set(false)
        stopActiveAudioRecord()

        Log.i(TAG, "startListening session=$sessionId")
        asrExecutor.execute {
            runSession(sessionId)
        }
    }

    fun restartListening() {
        if (released.get()) {
            Log.w(TAG, "restartListening ignored: recognizer already released")
            return
        }
        val oldCallback = clearPendingFinishCallback()
        oldCallback?.let { deliverCompletion(it, null) }

        val sessionId = sessionSeq.incrementAndGet()
        activeSessionId.set(sessionId)
        shouldFinishSession.set(false)
        stopActiveAudioRecord()

        Log.i(TAG, "restartListening session=$sessionId")
        asrExecutor.execute {
            runSession(sessionId)
        }
    }

    fun finishListening(onComplete: (String?) -> Unit) {
        if (released.get()) {
            deliverCompletion(onComplete, null)
            return
        }

        val currentSessionId = activeSessionId.get()
        if (currentSessionId == 0L) {
            Log.i(TAG, "finishListening with no active session")
            deliverCompletion(onComplete, null)
            return
        }

        val displacedCallback: ((String?) -> Unit)?
        synchronized(stateLock) {
            displacedCallback = pendingFinishCallback
            pendingFinishSessionId = currentSessionId
            pendingFinishCallback = onComplete
        }
        displacedCallback?.let { deliverCompletion(it, null) }

        Log.i(TAG, "finishListening requested session=$currentSessionId")
        shouldFinishSession.set(true)
        stopActiveAudioRecord()

        // Ensure onComplete is resolved even if the session already exited before finishListening.
        asrExecutor.execute {
            val remaining = takePendingFinishCallback(currentSessionId)
            if (remaining != null) {
                Log.i(TAG, "finishListening fallback completion session=$currentSessionId")
                deliverCompletion(remaining, null)
            }
        }
    }

    fun cancelListening() {
        val cancelledSession = activeSessionId.get()
        sessionSeq.incrementAndGet()
        activeSessionId.set(0L)
        shouldFinishSession.set(false)

        val callback = clearPendingFinishCallback()
        stopActiveAudioRecord()

        Log.i(TAG, "cancelListening cancelledSession=$cancelledSession")
        callback?.let { deliverCompletion(it, null) }
    }

    fun release() {
        if (!released.compareAndSet(false, true)) {
            return
        }
        sessionSeq.incrementAndGet()
        activeSessionId.set(0L)
        shouldFinishSession.set(false)

        val callback = clearPendingFinishCallback()
        stopActiveAudioRecord()
        callback?.let { deliverCompletion(it, null) }

        Log.i(TAG, "release scheduled")
        asrExecutor.execute {
            val recognizer = cachedRecognizer
            cachedRecognizer = null
            if (recognizer != null) {
                try {
                    recognizer.release()
                    Log.i(TAG, "OnlineRecognizer released")
                } catch (e: Exception) {
                    Log.e(TAG, "Error releasing OnlineRecognizer: ${e.message}", e)
                }
            }
        }
        asrExecutor.shutdown()
    }

    private fun runSession(sessionId: Long) {
        if (released.get() || activeSessionId.get() != sessionId) {
            completeIfFinished(sessionId, null)
            return
        }

        val recognizer = ensureRecognizerInitialized(sessionId)
        if (recognizer == null) {
            completeIfFinished(sessionId, null)
            return
        }

        if (released.get() || activeSessionId.get() != sessionId) {
            completeIfFinished(sessionId, null)
            return
        }

        if (shouldFinishSession.get()) {
            emitEvent(type = "final", text = "", level = 0.0)
            completeIfFinished(sessionId, null)
            return
        }

        val audioRecord = createAudioRecord()
        if (audioRecord == null) {
            Log.e(TAG, "Failed to initialize AudioRecord session=$sessionId")
            emitEvent(
                type = "error",
                text = "",
                level = 0.0,
                errorCode = "AUDIO_RECORD_INIT_FAILED",
                errorDetail = "Unable to initialize AudioRecord for 16kHz mono PCM capture",
            )
            completeIfFinished(sessionId, null)
            return
        }

        var stream: OnlineStream? = null
        var lastText = ""
        try {
            stream = recognizer.createStream()

            val started: Boolean = synchronized(recordLock) {
                if (released.get() || activeSessionId.get() != sessionId || shouldFinishSession.get()) {
                    false
                } else {
                    audioRecord.startRecording()
                    activeAudioRecord = audioRecord
                    true
                }
            }

            if (!started) {
                val finishCb = takePendingFinishCallback(sessionId)
                if (finishCb != null && !released.get()) {
                    emitEvent(type = "final", text = "", level = 0.0)
                    deliverCompletion(finishCb, null)
                }
                return
            }

            Log.i(TAG, "AudioRecord started session=$sessionId")
            emitEvent(type = "listening", text = "", level = 0.0)

            val shortBuffer = ShortArray(READ_CHUNK_SHORTS)
            var lastEmitMs = 0L

            while (!released.get() && activeSessionId.get() == sessionId && !shouldFinishSession.get()) {
                val readCount = audioRecord.read(shortBuffer, 0, shortBuffer.size)
                if (readCount > 0) {
                    val floatSamples = FloatArray(readCount)
                    var sumSquares = 0.0
                    for (i in 0 until readCount) {
                        val normalized = shortBuffer[i] / 32768.0f
                        floatSamples[i] = normalized
                        sumSquares += (normalized * normalized).toDouble()
                    }
                    val rms = sqrt(sumSquares / readCount.toDouble())
                    val level = min(1.0, rms * 4.0)

                    stream.acceptWaveform(floatSamples, SAMPLE_RATE)
                    while (recognizer.isReady(stream)) {
                        recognizer.decode(stream)
                    }

                    val text = recognizer.getResult(stream).text.trim()
                    val now = SystemClock.elapsedRealtime()
                    if (text != lastText) {
                        lastText = text
                        lastEmitMs = now
                        emitEvent(type = "partial", text = lastText, level = level)
                    } else if (now - lastEmitMs >= RMS_THROTTLE_MS) {
                        lastEmitMs = now
                        emitEvent(type = "partial", text = lastText, level = level)
                    }
                } else if (readCount < 0) {
                    if (!shouldFinishSession.get() && activeSessionId.get() == sessionId && !released.get()) {
                        Log.e(TAG, "AudioRecord.read returned error=$readCount session=$sessionId")
                        emitEvent(
                            type = "error",
                            text = lastText,
                            level = 0.0,
                            errorCode = "AUDIO_READ_FAILED",
                            errorDetail = "AudioRecord.read returned $readCount",
                        )
                    }
                    break
                }
            }
        } catch (e: SecurityException) {
            Log.e(TAG, "AudioRecord SecurityException session=$sessionId: ${e.message}", e)
            emitEvent(
                type = "error",
                text = lastText,
                level = 0.0,
                errorCode = "PERMISSION_DENIED",
                errorDetail = e.message ?: "RECORD_AUDIO permission denied",
            )
        } catch (e: Exception) {
            Log.e(TAG, "Voice recognition session=$sessionId failed: ${e.message}", e)
            emitEvent(
                type = "error",
                text = lastText,
                level = 0.0,
                errorCode = "RECOGNITION_FAILED",
                errorDetail = e.message ?: e.javaClass.simpleName,
            )
        } finally {
            releaseAudioRecord(audioRecord)

            val finishCallback = takePendingFinishCallback(sessionId)
            if (finishCallback != null) {
                var finalText = lastText
                if (stream != null && !released.get()) {
                    try {
                        val tailSilence = FloatArray(TAIL_SILENCE_SAMPLES)
                        stream.acceptWaveform(tailSilence, SAMPLE_RATE)
                        stream.inputFinished()
                        while (recognizer.isReady(stream)) {
                            recognizer.decode(stream)
                        }
                        finalText = recognizer.getResult(stream).text.trim()
                    } catch (e: Exception) {
                        Log.e(TAG, "Final flush failed session=$sessionId: ${e.message}", e)
                    }
                }
                releaseStream(stream)
                if (activeSessionId.compareAndSet(sessionId, 0L)) {
                    shouldFinishSession.set(false)
                }
                Log.i(TAG, "Session finished session=$sessionId finalLength=${finalText.length}")
                emitEvent(type = "final", text = finalText, level = 0.0)
                deliverCompletion(finishCallback, finalText.ifEmpty { null })
            } else {
                releaseStream(stream)
                if (activeSessionId.compareAndSet(sessionId, 0L)) {
                    shouldFinishSession.set(false)
                }
                Log.i(TAG, "Session ended session=$sessionId")
            }
        }
    }

    private fun ensureRecognizerInitialized(sessionId: Long): OnlineRecognizer? {
        cachedRecognizer?.let { return it }

        val startMs = SystemClock.elapsedRealtime()
        Log.i(TAG, "Initializing sherpa-onnx OnlineRecognizer session=$sessionId")
        emitEvent(type = "initializing", text = "", level = 0.0)

        return try {
            val recognizer = createRecognizerFromAssets()
            cachedRecognizer = recognizer
            val elapsedMs = SystemClock.elapsedRealtime() - startMs
            Log.i(TAG, "OnlineRecognizer initialized from assets in ${elapsedMs}ms")
            recognizer
        } catch (assetError: Exception) {
            Log.w(
                TAG,
                "AssetManager initialization failed (${assetError.message}); falling back to filesDir copy",
            )
            try {
                val recognizer = createRecognizerFromFilesDir()
                cachedRecognizer = recognizer
                val elapsedMs = SystemClock.elapsedRealtime() - startMs
                Log.i(TAG, "OnlineRecognizer initialized from filesDir in ${elapsedMs}ms")
                recognizer
            } catch (fileError: Exception) {
                Log.e(TAG, "OnlineRecognizer initialization failed: ${fileError.message}", fileError)
                emitEvent(
                    type = "error",
                    text = "",
                    level = 0.0,
                    errorCode = "INIT_FAILED",
                    errorDetail = fileError.message ?: fileError.javaClass.simpleName,
                )
                null
            }
        }
    }

    private fun createRecognizerFromAssets(): OnlineRecognizer {
        val config = buildRecognizerConfig(
            modelPath = ASSET_MODEL_PATH,
            tokensPath = ASSET_TOKENS_PATH,
        )
        return OnlineRecognizer(
            assetManager = appContext.assets,
            config = config,
        )
    }

    private fun createRecognizerFromFilesDir(): OnlineRecognizer {
        val targetDir = File(appContext.filesDir, LOCAL_MODEL_DIR)
        if (!targetDir.exists()) {
            targetDir.mkdirs()
        }
        val modelFile = copyAssetAtomicallyIfNeeded(ASSET_MODEL_PATH, File(targetDir, "model.int8.onnx"))
        val tokensFile = copyAssetAtomicallyIfNeeded(ASSET_TOKENS_PATH, File(targetDir, "tokens.txt"))
        val config = buildRecognizerConfig(
            modelPath = modelFile.absolutePath,
            tokensPath = tokensFile.absolutePath,
        )
        return OnlineRecognizer(config = config)
    }

    private fun buildRecognizerConfig(
        modelPath: String,
        tokensPath: String,
    ): OnlineRecognizerConfig {
        return OnlineRecognizerConfig(
            featConfig = FeatureConfig(
                sampleRate = SAMPLE_RATE,
                featureDim = FEATURE_DIM,
            ),
            modelConfig = OnlineModelConfig(
                zipformer2Ctc = OnlineZipformer2CtcModelConfig(
                    model = modelPath,
                ),
                tokens = tokensPath,
                numThreads = NUM_THREADS,
                debug = false,
                provider = "cpu",
            ),
            enableEndpoint = false,
            decodingMethod = "greedy_search",
        )
    }

    private fun copyAssetAtomicallyIfNeeded(assetPath: String, destFile: File): File {
        if (destFile.exists() && destFile.length() > 0L) {
            return destFile
        }
        val tempFile = File(destFile.parentFile, "${destFile.name}.tmp")
        appContext.assets.open(assetPath).use { input ->
            FileOutputStream(tempFile).use { output ->
                input.copyTo(output)
                output.fd.sync()
            }
        }
        if (destFile.exists()) {
            destFile.delete()
        }
        if (!tempFile.renameTo(destFile)) {
            tempFile.copyTo(destFile, overwrite = true)
            tempFile.delete()
        }
        return destFile
    }

    @SuppressLint("MissingPermission")
    private fun createAudioRecord(): AudioRecord? {
        val minBytes = AudioRecord.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        val safeMinShorts = if (minBytes > 0) (minBytes + 1) / 2 else MIN_BUFFER_SHORTS
        val bufferShorts = maxOf(safeMinShorts * 2, MIN_BUFFER_SHORTS)
        val bufferBytes = bufferShorts * 2

        val sources = intArrayOf(
            MediaRecorder.AudioSource.VOICE_RECOGNITION,
            MediaRecorder.AudioSource.MIC,
        )
        for (source in sources) {
            try {
                val record = AudioRecord(
                    source,
                    SAMPLE_RATE,
                    AudioFormat.CHANNEL_IN_MONO,
                    AudioFormat.ENCODING_PCM_16BIT,
                    bufferBytes,
                )
                if (record.state == AudioRecord.STATE_INITIALIZED) {
                    Log.i(TAG, "AudioRecord initialized source=$source bufferShorts=$bufferShorts")
                    return record
                }
                Log.w(TAG, "AudioRecord not initialized for source=$source state=${record.state}")
                record.release()
            } catch (e: SecurityException) {
                throw e
            } catch (e: Exception) {
                Log.w(TAG, "AudioRecord creation failed for source=$source: ${e.message}")
            }
        }
        return null
    }

    private fun stopActiveAudioRecord() {
        synchronized(recordLock) {
            val record = activeAudioRecord
            if (record != null) {
                try {
                    if (record.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                        record.stop()
                    }
                } catch (_: Exception) {
                }
            }
        }
    }

    private fun releaseAudioRecord(record: AudioRecord) {
        synchronized(recordLock) {
            if (activeAudioRecord === record) {
                activeAudioRecord = null
            }
        }
        try {
            if (record.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                record.stop()
            }
        } catch (_: Exception) {
        }
        try {
            record.release()
        } catch (_: Exception) {
        }
    }

    private fun releaseStream(stream: OnlineStream?) {
        if (stream == null) return
        try {
            stream.release()
        } catch (e: Exception) {
            Log.w(TAG, "Error releasing OnlineStream: ${e.message}")
        }
    }

    private fun takePendingFinishCallback(sessionId: Long): ((String?) -> Unit)? {
        synchronized(stateLock) {
            if (pendingFinishSessionId == sessionId && pendingFinishCallback != null) {
                val callback = pendingFinishCallback
                pendingFinishSessionId = 0L
                pendingFinishCallback = null
                return callback
            }
            return null
        }
    }

    private fun clearPendingFinishCallback(): ((String?) -> Unit)? {
        synchronized(stateLock) {
            val callback = pendingFinishCallback
            pendingFinishSessionId = 0L
            pendingFinishCallback = null
            return callback
        }
    }

    private fun completeIfFinished(sessionId: Long, text: String?) {
        val callback = takePendingFinishCallback(sessionId)
        if (callback != null) {
            deliverCompletion(callback, text)
        }
    }

    private fun deliverCompletion(callback: (String?) -> Unit, text: String?) {
        runOnMain {
            callback(text)
        }
    }

    private fun emitEvent(
        type: String,
        text: String,
        level: Double,
        errorCode: String? = null,
        errorDetail: String? = null,
    ) {
        val payload = mapOf<String, Any?>(
            "type" to type,
            "text" to text,
            "level" to level,
            "errorCode" to errorCode,
            "errorDetail" to errorDetail,
        )
        runOnMain {
            onEvent(payload)
        }
    }

    private fun runOnMain(action: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            action()
        } else {
            mainHandler.post(action)
        }
    }
}
