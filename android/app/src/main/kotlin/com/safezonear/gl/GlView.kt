package com.safezonear.gl

import android.content.Context
import android.graphics.SurfaceTexture
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLExt
import android.opengl.EGLSurface
import android.opengl.GLES30
import android.os.Handler
import android.os.HandlerThread
import android.view.Choreographer
import android.view.TextureView
import com.safezonear.services.AppLog
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/** What a [GlView] draws. Every call happens on the view's own drawing thread, with GL ready to use. */
interface GlScene {
    /** GL objects must be created (again): this is a fresh context. */
    fun onContextCreated()
    fun onSizeChanged(width: Int, height: Int)

    /** Draws one frame. */
    fun onDraw(frameTimeNanos: Long)

    /** The context is about to go away. */
    fun onContextDestroyed() {}
}

/**
 * An OpenGL ES 3 view that behaves like any other view: it clips, fades, scrolls, and blends with what
 * is behind it. Frames are drawn on a thread of their own, in step with the display, so a busy screen
 * doesn't slow the picture down or the other way around. It draws only when asked, unless it is
 * [isContinuous].
 */
class GlView(context: Context, private val scene: GlScene) : TextureView(context), TextureView.SurfaceTextureListener {
    /** Keep drawing at the display's rate, for live camera pictures. */
    @Volatile var isContinuous = false
        set(value) {
            field = value
            if (value) requestRender()
        }

    private var thread: RenderThread? = null

    init {
        isOpaque = false
        surfaceTextureListener = this
    }

    fun requestRender() {
        thread?.requestRender()
    }

    override fun onSurfaceTextureAvailable(surface: SurfaceTexture, width: Int, height: Int) {
        thread = RenderThread(surface, width, height).also { it.start() }
    }

    override fun onSurfaceTextureSizeChanged(surface: SurfaceTexture, width: Int, height: Int) {
        thread?.resize(width, height)
    }

    override fun onSurfaceTextureDestroyed(surface: SurfaceTexture): Boolean {
        thread?.finish()
        thread = null
        return true
    }

    override fun onSurfaceTextureUpdated(surface: SurfaceTexture) {}

    private inner class RenderThread(private val surface: SurfaceTexture, private var width: Int, private var height: Int) : Choreographer.FrameCallback {
        private val looperThread = HandlerThread("SafeZone GL", android.os.Process.THREAD_PRIORITY_DISPLAY)
        private lateinit var handler: Handler
        private var display: EGLDisplay = EGL14.EGL_NO_DISPLAY
        private var context: EGLContext = EGL14.EGL_NO_CONTEXT
        private var window: EGLSurface = EGL14.EGL_NO_SURFACE
        private var isReady = false
        private var isScheduled = false

        fun start() {
            looperThread.start()
            handler = Handler(looperThread.looper)
            handler.post {
                isReady = createContext()
                if (!isReady) return@post
                scene.onContextCreated()
                scene.onSizeChanged(width, height)
                schedule()
            }
        }

        fun requestRender() {
            handler.post(::schedule)
        }

        fun resize(width: Int, height: Int) {
            handler.post {
                this.width = width
                this.height = height
                if (isReady) {
                    scene.onSizeChanged(width, height)
                    schedule()
                }
            }
        }

        /** Stops drawing and frees everything before the surface goes away. */
        fun finish() {
            val done = CountDownLatch(1)
            handler.post {
                Choreographer.getInstance().removeFrameCallback(this)
                if (isReady) scene.onContextDestroyed()
                isReady = false
                destroyContext()
                done.countDown()
                looperThread.quitSafely()
            }
            done.await(500, TimeUnit.MILLISECONDS)
        }

        private fun schedule() {
            if (isScheduled || !isReady) return
            isScheduled = true
            Choreographer.getInstance().postFrameCallback(this)
        }

        override fun doFrame(frameTimeNanos: Long) {
            isScheduled = false
            if (!isReady) return
            scene.onDraw(frameTimeNanos)
            EGLExt.eglPresentationTimeANDROID(display, window, frameTimeNanos)
            if (!EGL14.eglSwapBuffers(display, window)) return
            if (isContinuous) schedule()
        }

        private fun createContext(): Boolean {
            display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
            val version = IntArray(2)
            if (!EGL14.eglInitialize(display, version, 0, version, 1)) return fail("initialize")
            val config = chooseConfig(samples = 4) ?: chooseConfig(samples = 0) ?: return fail("choose a config")
            context = EGL14.eglCreateContext(display, config, EGL14.EGL_NO_CONTEXT, intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 3, EGL14.EGL_NONE), 0)
            if (context == EGL14.EGL_NO_CONTEXT) return fail("create a context")
            window = EGL14.eglCreateWindowSurface(display, config, surface, intArrayOf(EGL14.EGL_NONE), 0)
            if (window == EGL14.EGL_NO_SURFACE || !EGL14.eglMakeCurrent(display, window, window, context)) return fail("attach the view")
            return true
        }

