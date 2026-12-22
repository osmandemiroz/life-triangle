package com.safezonear.gl

import android.opengl.GLES30
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.layout.layout
import com.safezonear.features.review.rgb
import com.safezonear.model.Mat4
import com.safezonear.model.RGBColor
import com.safezonear.model.Vec3
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

/** One thing to draw in one frame. */
class DrawItem(
    val mesh: Mesh,
    val transform: Mat4,
    /** Mixed into the item's own colors by [tintAmount]. */
    val tint: RGBColor? = null,
    val tintAmount: Float = 0f,
    val opacity: Float = 1f,
    /** Drawn in its plain color, untouched by light: glows and markers. */
    val isUnlit: Boolean = false,
    val castsShadow: Boolean = true,
)

/** Everything needed to draw one frame. Never changed once made, so it can be handed between threads. */
class SceneFrame(
    val view: Mat4,
    val projection: Mat4,
    val eye: Vec3,
    val items: List<DrawItem>,
    /** What the shadows need to cover. */
    val center: Vec3,
    val radius: Float,
)

/**
 * Draws lit meshes with soft shadows. The light is a warm lamp from above one corner, a cool fill from
 * the other side, and an even glow from the surroundings, so a room reads clearly from any angle.
 */
class SceneRenderer {
    private class Uploaded(val array: Int, val buffers: IntArray)

    private var program: Program? = null
    private var depthProgram: Program? = null
    private val uploaded = HashMap<Mesh, Uploaded>()
    private var shadowTexture = 0
    private var shadowTarget = 0

    fun create() {
        uploaded.clear()
        program = Program(VERTEX, FRAGMENT)
        depthProgram = Program(DEPTH_VERTEX, DEPTH_FRAGMENT)
        createShadowMap()
    }

    fun destroy() {
        uploaded.values.forEach(::free)
        uploaded.clear()
        program?.delete()
        depthProgram?.delete()
        GLES30.glDeleteFramebuffers(1, intArrayOf(shadowTarget), 0)
        GLES30.glDeleteTextures(1, intArrayOf(shadowTexture), 0)
    }

    private fun free(item: Uploaded) {
        GLES30.glDeleteVertexArrays(1, intArrayOf(item.array), 0)
        GLES30.glDeleteBuffers(2, item.buffers, 0)
    }

    /** Draws a frame into the current target, over whatever is already there. */
    fun draw(frame: SceneFrame, width: Int, height: Int) {
        val program = program ?: return
        // Free what the scene no longer uses, such as a room that has just been rebuilt.
        val used = frame.items.mapTo(HashSet()) { it.mesh }
        uploaded.keys.filterNot(used::contains).forEach { free(uploaded.remove(it)!!) }

        val light = lightMatrix(frame)
        drawShadows(frame, light)

        GLES30.glViewport(0, 0, width, height)
        GLES30.glEnable(GLES30.GL_DEPTH_TEST)
        GLES30.glEnable(GLES30.GL_CULL_FACE)
        program.use()
        program.matrix("uViewProjection", (frame.projection * frame.view).m)
        program.matrix("uLight", light.m)
        program.set("uEye", frame.eye.x, frame.eye.y, frame.eye.z)
        GLES30.glActiveTexture(GLES30.GL_TEXTURE0)
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, shadowTexture)
        program.sampler("uShadowMap", 0)

