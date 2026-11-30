#ifndef STUDIO_TEXT_SHAPER_H
#define STUDIO_TEXT_SHAPER_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define STUDIO_OT_OK 0
#define STUDIO_OT_ERR_INVALID_ARGS 1
#define STUDIO_OT_ERR_FONT 2
#define STUDIO_OT_ERR_SHAPE 3
#define STUDIO_OT_ERR_NO_MEMORY 4
#define STUDIO_OT_ERR_GPU_UNAVAILABLE 5
#define STUDIO_OT_ERR_GPU 6

typedef struct StudioOtFontBytes {
  const uint8_t *bytes;
  size_t length;
  const char *font_ref;
  int32_t licensed_for_fallback;
} StudioOtFontBytes;

typedef struct StudioOtGlyphRec {
  uint32_t glyph_id;
  uint32_t cluster;
  uint32_t code_point;
  int32_t x_advance_26_6;
  int32_t y_advance_26_6;
  int32_t x_offset_26_6;
  int32_t y_offset_26_6;
  int32_t font_index;
  int32_t bidi_level;
  int32_t from_fallback;
  int32_t uncovered;
} StudioOtGlyphRec;

typedef struct StudioOtShapeResult {
  int32_t status;
  char error_code[64];
  char engine_id[192];
  char freetype_version[32];
  char harfbuzz_version[32];
  char fribidi_version[32];
  char script_tag[8];
  char language_tag[32];
  char direction[8];
  int32_t gsub_executed;
  int32_t gpos_executed;
  int32_t ligature_applied;
  int32_t bidi_reordered;
  int32_t paragraph_rtl;
  int32_t color_colr;
  int32_t color_sbix;
  int32_t color_cbdt;
  int32_t color_svg;
  int32_t units_per_em;
  int32_t ascent_funit;
  int32_t descent_funit;
  int32_t glyph_count;
  StudioOtGlyphRec *glyphs;
} StudioOtShapeResult;

int studio_ot_shape(
    const StudioOtFontBytes *fonts,
    int32_t font_count,
    const char *text_utf8,
    const char *script,
    const char *language,
    const char *direction,
    double font_size_px,
    StudioOtShapeResult **out);

void studio_ot_result_free(StudioOtShapeResult *result);

typedef struct StudioSdfGpuRequest {
  const uint8_t *sdf;
  int32_t width;
  int32_t height;
  int32_t channels;
  int32_t out_width;
  int32_t out_height;
  float fill_rgba[4];
  float stroke_rgba[4];
  float stroke_px;
  float blur_px;
  float shadow_offset_x;
  float shadow_offset_y;
  float shadow_blur_px;
  float shadow_rgba[4];
  float spread;
} StudioSdfGpuRequest;

typedef struct StudioSdfGpuResult {
  int32_t status;
  char error_code[64];
  char renderer[128];
  char vendor[128];
  char version[128];
  int32_t width;
  int32_t height;
  uint8_t *rgba;
} StudioSdfGpuResult;

int studio_sdf_gpu_render(
    const StudioSdfGpuRequest *request,
    StudioSdfGpuResult **out);

void studio_sdf_gpu_free(StudioSdfGpuResult *result);

#ifdef __cplusplus
}
#endif

#endif
