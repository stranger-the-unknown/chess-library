package io.github.strangertheunknown.chesslibrary

import java.nio.ByteBuffer
import java.nio.ByteOrder

/** Only the first cue after a media-volume change needs a soft start. */
internal class VolumeTransition(initial: Int) {
    private var level = initial
    private var pending = false

    fun volumeKey() { pending = true }

    fun changed(current: Int): Boolean {
        val changed = pending || current != level
        level = current
        pending = false
        return changed
    }

    companion object {
        private const val RATE = 44100
        const val LEAD = RATE * 32 / 1000
        const val RAMP = RATE * 5 / 1000

        // Give the output a short silent lead-in before the attack. Smoothstep
        // has zero slope at both ends. Leave the recording PCM untouched.
        fun guardedWav(samples: ShortArray): ByteArray {
            val bytes = (samples.size + LEAD) * 2
            val out = ByteBuffer.allocate(44 + bytes).order(ByteOrder.LITTLE_ENDIAN)
            out.put("RIFF".toByteArray()).putInt(36 + bytes)
            out.put("WAVEfmt ".toByteArray()).putInt(16).putShort(1).putShort(1)
            out.putInt(RATE).putInt(RATE * 2).putShort(2).putShort(16)
            out.put("data".toByteArray()).putInt(bytes)
            out.position(44 + LEAD * 2)
            val n = minOf(samples.size, RAMP)
            for (i in 0 until n) {
                val x = i.toDouble() / RAMP
                out.putShort((samples[i] * x * x * (3 - 2 * x)).toInt().toShort())
            }
            out.asShortBuffer().put(samples, n, samples.size - n)
            return out.array()
        }
    }
}
