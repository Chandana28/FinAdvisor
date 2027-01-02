package com.example.finadvisor

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import android.media.MediaDataSource
import java.security.KeyStore
import java.util.Locale
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties

private const val MAX_DOCUMENT_BYTES = 50 * 1024 * 1024

class AudioInputHandler(private val activity: FlutterActivity) :
    MethodChannel.MethodCallHandler {
    private var permissionResult: MethodChannel.Result? = null
    private var permissionAction: ((MethodChannel.Result) -> Unit)? = null
    private var speechRecognizer: SpeechRecognizer? = null
    private var speechResult: MethodChannel.Result? = null
    private var recorder: MediaRecorder? = null
    private var recordingFile: File? = null
    private var completedRecordingId: String? = null
    private var player: MediaPlayer? = null

    init {
        activity.cacheDir.listFiles()
            ?.filter { it.name.startsWith("voice-") || it.name.startsWith("receipt-") }
            ?.forEach { it.delete() }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "transcribe" -> withAudioPermission(result, ::startTranscription)
            "cancelTranscription" -> {
                speechRecognizer?.cancel()
                finishSpeech {
                    it.error("cancelled", "Speech recognition was cancelled.", null)
                }
                result.success(null)
            }
            "startRecording" -> withAudioPermission(result, ::startRecording)
            "stopRecording" -> stopRecording(result)
            "storeAttachment" -> storeAttachment(call, result)
            "play" -> play(call.argument<String>("id"), result)
            "stopPlayback" -> {
                stopPlayback()
                result.success(null)
            }
            "delete" -> delete(call.argument<String>("id"), result)
            "deleteAll" -> {
                LocalAttachmentStore.deleteAll(activity)
                result.success(null)
            }
            "recognizeReceipt" -> recognizeReceipt(call, result)
            "recognizeStatementPdf" -> recognizeStatementPdf(call, result)
            else -> result.notImplemented()
        }
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQUEST_AUDIO_PERMISSION) return
        val result = permissionResult ?: return
        val action = permissionAction
        permissionResult = null
        permissionAction = null
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            action?.invoke(result)
        } else {
            result.error("permission_denied", "Microphone access was not granted.", null)
        }
    }

    fun onBackground() {
        if (recorder != null) {
            try {
                completedRecordingId = finishRecording()
            } catch (_: Exception) {
                recordingFile?.delete()
                releaseRecorder()
                recordingFile = null
            }
        }
        speechRecognizer?.cancel()
        if (speechResult != null) {
            finishSpeech {
                it.error("interrupted", "On-device speech input was interrupted.", null)
            }
        }
        stopPlayback()
    }

    private fun withAudioPermission(
        result: MethodChannel.Result,
        action: (MethodChannel.Result) -> Unit,
    ) {
        if (ContextCompat.checkSelfPermission(
                activity,
                Manifest.permission.RECORD_AUDIO,
            ) == PackageManager.PERMISSION_GRANTED
        ) {
            action(result)
            return
        }
        if (permissionResult != null) {
            result.error("busy", "Another microphone request is in progress.", null)
            return
        }
        permissionResult = result
        permissionAction = action
        activity.requestPermissions(
            arrayOf(Manifest.permission.RECORD_AUDIO),
            REQUEST_AUDIO_PERMISSION,
        )
    }

    private fun startTranscription(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            result.error(
                "on_device_unavailable",
                "On-device speech input requires Android 12 or later.",
                null,
            )
            return
        }
        if (!SpeechRecognizer.isOnDeviceRecognitionAvailable(activity)) {
            result.error(
                "on_device_unavailable",
                "No on-device speech recognizer is available on this device.",
                null,
            )
            return
        }
        if (speechResult != null) {
            result.error("busy", "Speech recognition is already running.", null)
            return
        }
        try {
            val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(activity)
            speechRecognizer = recognizer
            speechResult = result
            recognizer.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) = Unit
                override fun onBeginningOfSpeech() = Unit
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit
                override fun onEndOfSpeech() = Unit
                override fun onPartialResults(partialResults: Bundle?) = Unit
                override fun onEvent(eventType: Int, params: Bundle?) = Unit

                override fun onResults(results: Bundle?) {
                    val transcript = results
                        ?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                        ?.firstOrNull()
                    finishSpeech {
                        if (transcript.isNullOrBlank()) {
                            it.error("no_speech", "No speech was recognized.", null)
                        } else {
                            it.success(transcript)
                        }
                    }
                }

                override fun onError(error: Int) {
                    finishSpeech {
                        it.error("recognition_failed", "On-device speech recognition failed ($error).", null)
                    }
                }
            })
            val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(
                    RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                    RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                )
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault().toLanguageTag())
                putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, false)
            }
            recognizer.startListening(intent)
        } catch (error: RuntimeException) {
            finishSpeech {
                it.error("recognition_failed", "Could not start on-device speech recognition.", error.message)
            }
        }
    }

    private fun finishSpeech(complete: (MethodChannel.Result) -> Unit) {
        val result = speechResult ?: return
        speechResult = null
        speechRecognizer?.destroy()
        speechRecognizer = null
        complete(result)
    }

    private fun startRecording(result: MethodChannel.Result) {
        if (recorder != null) {
            result.error("busy", "A voice note is already recording.", null)
            return
        }
        try {
            val output = File(activity.cacheDir, "voice-${UUID.randomUUID()}.m4a")
            val nextRecorder = MediaRecorder()
            nextRecorder.setAudioSource(MediaRecorder.AudioSource.MIC)
            nextRecorder.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            nextRecorder.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            nextRecorder.setMaxDuration(MAX_RECORDING_MS)
            nextRecorder.setOutputFile(output.absolutePath)
            recorder = nextRecorder
            recordingFile = output
            nextRecorder.setOnInfoListener { _, what, _ ->
                if (what == MediaRecorder.MEDIA_RECORDER_INFO_MAX_DURATION_REACHED) {
                    finishRecording()
                }
            }
            nextRecorder.prepare()
            nextRecorder.start()
            completedRecordingId = null
            result.success(null)
        } catch (error: Exception) {
            releaseRecorder()
            recordingFile?.delete()
            recordingFile = null
            result.error("recording_failed", "Could not start voice recording.", error.message)
        }
    }

    private fun stopRecording(result: MethodChannel.Result) {
        if (recorder == null) {
            val completed = completedRecordingId
            if (completed == null) {
                result.error("not_recording", "There is no voice note to save.", null)
            } else {
                completedRecordingId = null
                result.success(completed)
            }
            return
        }
        try {
            val id = finishRecording()
            if (id == null) {
                result.error("recording_failed", "The voice note could not be saved.", null)
            } else {
                result.success(id)
            }
        } catch (error: Exception) {
            result.error("recording_failed", "The voice note could not be saved.", error.message)
        }
    }

    private fun finishRecording(): String? {
        val active = recorder ?: return completedRecordingId
        val output = recordingFile
        recorder = null
        try {
            active.stop()
        } catch (_: RuntimeException) {
            output?.delete()
            releaseRecorder(active)
            recordingFile = null
            return null
        }
        releaseRecorder(active)
        recordingFile = null
        if (output == null) return null
        val bytes = try {
            output.readBytes()
        } finally {
            output.delete()
        }
        if (bytes.isEmpty() || bytes.size > LocalAttachmentStore.MAX_BYTES) return null
        completedRecordingId = LocalAttachmentStore.save(activity, bytes)
        return completedRecordingId
    }

    private fun releaseRecorder(target: MediaRecorder? = recorder) {
        target?.release()
        if (recorder === target) recorder = null
    }

    private fun play(id: String?, result: MethodChannel.Result) {
        if (id == null) {
            result.error("invalid_note", "Voice note reference is missing.", null)
            return
        }
        try {
            stopPlayback()
            val bytes = LocalAttachmentStore.read(activity, id)
            val nextPlayer = MediaPlayer()
            player = nextPlayer
            nextPlayer.setOnCompletionListener {
                stopPlayback()
            }
            nextPlayer.setDataSource(object : MediaDataSource() {
                override fun readAt(position: Long, buffer: ByteArray, offset: Int, size: Int): Int {
                    if (position >= bytes.size) return -1
                    val count = minOf(size, bytes.size - position.toInt())
                    System.arraycopy(bytes, position.toInt(), buffer, offset, count)
                    return count
                }

                override fun getSize(): Long = bytes.size.toLong()

                override fun close() = Unit
            })
            nextPlayer.prepare()
            nextPlayer.start()
            result.success(null)
        } catch (error: Exception) {
            stopPlayback()
            result.error("playback_failed", "Could not play the local voice note.", error.message)
        }
    }

    private fun stopPlayback() {
        player?.run {
            if (isPlaying) stop()
            release()
        }
        player = null
    }

    private fun delete(id: String?, result: MethodChannel.Result) {
        if (id == null) {
            result.error("invalid_note", "Voice note reference is missing.", null)
            return
        }
        try {
            LocalAttachmentStore.delete(activity, id)
            result.success(null)
        } catch (error: Exception) {
            result.error("delete_failed", "Could not delete the local voice note.", error.message)
        }
    }

    private fun recognizeReceipt(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")
        if (bytes == null || bytes.isEmpty() || bytes.size > MAX_DOCUMENT_BYTES) {
            result.error("invalid_receipt", "Choose a non-empty image or PDF under 50 MB.", null)
            return
        }
        ReceiptTextRecognizer.recognize(activity, bytes, result)
    }

    private fun recognizeStatementPdf(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")
        if (bytes == null || bytes.size < 5 || bytes.size > MAX_DOCUMENT_BYTES ||
            bytes[0] != '%'.code.toByte() ||
            bytes[1] != 'P'.code.toByte() ||
            bytes[2] != 'D'.code.toByte() ||
            bytes[3] != 'F'.code.toByte()
        ) {
            result.error(
                "invalid_statement_pdf",
                "Choose a valid PDF statement under 50 MB.",
                null,
            )
            return
        }
        ReceiptTextRecognizer.recognize(
            activity,
            bytes,
            result,
            requireCompletePdf = true,
        )
    }

    private fun storeAttachment(call: MethodCall, result: MethodChannel.Result) {
        val bytes = call.argument<ByteArray>("bytes")
        val kind = call.argument<String>("kind")
        if (bytes == null || bytes.isEmpty() || bytes.size > MAX_DOCUMENT_BYTES ||
            (kind != "audio" && kind != "receipt")
        ) {
            result.error("invalid_attachment", "Attachment is invalid or exceeds 50 MB.", null)
            return
        }
        try {
            result.success(LocalAttachmentStore.save(activity, bytes))
        } catch (error: Exception) {
            result.error("attachment_failed", "Could not securely save the attachment.", error.message)
        }
    }

    fun dispose() {
        speechRecognizer?.destroy()
        speechRecognizer = null
        speechResult?.error("cancelled", "Speech recognition was interrupted.", null)
        speechResult = null
        try {
            recorder?.stop()
        }         catch (_: RuntimeException) {
            recordingFile?.delete()
        }
        releaseRecorder()
        recordingFile?.delete()
        recordingFile = null
        stopPlayback()
    }

    companion object {
        private const val REQUEST_AUDIO_PERMISSION = 4172
        private const val MAX_RECORDING_MS = 60_000
    }
}

