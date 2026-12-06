package io.github.qnctx.suisui_youyue

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

class ToneFilesProvider : FileProvider()

internal fun grantToneRead(context: Context, uri: Uri) {
    if (uri.authority != "${context.packageName}.tones") return
    for (consumer in listOf("android", "com.android.systemui")) {
        runCatching {
            context.grantUriPermission(consumer, uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
    }
}

internal class ToneBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "suisui/tones")
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private val temporary = File(activity.cacheDir, "tone_drafts").apply { mkdirs() }
    private val library = File(activity.filesDir, "notification_tones").apply { mkdirs() }
    private var picker: MethodChannel.Result? = null
    private var permission: MethodChannel.Result? = null
    private var recorder: MediaRecorder? = null
    private var recording: File? = null
    private var player: MediaPlayer? = null
    private var previewFile: File? = null
    private var playbackGeneration = 0
    private var closed = false

    init {
        worker.execute {
            val cutoff = System.currentTimeMillis() - 86400000
            temporary.listFiles()?.filter { it.lastModified() < cutoff }?.forEach { it.delete() }
        }
        channel.setMethodCallHandler(::call)
    }

    private fun call(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "pick" -> pick(result)
                "record" -> requestRecording(result)
                "finishRecording" -> finishRecording(result)
                "cancelRecording" -> { clearRecording(); result.success(null) }
                "discard" -> work(result) { source(call).delete(); null }
                "playTone" -> {
                    val file = tone(call)
                    stopPlayback()
                    play(file, false, result)
                }
                "playClip" -> {
                    stopPlayback()
                    val generation = playbackGeneration
                    val clip = newFile("preview", "wav")
                    worker.execute {
                        try {
                            render(call, clip)
                            main.post {
                                if (!closed && playbackGeneration == generation) {
                                    runCatching { play(clip, true, result) }.onFailure {
                                        clip.delete()
                                        error(result, it)
                                    }
                                } else {
                                    clip.delete()
                                    result.success(null)
                                }
                            }
                        } catch (error: Exception) {
                            clip.delete()
                            main.post { error(result, error) }
                        }
                    }
                }
                "stopPlayback" -> { stopPlayback(); result.success(null) }
                "saveClip" -> work(result) {
                    val file = tone(call)
                    saveAtomically(file) { render(call, it) }
                    null
                }
                "installBuiltin" -> work(result) {
                    val file = tone(call)
                    require(file.name in listOf("berry_bell.wav", "moon_glow.wav"))
                    if (!file.isFile) {
                        val data = call.argument<ByteArray>("data")!!
                        saveAtomically(file) { it.writeBytes(data) }
                    }
                    null
                }
                "removeTone" -> work(result) {
                    val file = tone(call)
                    if (Build.VERSION.SDK_INT >= 26) {
                        activity.getSystemService(NotificationManager::class.java)
                            .deleteNotificationChannel("annual_sound_${file.nameWithoutExtension}")
                    }
                    if (file.isFile) {
                        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.tones", file)
                        activity.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        check(file.delete())
                    }
                    null
                }
                "notificationSound" -> work(result) {
                    val file = tone(call)
                    if (!file.isFile) null else {
                        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.tones", file)
                        grantToneRead(activity, uri)
                        uri.toString()
                    }
                }
                else -> result.notImplemented()
            }
        } catch (exception: Exception) {
            error(result, exception)
        }
    }

    private fun pick(result: MethodChannel.Result) {
        check(picker == null)
        stopPlayback()
        picker = result
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("audio/*"),
                PICK_AUDIO,
            )
        } catch (exception: Exception) {
            picker = null
            throw exception
        }
    }

    fun onActivityResult(request: Int, code: Int, data: Intent?) {
        if (request != PICK_AUDIO) return
        val reply = picker ?: return
        picker = null
        val uri = data?.data
        if (code != Activity.RESULT_OK || uri == null) {
            reply.success(null)
            return
        }
        work(reply) { importUri(uri) }
    }

    private fun importUri(uri: Uri): Map<String, Any> {
        val display = activity.contentResolver.query(
            uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null
        )?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "导入的音频"
        val extension = display.substringAfterLast('.', "")
            .lowercase().takeIf { it.matches(Regex("[a-z0-9]{1,8}")) } ?: "audio"
        val file = newFile("source", extension)
        try {
            activity.contentResolver.openInputStream(uri)!!.use { input ->
                file.outputStream().use { output ->
                    val chunk = ByteArray(65536)
                    var copied = 0
                    while (true) {
                        val count = input.read(chunk)
                        if (count < 0) break
                        copied += count
                        require(copied <= 128 * 1024 * 1024) { "The sound file is larger than 128 MB" }
                        output.write(chunk, 0, count)
                    }
                }
            }
            return metadata(file, display.substringBeforeLast('.').ifBlank { "导入的音频" })
        } catch (exception: Exception) {
            file.delete()
            throw exception
        }
    }

    private fun requestRecording(result: MethodChannel.Result) {
        check(permission == null && recording == null)
        if (activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
            startRecording()
            result.success(null)
        } else {
            permission = result
            activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), RECORD_PERMISSION)
        }
    }

    fun onRequestPermissionsResult(request: Int, grants: IntArray) {
        if (request != RECORD_PERMISSION) return
        val reply = permission ?: return
        permission = null
        if (grants.firstOrNull() != PackageManager.PERMISSION_GRANTED) {
            reply.error("microphone", "请在系统设置中允许使用麦克风。", null)
            return
        }
        runCatching { startRecording() }
            .onSuccess { reply.success(null) }
            .onFailure { error(reply, it) }
    }

    @Suppress("DEPRECATION")
    private fun startRecording() {
        stopPlayback()
        val file = newFile("source", "m4a")
        val capture = if (Build.VERSION.SDK_INT >= 31) MediaRecorder(activity) else MediaRecorder()
        try {
            capture.setAudioSource(MediaRecorder.AudioSource.MIC)
            capture.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            capture.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            capture.setAudioChannels(1)
            capture.setAudioSamplingRate(44100)
            capture.setMaxDuration(MAX_TONE_MS.toInt())
            capture.setOutputFile(file.path)
            capture.prepare()
            capture.start()
            recorder = capture
            recording = file
        } catch (exception: Exception) {
            capture.release()
            file.delete()
            throw exception
        }
    }

    private fun releaseRecorder() {
        recorder?.let {
            runCatching { it.stop() }
            it.release()
        }
        recorder = null
    }

    private fun clearRecording() {
        releaseRecorder()
        recording?.delete()
        recording = null
    }

    private fun finishRecording(result: MethodChannel.Result) {
        val file = checkNotNull(recording) { "No recording" }
        releaseRecorder()
        recording = null
        work(result) {
            try {
                metadata(file, "我的录音")
            } catch (exception: Exception) {
                file.delete()
                throw exception
            }
        }
    }

    private fun metadata(file: File, name: String): Map<String, Any> {
        val retriever = MediaMetadataRetriever()
        try {
            retriever.setDataSource(file.path)
            val duration = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 0
            require(duration in MIN_TONE_MS..Int.MAX_VALUE.toLong())
            return mapOf("token" to file.name, "name" to name, "lengthMs" to duration.toInt())
        } finally {
            retriever.release()
        }
    }

    private fun play(file: File, draft: Boolean, result: MethodChannel.Result) {
        check(file.isFile) { "Sound file missing" }
        val active = MediaPlayer()
        player = active
        previewFile = if (draft) file else null
        active.setOnCompletionListener { if (player == it) stopPlayback() }
        active.setOnErrorListener { failed, _, _ ->
            if (player == failed) stopPlayback()
            true
        }
        try {
            active.setDataSource(file.path)
            active.prepare()
            active.start()
            result.success(null)
        } catch (exception: Exception) {
            stopPlayback()
            throw exception
        }
    }

    private fun stopPlayback() {
        playbackGeneration++
        player?.release()
        player = null
        previewFile?.delete()
        previewFile = null
    }

    private fun render(call: MethodCall, file: File) {
        val start = (call.argument<Number>("startMs") ?: error("Missing start")).toLong()
        val end = (call.argument<Number>("endMs") ?: error("Missing end")).toLong()
        ToneClip.render(source(call), file, start, end)
    }

    private fun source(call: MethodCall): File {
        val token = call.argument<String>("token")!!
        require(token.matches(Regex("source_[a-f0-9]{32}\\.[a-z0-9]{1,8}")))
        return File(temporary, token)
    }

    private fun tone(call: MethodCall): File {
        val id = call.argument<String>("id")!!
        require(id in listOf("berry_bell", "moon_glow") || id.matches(Regex("custom_[a-f0-9]{32}")))
        return File(library, "$id.wav")
    }

    private fun newFile(prefix: String, extension: String) =
        File(temporary, "${prefix}_${UUID.randomUUID().toString().replace("-", "")}.$extension")

    private fun saveAtomically(file: File, write: (File) -> Unit) {
        val draft = File.createTempFile("tone_", ".tmp", library)
        try {
            write(draft)
            check(draft.renameTo(file))
        } finally {
            draft.delete()
        }
    }

    private fun work(result: MethodChannel.Result, operation: () -> Any?) {
        worker.execute {
            runCatching(operation).onSuccess { value -> main.post { result.success(value) } }
                .onFailure { exception -> main.post { error(result, exception) } }
        }
    }

    private fun error(result: MethodChannel.Result, exception: Throwable) {
        result.error("audio", "无法处理这段声音，请检查文件格式或重试。", exception.message)
    }

    fun pause() {
        stopPlayback()
        clearRecording()
    }

    fun close() {
        closed = true
        pause()
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    companion object {
        private const val PICK_AUDIO = 1417
        private const val RECORD_PERMISSION = 1418
    }
}
