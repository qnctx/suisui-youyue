package io.github.qnctx.suisui_youyue

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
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
                "pick" -> pick(PICK_AUDIO, result)
                "pickSystemTone" -> pick(PICK_SYSTEM_TONE, result)
                "record" -> requestRecording(result)
                "finishRecording" -> finishRecording(result)
                "cancelRecording" -> { clearRecording(); result.success(null) }
                "discard" -> work(result) { source(call).delete(); null }
                "playTone" -> {
                    val file = if (call.argument<Boolean>("reminder") == true) {
                        checkNotNull(reminderTone(call)) { "Default sound is silent" }
                    } else tone(call)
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
                    val file = tone(call, builtinOnly = true)
                    if (!file.isFile) {
                        val data = call.argument<ByteArray>("data")!!
                        saveAtomically(file) { it.writeBytes(data) }
                    }
                    null
                }
                "toneData" -> work(result) { toneData(call) }
                "installReminder" -> work(result) {
                    val file = reminderTone(call)
                    if (file != null) {
                        val data = checkNotNull(call.argument<ByteArray>("data"))
                        saveAtomically(file) { it.writeBytes(data) }
                    }
                    null
                }
                "removeTone" -> work(result) {
                    val file = tone(call)
                    if (Build.VERSION.SDK_INT >= 26) {
                        activity.getSystemService(NotificationManager::class.java)
                            .deleteNotificationChannel("annual_sound_${file.nameWithoutExtension}")
                        activity.getSystemService(NotificationManager::class.java)
                            .deleteNotificationChannel("annual_long29_v1_${file.nameWithoutExtension}")
                    }
                    if (file.isFile) {
                        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.tones", file)
                        activity.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        check(file.delete())
                    }
                    reminderTone(call)?.takeIf { it.isFile }?.let {
                        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.tones", it)
                        activity.revokeUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        check(it.delete())
                    }
                    null
                }
                "notificationSound" -> work(result) {
                    val file = reminderTone(call)
                    if (file == null || !file.isFile) null else {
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

    private fun pick(request: Int, result: MethodChannel.Result) {
        check(picker == null)
        stopPlayback()
        picker = result
        val intent = if (request == PICK_SYSTEM_TONE) {
            Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
                .putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_NOTIFICATION)
                .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, false)
                .putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                .putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "手机系统铃声")
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT)
                .addCategory(Intent.CATEGORY_OPENABLE)
                .setType("audio/*")
        }
        try {
            activity.startActivityForResult(intent, request)
        } catch (exception: Exception) {
            picker = null
            if (request == PICK_SYSTEM_TONE && exception is ActivityNotFoundException) {
                result.error("system_picker", "这台手机没有提供系统铃声选择器。可以从文件导入。", null)
            } else {
                throw exception
            }
        }
    }

    @Suppress("DEPRECATION")
    fun onActivityResult(request: Int, code: Int, data: Intent?) {
        if (request != PICK_AUDIO && request != PICK_SYSTEM_TONE) return
        val reply = picker ?: return
        picker = null
        val system = request == PICK_SYSTEM_TONE
        val uri = if (system) data?.getParcelableExtra<Uri>(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
            else data?.data
        if (code != Activity.RESULT_OK || uri == null) {
            reply.success(null)
            return
        }
        work(reply) { importUri(uri, system) }
    }

    private fun importUri(uri: Uri, system: Boolean): Map<String, Any> {
        if (system) require(uri.scheme == ContentResolver.SCHEME_CONTENT)
        val title = if (system && uri.authority == MediaStore.AUTHORITY) {
            activity.contentResolver.query(
                uri, arrayOf(MediaStore.Audio.Media.TITLE), null, null, null
            )?.use { if (it.moveToFirst()) it.getString(0) else null }
        } else null
        val display = activity.contentResolver.query(
            uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null
        )?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "导入的音频"
        val name = title?.takeIf { it.isNotBlank() }
            ?: display.substringBeforeLast('.').ifBlank { "导入的音频" }
        val extension = display.substringAfterLast('.', "")
            .lowercase().takeIf { it.matches(Regex("[a-z0-9]{1,8}")) } ?: "audio"
        val file = newFile("source", extension)
        val digest = if (system) MessageDigest.getInstance("SHA-256") else null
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
                        digest?.update(chunk, 0, count)
                    }
                }
            }
            val source = metadata(file, name)
            if (digest == null) return source
            val key = digest.digest().take(16).joinToString("") {
                (it.toInt() and 0xff).toString(16).padStart(2, '0')
            }
            return source + ("systemKey" to key)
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

    private fun reminderTone(call: MethodCall): File? {
        val id = checkNotNull(call.argument<String>("id"))
        val key = if (id == "system") {
            val uri = RingtoneManager.getActualDefaultRingtoneUri(activity, RingtoneManager.TYPE_NOTIFICATION)
                ?: return null
            val digest = MessageDigest.getInstance("SHA-256").digest(uri.toString().toByteArray())
                .take(8).joinToString("") { (it.toInt() and 0xff).toString(16).padStart(2, '0') }
            "system_$digest"
        } else {
            tone(call)
            id
        }
        return File(library, "long29_v1_$key.wav")
    }

    private fun toneData(call: MethodCall): ByteArray? {
        if (call.argument<String>("id") != "system") return tone(call).readBytes()
        val uri = RingtoneManager.getActualDefaultRingtoneUri(activity, RingtoneManager.TYPE_NOTIFICATION)
            ?: return null
        val original = newFile("source", "audio")
        val decoded = newFile("preview", "wav")
        try {
            val input = if (Build.VERSION.SDK_INT >= 29) {
                RingtoneManager.openDefaultRingtoneUri(
                    activity, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                )?.createInputStream()
            } else activity.contentResolver.openInputStream(uri)
            checkNotNull(input) { "Default sound could not be read" }.use { source ->
                original.outputStream().use { output ->
                    val buffer = ByteArray(65536)
                    var size = 0
                    while (true) {
                        val count = source.read(buffer)
                        if (count < 0) break
                        size += count
                        require(size <= 128 * 1024 * 1024)
                        output.write(buffer, 0, count)
                    }
                }
            }
            val duration = (metadata(original, "系统默认")["lengthMs"] as Number).toLong()
            ToneClip.render(original, decoded, 0, minOf(duration, MAX_TONE_MS))
            return decoded.readBytes()
        } finally {
            original.delete()
            decoded.delete()
        }
    }

    private fun source(call: MethodCall): File {
        val token = call.argument<String>("token")!!
        require(token.matches(Regex("source_[a-f0-9]{32}\\.[a-z0-9]{1,8}")))
        return File(temporary, token)
    }

    private fun tone(call: MethodCall, builtinOnly: Boolean = false): File {
        val id = call.argument<String>("id")!!
        val builtin = id == "berry_bell" || id == "moon_glow" || PRESET_ID.matches(id)
        require(builtin || (!builtinOnly && CUSTOM_ID.matches(id)))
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
        private const val PICK_SYSTEM_TONE = 1419
        private val PRESET_ID = Regex("preset_[a-z][a-z0-9_]{0,39}")
        private val CUSTOM_ID = Regex("custom_[a-f0-9]{32}")
    }
}