private object LocalAttachmentStore {
    const val MAX_BYTES = 8 * 1024 * 1024
    private const val KEY_ALIAS = "TrueNorthSpendAttachments"

    fun save(activity: FlutterActivity, bytes: ByteArray): String {
        require(bytes.isNotEmpty() && bytes.size <= MAX_DOCUMENT_BYTES) {
            "Attachment exceeds the 50 MB limit."
        }
        val id = UUID.randomUUID().toString()
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, getKey())
        val encrypted = cipher.doFinal(bytes)
        val file = fileFor(activity, id)
        val directory = file.parentFile
            ?: throw IllegalStateException("Attachment storage is unavailable.")
        if (!directory.exists() && !directory.mkdirs()) {
            throw IllegalStateException("Attachment storage could not be created.")
        }
        val temporary = File(directory, "$id.tmp")
        try {
            FileOutputStream(temporary).use { output ->
                output.write(cipher.iv.size)
                output.write(cipher.iv)
                output.write(encrypted)
            }
            if (!temporary.renameTo(file)) {
                throw IllegalStateException("Encrypted attachment could not be finalized.")
            }
        } finally {
            temporary.delete()
        }
        return id
    }

    fun read(activity: FlutterActivity, id: String): ByteArray {
        val encryptedBytes = FileInputStream(fileFor(activity, id)).use { it.readBytes() }
        if (encryptedBytes.isEmpty()) throw IllegalStateException("Attachment is empty.")
        val ivLength = encryptedBytes[0].toInt() and 0xff
        if (ivLength != 12 || encryptedBytes.size <= ivLength + 1) {
            throw IllegalStateException("Attachment data is invalid.")
        }
        val iv = encryptedBytes.copyOfRange(1, ivLength + 1)
        val encrypted = encryptedBytes.copyOfRange(ivLength + 1, encryptedBytes.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, getKey(), GCMParameterSpec(128, iv))
        return cipher.doFinal(encrypted)
    }

    fun delete(activity: FlutterActivity, id: String) {
        val file = fileFor(activity, id)
        if (file.exists() && !file.delete()) {
            throw IllegalStateException("Encrypted attachment could not be deleted.")
        }
    }

    fun deleteAll(activity: FlutterActivity) {
        val directory = File(activity.filesDir, "attachments")
        val files = directory.listFiles()
        if (directory.exists() && files == null) {
            throw IllegalStateException("Attachment storage could not be read.")
        }
        files?.forEach {
            if (!it.delete() && it.exists()) {
                throw IllegalStateException("An encrypted attachment could not be deleted.")
            }
        }
        if (directory.exists() && !directory.delete()) {
            throw IllegalStateException("Attachment storage could not be removed.")
        }
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (store.containsAlias(KEY_ALIAS)) store.deleteEntry(KEY_ALIAS)
    }

    private fun fileFor(activity: FlutterActivity, id: String): File {
        require(Regex("^[a-f0-9-]{36}$").matches(id)) {
            "Invalid voice note reference."
        }
        return File(File(activity.filesDir, "attachments"), "$id.enc")
    }

    private fun getKey(): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = store.getKey(KEY_ALIAS, null)
        if (existing is SecretKey) return existing
        val generator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            "AndroidKeyStore",
        )
        generator.init(
            KeyGenParameterSpec.Builder(
                KEY_ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build(),
        )
        return generator.generateKey()
    }
}

