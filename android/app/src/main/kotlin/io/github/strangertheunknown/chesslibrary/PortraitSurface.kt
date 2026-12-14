package io.github.strangertheunknown.chesslibrary

import android.graphics.SurfaceTexture
import android.opengl.EGL14 as EGL
import android.opengl.EGLExt
import android.opengl.GLES11Ext.GL_TEXTURE_EXTERNAL_OES
import android.opengl.GLES20 as GL
import android.os.Handler
import android.os.HandlerThread
import android.view.Surface
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.FutureTask
import java.util.concurrent.TimeUnit

/**
 * Mirror the display at its own aspect ratio, then sample just the centered
 * RecordingFrame into the encoder. Using a 9:16 virtual display directly
 * would letterbox tall phones. No CPU readback of video frames.
 */
internal class PortraitSurface(
    private val output: Surface,
    private val sourceWidth: Int,
    private val sourceHeight: Int,
    private val onFailure: (Exception) -> Unit,
) {
    private val thread = HandlerThread("record-portrait").apply { start() }
    private val handler = Handler(thread.looper)
    private var display = EGL.EGL_NO_DISPLAY
    private var context = EGL.EGL_NO_CONTEXT
    private var window = EGL.EGL_NO_SURFACE
    private var texture: SurfaceTexture? = null
    private var input: Surface? = null
    private var matrixLocation = -1
    private val vertices = ByteBuffer.allocateDirect(32).order(ByteOrder.nativeOrder()).asFloatBuffer()
    private val matrix = FloatArray(16)
    private var lastFrame = 0L
    @Volatile private var closed = false

    fun open(): Surface {
        val init = FutureTask { initialize() }
        check(handler.post(init))
        return init.get(4, TimeUnit.SECONDS)
    }

    private fun initialize(): Surface {
        display = EGL.eglGetDisplay(EGL.EGL_DEFAULT_DISPLAY)
        check(EGL.eglInitialize(display, null, 0, null, 0))
        val attrs = intArrayOf(
            EGL.EGL_RENDERABLE_TYPE, EGL.EGL_OPENGL_ES2_BIT,
            EGL.EGL_SURFACE_TYPE, EGL.EGL_WINDOW_BIT,
            EGL.EGL_RED_SIZE, 8, EGL.EGL_GREEN_SIZE, 8, EGL.EGL_BLUE_SIZE, 8,
            0x3142, 1, // EGL_RECORDABLE_ANDROID
            EGL.EGL_NONE,
        )
        val configs = arrayOfNulls<android.opengl.EGLConfig>(1)
        val count = IntArray(1)
        check(EGL.eglChooseConfig(display, attrs, 0, configs, 0, 1, count, 0) && count[0] > 0)
        context = EGL.eglCreateContext(display, configs[0], EGL.EGL_NO_CONTEXT,
            intArrayOf(EGL.EGL_CONTEXT_CLIENT_VERSION, 2, EGL.EGL_NONE), 0)
        check(context != EGL.EGL_NO_CONTEXT)
        window = EGL.eglCreateWindowSurface(display, configs[0], output, intArrayOf(EGL.EGL_NONE), 0)
        check(window != EGL.EGL_NO_SURFACE && EGL.eglMakeCurrent(display, window, window, context))

        val program = GL.glCreateProgram()
        fun attach(type: Int, code: String) {
            val shader = GL.glCreateShader(type)
            GL.glShaderSource(shader, code)
            GL.glCompileShader(shader)
            val status = IntArray(1)
            GL.glGetShaderiv(shader, GL.GL_COMPILE_STATUS, status, 0)
            check(status[0] == GL.GL_TRUE) { GL.glGetShaderInfoLog(shader) }
            GL.glAttachShader(program, shader)
            GL.glDeleteShader(shader)
        }
        attach(GL.GL_VERTEX_SHADER, """
            attribute vec2 position;
            uniform mat4 transform;
            uniform vec2 crop;
            varying vec2 uv;
            void main() {
                gl_Position = vec4(position, 0.0, 1.0);
                uv = (transform * vec4(0.5 + 0.5 * position * crop, 0.0, 1.0)).xy;
            }
        """)
        attach(GL.GL_FRAGMENT_SHADER, """
            #extension GL_OES_EGL_image_external : require
            precision mediump float;
            varying vec2 uv;
            uniform samplerExternalOES image;
            void main() { gl_FragColor = texture2D(image, uv); }
        """.trimIndent())
        GL.glLinkProgram(program)
        val ids = IntArray(1)
        GL.glGetProgramiv(program, GL.GL_LINK_STATUS, ids, 0)
        check(ids[0] == GL.GL_TRUE) { GL.glGetProgramInfoLog(program) }
        GL.glUseProgram(program)
        val pos = GL.glGetAttribLocation(program, "position")
        vertices.put(floatArrayOf(-1f,-1f, 1f,-1f, -1f,1f, 1f,1f)).position(0)
        GL.glEnableVertexAttribArray(pos)
        GL.glVertexAttribPointer(pos, 2, GL.GL_FLOAT, false, 0, vertices)
        val relative = (WIDTH * sourceHeight.toFloat()) / (HEIGHT * sourceWidth)
        GL.glUniform2f(GL.glGetUniformLocation(program, "crop"),
            minOf(1f, relative), minOf(1f, 1f / relative))
        matrixLocation = GL.glGetUniformLocation(program, "transform")
        GL.glViewport(0, 0, WIDTH, HEIGHT)
        GL.glGenTextures(1, ids, 0)
        GL.glBindTexture(GL_TEXTURE_EXTERNAL_OES, ids[0])
        for (param in intArrayOf(GL.GL_TEXTURE_MIN_FILTER, GL.GL_TEXTURE_MAG_FILTER)) {
            GL.glTexParameteri(GL_TEXTURE_EXTERNAL_OES, param, GL.GL_LINEAR)
        }
        for (param in intArrayOf(GL.GL_TEXTURE_WRAP_S, GL.GL_TEXTURE_WRAP_T)) {
            GL.glTexParameteri(GL_TEXTURE_EXTERNAL_OES, param, GL.GL_CLAMP_TO_EDGE)
        }
        check(GL.glGetError() == GL.GL_NO_ERROR)
        val stream = SurfaceTexture(ids[0])
        texture = stream
        stream.setDefaultBufferSize(sourceWidth, sourceHeight)
        stream.setOnFrameAvailableListener({ frame ->
            if (!closed) {
                try {
                    frame.updateTexImage()
                    val time = frame.timestamp.takeIf { it > 0L } ?: System.nanoTime()
                    // Allow for jitter on a 60 Hz display. Keep timestamps
                    // on the same monotonic clock as the recorded WAV cues.
                    if (time - lastFrame >= 30_000_000L) {
                        frame.getTransformMatrix(matrix)
                        GL.glUniformMatrix4fv(matrixLocation, 1, false, matrix, 0)
                        GL.glDrawArrays(GL.GL_TRIANGLE_STRIP, 0, 4)
                        check(EGLExt.eglPresentationTimeANDROID(display, window, time))
                        check(EGL.eglSwapBuffers(display, window))
                        lastFrame = time
                    }
                } catch (e: Exception) {
                    frame.setOnFrameAvailableListener(null)
                    if (!closed) onFailure(e)
                }
            }
        }, handler)
        return Surface(stream).also { input = it }
    }

    fun close() {
        if (closed) return
        closed = true
        val release = FutureTask {
            texture?.setOnFrameAvailableListener(null)
            input?.release()
            texture?.release()
            if (display != EGL.EGL_NO_DISPLAY) {
                EGL.eglMakeCurrent(display, EGL.EGL_NO_SURFACE, EGL.EGL_NO_SURFACE, EGL.EGL_NO_CONTEXT)
                if (window != EGL.EGL_NO_SURFACE) EGL.eglDestroySurface(display, window)
                if (context != EGL.EGL_NO_CONTEXT) EGL.eglDestroyContext(display, context)
                EGL.eglReleaseThread()
                EGL.eglTerminate(display)
            }
        }
        try {
            handler.post(release)
            release.get(2, TimeUnit.SECONDS)
        } finally {
            thread.quitSafely()
        }
    }

    companion object {
        const val WIDTH = 1080
        const val HEIGHT = 1920
    }
}