        private fun fail(step: String): Boolean {
            AppLog.ar("OpenGL couldn't $step (0x${Integer.toHexString(EGL14.eglGetError())})")
            destroyContext()
            return false
        }

        private fun chooseConfig(samples: Int): EGLConfig? {
            val attributes = intArrayOf(
                EGL14.EGL_RENDERABLE_TYPE, EGLExt.EGL_OPENGL_ES3_BIT_KHR,
                EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8, EGL14.EGL_BLUE_SIZE, 8, EGL14.EGL_ALPHA_SIZE, 8,
                EGL14.EGL_DEPTH_SIZE, 24,
                EGL14.EGL_SAMPLE_BUFFERS, if (samples > 0) 1 else 0, EGL14.EGL_SAMPLES, samples,
                EGL14.EGL_NONE,
            )
            val configs = arrayOfNulls<EGLConfig>(1)
            val count = IntArray(1)
            return if (EGL14.eglChooseConfig(display, attributes, 0, configs, 0, 1, count, 0) && count[0] > 0) configs[0] else null
        }

        private fun destroyContext() {
            if (display == EGL14.EGL_NO_DISPLAY) return
            EGL14.eglMakeCurrent(display, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
            if (window != EGL14.EGL_NO_SURFACE) EGL14.eglDestroySurface(display, window)
            if (context != EGL14.EGL_NO_CONTEXT) EGL14.eglDestroyContext(display, context)
            EGL14.eglReleaseThread()
            window = EGL14.EGL_NO_SURFACE
            context = EGL14.EGL_NO_CONTEXT
            display = EGL14.EGL_NO_DISPLAY
        }
    }
}

/** A linked shader program with its uniforms looked up once. */
class Program(vertex: String, fragment: String) {
    private val id = GLES30.glCreateProgram()
    private val locations = HashMap<String, Int>()

    init {
        val shaders = listOf(GLES30.GL_VERTEX_SHADER to vertex, GLES30.GL_FRAGMENT_SHADER to fragment).map { (type, source) ->
            GLES30.glCreateShader(type).also { shader ->
                GLES30.glShaderSource(shader, source)
                GLES30.glCompileShader(shader)
                val status = IntArray(1)
                GLES30.glGetShaderiv(shader, GLES30.GL_COMPILE_STATUS, status, 0)
                if (status[0] == 0) AppLog.ar("A shader didn't compile: ${GLES30.glGetShaderInfoLog(shader)}")
                GLES30.glAttachShader(id, shader)
            }
        }
        GLES30.glLinkProgram(id)
        val status = IntArray(1)
        GLES30.glGetProgramiv(id, GLES30.GL_LINK_STATUS, status, 0)
        if (status[0] == 0) AppLog.ar("A shader program didn't link: ${GLES30.glGetProgramInfoLog(id)}")
        shaders.forEach(GLES30::glDeleteShader)
    }

    fun use() = GLES30.glUseProgram(id)
    private fun location(name: String) = locations.getOrPut(name) { GLES30.glGetUniformLocation(id, name) }

    fun matrix(name: String, value: FloatArray) = GLES30.glUniformMatrix4fv(location(name), 1, false, value, 0)
    fun set(name: String, x: Float) = GLES30.glUniform1f(location(name), x)
    fun set(name: String, x: Float, y: Float, z: Float) = GLES30.glUniform3f(location(name), x, y, z)
    fun set(name: String, x: Float, y: Float, z: Float, w: Float) = GLES30.glUniform4f(location(name), x, y, z, w)
    fun sampler(name: String, unit: Int) = GLES30.glUniform1i(location(name), unit)
    fun delete() = GLES30.glDeleteProgram(id)
}