private object ReceiptTextRecognizer {
    private const val MAX_PIXELS = 4_000_000L
    private const val MAX_PDF_PAGES = 50

    fun recognize(
        activity: FlutterActivity,
        bytes: ByteArray,
        result: MethodChannel.Result,
        requireCompletePdf: Boolean = false,
    ) {
        Thread {
            try {
                val text = if (bytes.size >= 5 &&
                    bytes[0] == '%'.code.toByte() &&
                    bytes[1] == 'P'.code.toByte() &&
                    bytes[2] == 'D'.code.toByte() &&
                    bytes[3] == 'F'.code.toByte()
                ) {
                    recognizePdf(activity, bytes, requireCompletePdf)
                } else if (requireCompletePdf) {
                    throw IllegalArgumentException("Statement import requires a PDF.")
                } else {
                    val options = android.graphics.BitmapFactory.Options().apply {
                        inJustDecodeBounds = true
                    }
                    android.graphics.BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
                    if (options.outWidth <= 0 || options.outHeight <= 0) {
                        throw IllegalArgumentException("Unsupported receipt image.")
                    }
                    var sampleSize = 1
                    while (
                        options.outWidth.toLong() / sampleSize *
                            (options.outHeight.toLong() / sampleSize) > MAX_PIXELS &&
                            sampleSize < 65_536
                    ) {
                        sampleSize *= 2
                    }
                    if (
                        options.outWidth.toLong() / sampleSize *
                            (options.outHeight.toLong() / sampleSize) > MAX_PIXELS
                    ) {
                        throw IllegalArgumentException("Receipt image dimensions are too large.")
                    }
                    val bitmap = android.graphics.BitmapFactory.decodeByteArray(
                        bytes,
                        0,
                        bytes.size,
                        android.graphics.BitmapFactory.Options().apply {
                            inSampleSize = sampleSize
                        },
                    ) ?: throw IllegalArgumentException("Unsupported receipt image.")
                    try {
                        recognizeBitmap(bitmap)
                    } finally {
                        bitmap.recycle()
                    }
                }
                activity.runOnUiThread { result.success(text) }
            } catch (error: Exception) {
                activity.runOnUiThread {
                    result.error(
                        "document_recognition_failed",
                        "Could not read the selected document on this device.",
                        error.message,
                    )
                }
            }
        }.start()
    }

