#include "studio_text_shaper.h"

#include <EGL/egl.h>
#include <GLES2/gl2.h>

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static const char *kVertexSrc =
    "attribute vec2 aPos;\n"
    "attribute vec2 aUv;\n"
    "varying vec2 vUv;\n"
    "void main(){\n"
    "  vUv = aUv;\n"
    "  gl_Position = vec4(aPos, 0.0, 1.0);\n"
    "}\n";

/* SDF/MSDF glyph shader. Distance fields exist so glyphs stay sharp at
   arbitrary sizes. Stroke, blur, and shadow are derived from the same
   distance. This is not a color-font renderer. */
static const char *kFragmentSrc =
    "precision mediump float;\n"
    "varying vec2 vUv;\n"
    "uniform sampler2D uSdf;\n"
    "uniform int uChannels;\n"
    "uniform vec4 uFill;\n"
    "uniform vec4 uStroke;\n"
    "uniform float uStrokePx;\n"
    "uniform float uBlurPx;\n"
    "uniform vec2 uShadowOffset;\n"
    "uniform float uShadowBlurPx;\n"
    "uniform vec4 uShadow;\n"
    "uniform float uSpread;\n"
    "uniform vec2 uOutputSize;\n"
    "float median(float a, float b, float c){\n"
    "  return max(min(a,b), min(max(a,b), c));\n"
    "}\n"
    "float sdfAt(vec2 uv){\n"
    "  vec4 t = texture2D(uSdf, uv);\n"
    "  float n;\n"
    "  if (uChannels >= 3) n = median(t.r, t.g, t.b);\n"
    "  else n = t.r;\n"
    "  /* 0.5 is the edge; spread is the texel distance encoded as 0..1. */\n"
    "  return (n - 0.5) * 2.0 * uSpread;\n"
    "}\n"
    "float coverage(float dist, float width, float blur){\n"
    "  float w = max(blur, 0.75);\n"
    "  /* dist is positive outside. coverage=1 when dist < width. */\n"
    "  return 1.0 - smoothstep(width - w, width + w, dist);\n"
    "}\n"
    "void main(){\n"
    "  vec2 texel = 1.0 / uOutputSize;\n"
    "  float dist = sdfAt(vUv);\n"
    "  float fillCov = coverage(dist, 0.0, uBlurPx);\n"
    "  float strokeCov = 0.0;\n"
    "  if (uStrokePx > 0.0) {\n"
    "    float outer = coverage(dist, uStrokePx, uBlurPx);\n"
    "    strokeCov = max(outer - fillCov, 0.0);\n"
    "  }\n"
    "  vec2 suv = vUv - uShadowOffset * texel;\n"
    "  float shadowCov = 0.0;\n"
    "  if (uShadow.a > 0.0 && (uShadowOffset.x != 0.0 || uShadowOffset.y != 0.0 || uShadowBlurPx > 0.0)) {\n"
    "    if (suv.x >= 0.0 && suv.x <= 1.0 && suv.y >= 0.0 && suv.y <= 1.0) {\n"
    "      float sd = sdfAt(suv);\n"
    "      shadowCov = coverage(sd, uStrokePx, max(uShadowBlurPx, uBlurPx));\n"
    "    }\n"
    "  }\n"
    "  vec4 col = vec4(0.0);\n"
    "  col.rgb = uShadow.rgb;\n"
    "  col.a = uShadow.a * shadowCov;\n"
    "  /* Premultiplied-style over: stroke then fill on top of shadow. */\n"
    "  col.rgb = mix(col.rgb, uStroke.rgb, strokeCov * uStroke.a);\n"
    "  col.a = col.a + strokeCov * uStroke.a * (1.0 - col.a);\n"
    "  col.rgb = mix(col.rgb, uFill.rgb, fillCov * uFill.a);\n"
    "  col.a = col.a + fillCov * uFill.a * (1.0 - col.a);\n"
    "  gl_FragColor = col;\n"
    "}\n";

static void set_gpu_error(StudioSdfGpuResult *r, int status, const char *code) {
  r->status = status;
  memset(r->error_code, 0, sizeof(r->error_code));
  if (code) strncpy(r->error_code, code, sizeof(r->error_code) - 1);
}

static GLuint compile_shader(GLenum type, const char *src, char *log, size_t logsz) {
  GLuint sh = glCreateShader(type);
  glShaderSource(sh, 1, &src, NULL);
  glCompileShader(sh);
  GLint ok = 0;
  glGetShaderiv(sh, GL_COMPILE_STATUS, &ok);
  if (!ok) {
    if (log && logsz) glGetShaderInfoLog(sh, (GLsizei)logsz, NULL, log);
    glDeleteShader(sh);
    return 0;
  }
  return sh;
}

