package io.github.qnctx.suisui_youyue

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.SystemClock
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.ceil

internal const val MIN_TONE_MS = 200L
internal const val MAX_TONE_MS = 29000L

internal object ToneClip {
    fun render(source: File, destination: File, startMs: Long, endMs: Long) {
        require(startMs >= 0 && endMs - startMs in MIN_TONE_MS..MAX_TONE_MS)
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(source.path)
            val track = (0 until extractor.trackCount).firstOrNull {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            } ?: error("No audio track")
            extractor.selectTrack(track)
            val format = extractor.getTrackFormat(track)
            extractor.seekTo(startMs * 1000, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            format.setInteger(MediaFormat.KEY_PCM_ENCODING, AudioFormat.ENCODING_PCM_16BIT)
            val decoder = MediaCodec.createDecoderByType(format.getString(MediaFormat.KEY_MIME)!!)
            try {
                decoder.configure(format, null, null, 0)
                decoder.start()
                RandomAccessFile(destination, "rw").use { file ->
                    file.setLength(0)
                    file.seek(44)
                    decode(extractor, decoder, file, startMs * 1000, endMs * 1000)
                }
            } finally {
                decoder.release()
            }
        } finally {
            extractor.release()
        }
    }

    private fun decode(
        extractor: MediaExtractor,
        decoder: MediaCodec,
        output: RandomAccessFile,
        start: Long,
        end: Long,
    ) {
        val info = MediaCodec.BufferInfo()
        var inputEnded = false
        var sampleRate = 0
        var bytes = 0
        val deadline = SystemClock.elapsedRealtime() + 20000
        while (true) {
            check(SystemClock.elapsedRealtime() < deadline) { "Audio decoding timed out" }
            if (!inputEnded) {
                val input = decoder.dequeueInputBuffer(10000)
                if (input >= 0) {
                    val buffer = decoder.getInputBuffer(input)!!
                    buffer.clear()
                    val size = extractor.readSampleData(buffer, 0)
                    if (size < 0) {
                        decoder.queueInputBuffer(input, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                        inputEnded = true
                    } else {
                        decoder.queueInputBuffer(input, 0, size, extractor.sampleTime, 0)
                        extractor.advance()
                    }
                }
            }
            val index = decoder.dequeueOutputBuffer(info, 10000)
            if (index < 0) continue
            try {
                val eos = info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0
                if (info.size > 0 && info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG == 0) {
                    val format = decoder.outputFormat
                    val rate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                    val channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                    val encoding = if (format.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                        format.getInteger(MediaFormat.KEY_PCM_ENCODING)
                    } else AudioFormat.ENCODING_PCM_16BIT
                    require(rate in 8000..192000 && channels in 1..32)
                    check(encoding == AudioFormat.ENCODING_PCM_16BIT) { "Audio decoder did not produce PCM16" }
                    check(sampleRate == 0 || sampleRate == rate) { "The audio sample rate changed" }
                    sampleRate = rate
                    if (info.presentationTimeUs >= end) break
                    val buffer = decoder.getOutputBuffer(index)!!.order(ByteOrder.nativeOrder())
                    buffer.position(info.offset)
                    buffer.limit(info.offset + info.size)
                    val frames = info.size / (channels * 2)
                    val first = frameAt(start - info.presentationTimeUs, rate).coerceIn(0, frames)
                    val last = frameAt(end - info.presentationTimeUs, rate).coerceIn(first, frames)
                    val pcm = ByteBuffer.allocate((last - first) * 2).order(ByteOrder.LITTLE_ENDIAN)
                    buffer.position(info.offset + first * channels * 2)
                    for (frame in first until last) {
                        var sum = 0
                        repeat(channels) { sum += buffer.short }
                        pcm.putShort((sum / channels).toShort())
                    }
                    output.write(pcm.array())
                    bytes += pcm.position()
                    if (last < frames) break
                }
                if (eos) break
            } finally {
                decoder.releaseOutputBuffer(index, false)
            }
        }
        check(bytes > 0 && bytes * 1000L / (sampleRate * 2) >= MIN_TONE_MS - 2) {
            "The selected clip is empty or too short"
        }
        output.seek(0)
        output.write(waveHeader(bytes, sampleRate))
    }

    private fun frameAt(micros: Long, rate: Int) =
        ceil(micros.toDouble() * rate / 1000000).toInt()

    private fun waveHeader(bytes: Int, rate: Int) =
        ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN).apply {
            put("RIFF".toByteArray(Charsets.US_ASCII))
            putInt(bytes + 36)
            put("WAVEfmt ".toByteArray(Charsets.US_ASCII))
            putInt(16)
            putShort(1)
            putShort(1)
            putInt(rate)
            putInt(rate * 2)
            putShort(2)
            putShort(16)
            put("data".toByteArray(Charsets.US_ASCII))
            putInt(bytes)
        }.array()
}