    private fun recognizeBitmap(
        bitmap: android.graphics.Bitmap,
        preserveLayout: Boolean = false,
    ): String {
        val recognizer = com.google.mlkit.vision.text.TextRecognition.getClient(
            com.google.mlkit.vision.text.latin.TextRecognizerOptions.DEFAULT_OPTIONS,
        )
        return try {
            val recognized = com.google.android.gms.tasks.Tasks.await(
                recognizer.process(
                    com.google.mlkit.vision.common.InputImage.fromBitmap(bitmap, 0),
                ),
            )
            if (!preserveLayout) {
                recognized.text
            } else {
                val lines = recognized.textBlocks.flatMap { it.lines }
                    .sortedWith(
                        compareBy(
                            { it.boundingBox?.centerY() ?: 0 },
                            { it.boundingBox?.left ?: 0 },
                        ),
                    )
                val characterWidths = lines.flatMap { it.elements }
                    .mapNotNull { element ->
                        val bounds = element.boundingBox ?: return@mapNotNull null
                        val length = element.text.trim().length
                        if (length == 0 || bounds.width() <= 0) null
                        else bounds.width().toDouble() / length
                    }
                    .filter { it in 2.0..50.0 }
                    .sorted()
                val characterWidth = characterWidths
                    .getOrNull(characterWidths.size / 2) ?: 10.0
                val typicalLineHeight = lines.mapNotNull { it.boundingBox?.height() }
                    .sorted()
                    .getOrNull(lines.size / 2) ?: 20
                val rowTolerance = (typicalLineHeight * 0.45).toInt().coerceAtLeast(2)
                val rows = mutableListOf<MutableList<com.google.mlkit.vision.text.Text.Line>>()
                for (line in lines) {
                    val centerY = line.boundingBox?.centerY() ?: continue
                    val previous = rows.lastOrNull()
                    val previousCenterY = previous
                        ?.mapNotNull { it.boundingBox?.centerY() }
                        ?.average()
                        ?.toInt()
                    if (previous != null && previousCenterY != null &&
                        kotlin.math.abs(centerY - previousCenterY) <= rowTolerance
                    ) {
                        previous.add(line)
                    } else {
                        rows.add(mutableListOf(line))
                    }
                }
                rows.joinToString("\n") { row ->
                    val elements = row.flatMap { it.elements }
                        .sortedBy { it.boundingBox?.left ?: 0 }
                    val output = StringBuilder()
                    var previousRight = 0
                    for ((index, element) in elements.withIndex()) {
                        val bounds = element.boundingBox ?: continue
                        val left = bounds.left.coerceAtLeast(0)
                        val spaces = if (index == 0) {
                            (left / characterWidth).toInt().coerceIn(0, 120)
                        } else {
                            ((left - previousRight) / characterWidth)
                                .toInt()
                                .coerceIn(1, 80)
                        }
                        repeat(spaces) { output.append(' ') }
                        output.append(element.text)
                        previousRight = bounds.right
                    }
                    output.toString()
                }
            }
        } finally {
            recognizer.close()
        }
    }