int studio_sdf_gpu_render(const StudioSdfGpuRequest *request,
                          StudioSdfGpuResult **out) {
  StudioSdfGpuResult *result =
      (StudioSdfGpuResult *)calloc(1, sizeof(StudioSdfGpuResult));
  if (!result) return STUDIO_OT_ERR_NO_MEMORY;
  *out = result;
  if (!request || !request->sdf || request->width <= 0 || request->height <= 0 ||
      request->out_width <= 0 || request->out_height <= 0 ||
      (request->channels != 1 && request->channels != 3 &&
       request->channels != 4) ||
      request->spread <= 0.0f) {
    set_gpu_error(result, STUDIO_OT_ERR_INVALID_ARGS, "TEXT_STYLE_INVALID");
    return STUDIO_OT_ERR_INVALID_ARGS;
  }

  EGLDisplay display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
  if (display == EGL_NO_DISPLAY) {
    set_gpu_error(result, STUDIO_OT_ERR_GPU_UNAVAILABLE, "GPU_CONTEXT_UNAVAILABLE");
    return STUDIO_OT_ERR_GPU_UNAVAILABLE;
  }
  EGLint maj = 0, min = 0;
  if (!eglInitialize(display, &maj, &min)) {
    set_gpu_error(result, STUDIO_OT_ERR_GPU_UNAVAILABLE, "GPU_CONTEXT_UNAVAILABLE");
    return STUDIO_OT_ERR_GPU_UNAVAILABLE;
  }

  EGLint cfg_attr[] = {
      EGL_SURFACE_TYPE, EGL_PBUFFER_BIT,
      EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
      EGL_RED_SIZE, 8,
      EGL_GREEN_SIZE, 8,
      EGL_BLUE_SIZE, 8,
      EGL_ALPHA_SIZE, 8,
      EGL_NONE};
  EGLConfig config;
  EGLint ncfg = 0;
  if (!eglChooseConfig(display, cfg_attr, &config, 1, &ncfg) || ncfg < 1) {
    eglTerminate(display);
    set_gpu_error(result, STUDIO_OT_ERR_GPU_UNAVAILABLE, "GPU_CONTEXT_UNAVAILABLE");
    return STUDIO_OT_ERR_GPU_UNAVAILABLE;
  }
  EGLint ctx_attr[] = {EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE};
  eglBindAPI(EGL_OPENGL_ES_API);
  EGLContext ctx = eglCreateContext(display, config, EGL_NO_CONTEXT, ctx_attr);
  if (ctx == EGL_NO_CONTEXT) {
    eglTerminate(display);
    set_gpu_error(result, STUDIO_OT_ERR_GPU_UNAVAILABLE, "GPU_CONTEXT_UNAVAILABLE");
    return STUDIO_OT_ERR_GPU_UNAVAILABLE;
  }
  EGLint pb[] = {EGL_WIDTH, request->out_width, EGL_HEIGHT, request->out_height,
                 EGL_NONE};
  EGLSurface surf = eglCreatePbufferSurface(display, config, pb);
  if (surf == EGL_NO_SURFACE) {
    eglDestroyContext(display, ctx);
    eglTerminate(display);
    set_gpu_error(result, STUDIO_OT_ERR_GPU_UNAVAILABLE, "GPU_CONTEXT_UNAVAILABLE");
    return STUDIO_OT_ERR_GPU_UNAVAILABLE;
  }
  if (!eglMakeCurrent(display, surf, surf, ctx)) {
    eglDestroySurface(display, surf);
    eglDestroyContext(display, ctx);
    eglTerminate(display);
    set_gpu_error(result, STUDIO_OT_ERR_GPU_UNAVAILABLE, "GPU_CONTEXT_UNAVAILABLE");
    return STUDIO_OT_ERR_GPU_UNAVAILABLE;
  }

  const char *vendor = (const char *)glGetString(GL_VENDOR);
  const char *renderer = (const char *)glGetString(GL_RENDERER);
  const char *version = (const char *)glGetString(GL_VERSION);
  if (vendor) strncpy(result->vendor, vendor, sizeof(result->vendor) - 1);
  if (renderer) strncpy(result->renderer, renderer, sizeof(result->renderer) - 1);
  if (version) strncpy(result->version, version, sizeof(result->version) - 1);

  char slog[512];
  memset(slog, 0, sizeof(slog));
  GLuint vs = compile_shader(GL_VERTEX_SHADER, kVertexSrc, slog, sizeof(slog));
  GLuint fs = compile_shader(GL_FRAGMENT_SHADER, kFragmentSrc, slog, sizeof(slog));
  if (!vs || !fs) {
    set_gpu_error(result, STUDIO_OT_ERR_GPU, "GPU_SHADER_COMPILE_FAILED");
    if (vs) glDeleteShader(vs);
    if (fs) glDeleteShader(fs);
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(display, surf);
    eglDestroyContext(display, ctx);
    eglTerminate(display);
    return STUDIO_OT_ERR_GPU;
  }
  GLuint prog = glCreateProgram();
  glAttachShader(prog, vs);
  glAttachShader(prog, fs);
  glBindAttribLocation(prog, 0, "aPos");
  glBindAttribLocation(prog, 1, "aUv");
  glLinkProgram(prog);
  GLint linked = 0;
  glGetProgramiv(prog, GL_LINK_STATUS, &linked);
  if (!linked) {
    set_gpu_error(result, STUDIO_OT_ERR_GPU, "GPU_SHADER_COMPILE_FAILED");
    glDeleteProgram(prog);
    glDeleteShader(vs);
    glDeleteShader(fs);
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(display, surf);
    eglDestroyContext(display, ctx);
    eglTerminate(display);
    return STUDIO_OT_ERR_GPU;
  }

  GLuint tex = 0;
  glGenTextures(1, &tex);
  glBindTexture(GL_TEXTURE_2D, tex);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
  glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
  GLenum fmt = (request->channels >= 3) ? GL_RGB : GL_LUMINANCE;
  if (request->channels == 4) fmt = GL_RGBA;
  glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
  glTexImage2D(GL_TEXTURE_2D, 0, (GLint)fmt, request->width, request->height, 0,
               fmt, GL_UNSIGNED_BYTE, request->sdf);

  glViewport(0, 0, request->out_width, request->out_height);
  glDisable(GL_DEPTH_TEST);
  glEnable(GL_BLEND);
  glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
  glClearColor(0, 0, 0, 0);
  glClear(GL_COLOR_BUFFER_BIT);
  glUseProgram(prog);
  glUniform1i(glGetUniformLocation(prog, "uSdf"), 0);
  glUniform1i(glGetUniformLocation(prog, "uChannels"), request->channels);
  glUniform4fv(glGetUniformLocation(prog, "uFill"), 1, request->fill_rgba);
  glUniform4fv(glGetUniformLocation(prog, "uStroke"), 1, request->stroke_rgba);
  glUniform1f(glGetUniformLocation(prog, "uStrokePx"), request->stroke_px);
  glUniform1f(glGetUniformLocation(prog, "uBlurPx"), request->blur_px);
  float off[2] = {request->shadow_offset_x, request->shadow_offset_y};
  glUniform2fv(glGetUniformLocation(prog, "uShadowOffset"), 1, off);
  glUniform1f(glGetUniformLocation(prog, "uShadowBlurPx"), request->shadow_blur_px);
  glUniform4fv(glGetUniformLocation(prog, "uShadow"), 1, request->shadow_rgba);
  glUniform1f(glGetUniformLocation(prog, "uSpread"), request->spread);
  float outsz[2] = {(float)request->out_width, (float)request->out_height};
  glUniform2fv(glGetUniformLocation(prog, "uOutputSize"), 1, outsz);

  /* Fullscreen quad. vUv origin is bottom-left to match glReadPixels. */
  float verts[] = {
      -1.f, -1.f, 0.f, 0.f,
       1.f, -1.f, 1.f, 0.f,
      -1.f,  1.f, 0.f, 1.f,
       1.f,  1.f, 1.f, 1.f,
  };
  glEnableVertexAttribArray(0);
  glEnableVertexAttribArray(1);
  glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 16, verts);
  glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, 16, verts + 2);
  glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);

  int w = request->out_width;
  int h = request->out_height;
  uint8_t *rgba = (uint8_t *)malloc((size_t)w * (size_t)h * 4);
  if (!rgba) {
    glDeleteTextures(1, &tex);
    glDeleteProgram(prog);
    glDeleteShader(vs);
    glDeleteShader(fs);
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(display, surf);
    eglDestroyContext(display, ctx);
    eglTerminate(display);
    set_gpu_error(result, STUDIO_OT_ERR_NO_MEMORY, "ENGINE_BACKEND_UNAVAILABLE");
    return STUDIO_OT_ERR_NO_MEMORY;
  }
  glPixelStorei(GL_PACK_ALIGNMENT, 1);
  glReadPixels(0, 0, w, h, GL_RGBA, GL_UNSIGNED_BYTE, rgba);
  /* Flip to top-down for Dart. */
  uint8_t *flipped = (uint8_t *)malloc((size_t)w * (size_t)h * 4);
  if (!flipped) {
    free(rgba);
    glDeleteTextures(1, &tex);
    glDeleteProgram(prog);
    glDeleteShader(vs);
    glDeleteShader(fs);
    eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroySurface(display, surf);
    eglDestroyContext(display, ctx);
    eglTerminate(display);
    set_gpu_error(result, STUDIO_OT_ERR_NO_MEMORY, "ENGINE_BACKEND_UNAVAILABLE");
    return STUDIO_OT_ERR_NO_MEMORY;
  }
  for (int y = 0; y < h; y++) {
    memcpy(flipped + (size_t)y * (size_t)w * 4,
           rgba + (size_t)(h - 1 - y) * (size_t)w * 4, (size_t)w * 4);
  }
  free(rgba);

  result->rgba = flipped;
  result->width = w;
  result->height = h;
  result->status = STUDIO_OT_OK;

  glDeleteTextures(1, &tex);
  glDeleteProgram(prog);
  glDeleteShader(vs);
  glDeleteShader(fs);
  eglMakeCurrent(display, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
  eglDestroySurface(display, surf);
  eglDestroyContext(display, ctx);
  eglTerminate(display);
  return STUDIO_OT_OK;
}

void studio_sdf_gpu_free(StudioSdfGpuResult *result) {
  if (!result) return;
  free(result->rgba);
  free(result);
}