        frame.items.forEach { if (it.opacity >= 1f && !it.isUnlit) drawItem(program, it, glass = false) }
        // See-through things after the solid ones, without hiding what is behind them.
        GLES30.glEnable(GLES30.GL_BLEND)
        GLES30.glBlendFuncSeparate(GLES30.GL_SRC_ALPHA, GLES30.GL_ONE_MINUS_SRC_ALPHA, GLES30.GL_ONE, GLES30.GL_ONE_MINUS_SRC_ALPHA)
        GLES30.glDepthMask(false)
        frame.items.forEach { item ->
            if (item.opacity < 1f || item.isUnlit) {
                drawItem(program, item, glass = false)
                drawItem(program, item, glass = true)
            } else if (item.mesh.glassCount > 0) drawItem(program, item, glass = true)
        }
        GLES30.glDepthMask(true)
        GLES30.glDisable(GLES30.GL_BLEND)
        GLES30.glBindVertexArray(0)
    }

    private fun drawItem(program: Program, item: DrawItem, glass: Boolean) {
        val count = if (glass) item.mesh.glassCount else item.mesh.opaqueCount
        if (count == 0) return
        program.matrix("uModel", item.transform.m)
        val tint = item.tint
        program.set("uTint", tint?.r ?: 0f, tint?.g ?: 0f, tint?.b ?: 0f, if (tint == null) 0f else item.tintAmount)
        program.set("uOpacity", item.opacity)
        program.set("uUnlit", if (item.isUnlit) 1f else 0f)
        GLES30.glBindVertexArray(upload(item.mesh).array)
        GLES30.glDrawElements(GLES30.GL_TRIANGLES, count, GLES30.GL_UNSIGNED_INT, if (glass) item.mesh.opaqueCount * 4 else 0)
    }

    private fun drawShadows(frame: SceneFrame, light: Mat4) {
        val depthProgram = depthProgram ?: return
        val target = IntArray(1)
        GLES30.glGetIntegerv(GLES30.GL_FRAMEBUFFER_BINDING, target, 0)
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, shadowTarget)
        GLES30.glViewport(0, 0, SHADOW_SIZE, SHADOW_SIZE)
        GLES30.glEnable(GLES30.GL_DEPTH_TEST)
        GLES30.glDepthMask(true)
        GLES30.glClear(GLES30.GL_DEPTH_BUFFER_BIT)
        GLES30.glEnable(GLES30.GL_POLYGON_OFFSET_FILL)
        GLES30.glPolygonOffset(2f, 4f)
        depthProgram.use()
        frame.items.forEach { item ->
            if (!item.castsShadow || item.isUnlit || item.opacity < 1f || item.mesh.opaqueCount == 0) return@forEach
            depthProgram.matrix("uMatrix", (light * item.transform).m)
            GLES30.glBindVertexArray(upload(item.mesh).array)
            GLES30.glDrawElements(GLES30.GL_TRIANGLES, item.mesh.opaqueCount, GLES30.GL_UNSIGNED_INT, 0)
        }
        GLES30.glDisable(GLES30.GL_POLYGON_OFFSET_FILL)
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, target[0])
    }

    private fun lightMatrix(frame: SceneFrame): Mat4 {
        val reach = frame.radius * 1.35f
        val view = Mat4.lookAt(frame.center + LIGHT * (reach * 2.5f), frame.center)
        return Mat4.orthographic(reach, reach, reach * 0.5f, reach * 5f) * view
    }

    private fun upload(mesh: Mesh): Uploaded = uploaded.getOrPut(mesh) {
        val array = IntArray(1)
        val buffers = IntArray(2)
        GLES30.glGenVertexArrays(1, array, 0)
        GLES30.glGenBuffers(2, buffers, 0)
        GLES30.glBindVertexArray(array[0])
        GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, buffers[0])
        GLES30.glBufferData(GLES30.GL_ARRAY_BUFFER, mesh.vertices.capacity(), mesh.vertices, GLES30.GL_STATIC_DRAW)
        GLES30.glBindBuffer(GLES30.GL_ELEMENT_ARRAY_BUFFER, buffers[1])
        GLES30.glBufferData(GLES30.GL_ELEMENT_ARRAY_BUFFER, mesh.indices.capacity() * 4, mesh.indices, GLES30.GL_STATIC_DRAW)
        fun attribute(index: Int, size: Int, type: Int, normalized: Boolean, offset: Int) {
            GLES30.glEnableVertexAttribArray(index)
            GLES30.glVertexAttribPointer(index, size, type, normalized, Mesh.STRIDE, offset)
        }
        attribute(0, 3, GLES30.GL_FLOAT, false, 0)
        attribute(1, 3, GLES30.GL_FLOAT, false, 12)
        attribute(2, 4, GLES30.GL_UNSIGNED_BYTE, true, 24)
        attribute(3, 4, GLES30.GL_UNSIGNED_BYTE, true, 28)
        GLES30.glBindVertexArray(0)
        Uploaded(array[0], buffers)
    }

    private fun createShadowMap() {
        val ids = IntArray(1)
        GLES30.glGenTextures(1, ids, 0)
        shadowTexture = ids[0]
        GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, shadowTexture)
        GLES30.glTexImage2D(GLES30.GL_TEXTURE_2D, 0, GLES30.GL_DEPTH_COMPONENT24, SHADOW_SIZE, SHADOW_SIZE, 0, GLES30.GL_DEPTH_COMPONENT, GLES30.GL_UNSIGNED_INT, null)
        fun parameter(name: Int, value: Int) = GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, name, value)
        parameter(GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR)
        parameter(GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR)
        parameter(GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_CLAMP_TO_EDGE)
        parameter(GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_CLAMP_TO_EDGE)
        parameter(GLES30.GL_TEXTURE_COMPARE_MODE, GLES30.GL_COMPARE_REF_TO_TEXTURE)
        parameter(GLES30.GL_TEXTURE_COMPARE_FUNC, GLES30.GL_LEQUAL)
        GLES30.glGenFramebuffers(1, ids, 0)
        shadowTarget = ids[0]
        val target = IntArray(1)
        GLES30.glGetIntegerv(GLES30.GL_FRAMEBUFFER_BINDING, target, 0)
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, shadowTarget)
        GLES30.glFramebufferTexture2D(GLES30.GL_FRAMEBUFFER, GLES30.GL_DEPTH_ATTACHMENT, GLES30.GL_TEXTURE_2D, shadowTexture, 0)
        GLES30.glDrawBuffers(1, intArrayOf(GLES30.GL_NONE), 0)
        GLES30.glReadBuffer(GLES30.GL_NONE)
        GLES30.glBindFramebuffer(GLES30.GL_FRAMEBUFFER, target[0])
    }

    private companion object {
        const val SHADOW_SIZE = 1536

        /** Toward the main light. */
        val LIGHT = Vec3(2.5f, 6f, 3.5f).normalized()

        const val VERTEX = """#version 300 es
layout(location = 0) in vec3 aPosition;
layout(location = 1) in vec3 aNormal;
layout(location = 2) in vec4 aColor;
layout(location = 3) in vec4 aMaterial;
uniform mat4 uModel;
uniform mat4 uViewProjection;
uniform mat4 uLight;
out vec3 vWorld;
out vec3 vNormal;
out vec4 vColor;
out vec3 vMaterial;
out vec3 vShadow;
void main() {
    vec4 world = uModel * vec4(aPosition, 1.0);
    vWorld = world.xyz;
    vNormal = mat3(uModel) * aNormal;
    vColor = aColor;
    vMaterial = aMaterial.xyz;
    vShadow = (uLight * world).xyz * 0.5 + 0.5;
    gl_Position = uViewProjection * world;
}"""

        const val FRAGMENT = """#version 300 es
precision highp float;
precision highp sampler2DShadow;
in vec3 vWorld;
in vec3 vNormal;
in vec4 vColor;
in vec3 vMaterial;
in vec3 vShadow;
uniform vec3 uEye;
uniform vec4 uTint;
uniform float uOpacity;
uniform float uUnlit;
uniform sampler2DShadow uShadowMap;
out vec4 fragment;

const vec3 KEY = vec3(0.3388, 0.8131, 0.4743);
const vec3 FILL = vec3(-0.7428, 0.5571, -0.3714);

float shadow(float facing) {
    vec2 texel = 1.0 / vec2(textureSize(uShadowMap, 0));
    float depth = min(vShadow.z, 1.0) - mix(0.0022, 0.0006, facing);
    float sum = 0.0;
    for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++)
        sum += texture(uShadowMap, vec3(vShadow.xy + vec2(x, y) * texel * 1.4, depth));
    return sum / 9.0;
}

float highlight(vec3 n, vec3 v, vec3 l, float roughness) {
    vec3 h = normalize(l + v);
    float a = max(roughness * roughness, 0.02);
    float nh = max(dot(n, h), 0.0);
    float d = nh * nh * (a * a - 1.0) + 1.0;
    float k = (roughness + 1.0) * (roughness + 1.0) / 8.0;
    float nv = max(dot(n, v), 0.001);
    float nl = max(dot(n, l), 0.0);
    return min(a * a / (3.14159 * d * d) / (4.0 * (nl * (1.0 - k) + k) * (nv * (1.0 - k) + k)), 12.0) * nl;
}

// A plain photo studio: bright above, soft at the horizon, darker below.
vec3 surroundings(vec3 r, float roughness) {
    float up = smoothstep(-0.35 - roughness, 0.75 + roughness, r.y);
    float window = smoothstep(0.86 - roughness * 0.5, 1.0, dot(r, normalize(vec3(0.5, 0.45, -0.75)))) * (1.0 - roughness);
    return mix(vec3(0.24, 0.225, 0.21), vec3(0.94, 0.96, 1.0), up) + window * 0.9;
}

void main() {
    vec3 base = pow(vColor.rgb, vec3(2.2));
    base = mix(base, pow(uTint.rgb, vec3(2.2)), uTint.a);
    float opacity = vColor.a * uOpacity;
    if (uUnlit > 0.5) {
        fragment = vec4(pow(base, vec3(1.0 / 2.2)), opacity);
        return;
    }
    vec3 n = normalize(vNormal);
    vec3 v = normalize(uEye - vWorld);
    float roughness = vMaterial.x;
    float metallic = vMaterial.y;
    float coat = vMaterial.z;
    float keyFacing = max(dot(n, KEY), 0.0);
    float lit = keyFacing > 0.0 ? shadow(keyFacing) : 0.0;
    vec3 key = vec3(1.0, 0.965, 0.91) * 0.70 * lit;
    vec3 fill = vec3(0.90, 0.94, 1.0) * 0.20;
    vec3 ambient = mix(vec3(0.33, 0.31, 0.29), vec3(0.50, 0.505, 0.52), n.y * 0.5 + 0.5);
    vec3 diffuse = base * (1.0 - metallic) * (ambient + key * keyFacing + fill * max(dot(n, FILL), 0.0));

    vec3 f0 = mix(vec3(0.04), base, metallic);
    float grazing = pow(1.0 - max(dot(n, v), 0.0), 5.0);
    vec3 fresnel = f0 + (max(vec3(1.0 - roughness), f0) - f0) * grazing;
    vec3 r = reflect(-v, n);
    vec3 specular = f0 * (key * highlight(n, v, KEY, roughness) + fill * highlight(n, v, FILL, roughness)) * 1.6;
    specular += fresnel * surroundings(r, roughness) * mix(0.35, 1.0, max(metallic, 1.0 - roughness));
    float coatFresnel = coat * (0.04 + 0.96 * grazing);
    specular += coatFresnel * surroundings(r, 0.05) * 0.8 + coat * 0.04 * key * highlight(n, v, KEY, 0.12) * 1.6;

    vec3 color = diffuse + specular;
    // Rolls off the brightest parts instead of clipping them.
    color = mix(color, 1.0 - exp(-color * 1.6) * 0.8, smoothstep(0.7, 1.4, max(color.r, max(color.g, color.b))) * 0.5);
    fragment = vec4(pow(clamp(color, 0.0, 1.0), vec3(1.0 / 2.2)), opacity);
}"""

        const val DEPTH_VERTEX = """#version 300 es
layout(location = 0) in vec3 aPosition;
uniform mat4 uMatrix;
void main() { gl_Position = uMatrix * vec4(aPosition, 1.0); }"""

        const val DEPTH_FRAGMENT = """#version 300 es
precision mediump float;
void main() {}"""
    }
}