    private fun recognizePdf(
        activity: FlutterActivity,
        bytes: ByteArray,
        requireCompletePdf: Boolean,
    ): String {
        val temp = File(activity.cacheDir, "document-${UUID.randomUUID()}.pdf")
        try {
            temp.writeBytes(bytes)
            val descriptor = android.os.ParcelFileDescriptor.open(
                temp,
                android.os.ParcelFileDescriptor.MODE_READ_ONLY,
            )
            descriptor.use { parcel ->
                val renderer = android.graphics.pdf.PdfRenderer(parcel)
                renderer.use { pdf ->
                    if (pdf.pageCount > MAX_PDF_PAGES) {
                        throw IllegalArgumentException(
                            "PDF uploads are limited to $MAX_PDF_PAGES pages.",
                        )
                    }
                    val pages = minOf(pdf.pageCount, MAX_PDF_PAGES)
                    val extracted = mutableListOf<String>()
                    for (index in 0 until pages) {
                        val page = pdf.openPage(index)
                        val scale = minOf(
                            2.0,
                            kotlin.math.sqrt(
                                MAX_PIXELS.toDouble() /
                                    (page.width.toDouble() * page.height),
                            ),
                        )
                        val bitmap = android.graphics.Bitmap.createBitmap(
                            (page.width * scale).toInt().coerceAtLeast(1),
                            (page.height * scale).toInt().coerceAtLeast(1),
                            android.graphics.Bitmap.Config.ARGB_8888,
                        )
                        try {
                            bitmap.eraseColor(android.graphics.Color.WHITE)
                            page.render(
                                bitmap,
                                null,
                                null,
                                android.graphics.pdf.PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY,
                            )
                            extracted.add(
                                recognizeBitmap(
                                    bitmap,
                                    preserveLayout = requireCompletePdf,
                                ),
                            )
                        } finally {
                            bitmap.recycle()
                            page.close()
                        }
                    }
                    return extracted.joinToString("\n")
                }
            }
        } finally {
            temp.delete()
        }
    }
}
