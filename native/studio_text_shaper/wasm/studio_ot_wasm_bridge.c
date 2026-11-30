#include "studio_text_shaper.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef __EMSCRIPTEN__
#include <emscripten.h>
#else
#define EMSCRIPTEN_KEEPALIVE
#endif

static void json_escape(FILE *f, const char *s) {
  if (!s) return;
  for (const unsigned char *p = (const unsigned char *)s; *p; p++) {
    if (*p == '"' || *p == '\\') {
      fputc('\\', f);
      fputc(*p, f);
    } else if (*p == '\n') {
      fputs("\\n", f);
    } else if (*p == '\r') {
      fputs("\\r", f);
    } else if (*p < 0x20) {
      fprintf(f, "\\u%04x", *p);
    } else {
      fputc(*p, f);
    }
  }
}

/* Returns a malloc'd JSON string describing the shape result. Caller frees. */
EMSCRIPTEN_KEEPALIVE
char *studio_ot_shape_json(
    const StudioOtFontBytes *fonts,
    int32_t font_count,
    const char *text_utf8,
    const char *script,
    const char *language,
    const char *direction,
    double font_size_px) {
  StudioOtShapeResult *result = NULL;
  int status = studio_ot_shape(
      fonts, font_count, text_utf8, script, language, direction, font_size_px,
      &result);
  char *buf = NULL;
  size_t size = 0;
  FILE *f = open_memstream(&buf, &size);
  if (!f) {
    if (result) studio_ot_result_free(result);
    return NULL;
  }
  fputc('{', f);
  fprintf(f, "\"status\":%d,", result ? result->status : status);
  fputs("\"errorCode\":\"", f);
  json_escape(f, result ? result->error_code : "ENGINE_BACKEND_UNAVAILABLE");
  fputs("\",\"engineId\":\"", f);
  if (result) json_escape(f, result->engine_id);
  fputs(" wasm32\",\"freetypeVersion\":\"", f);
  if (result) json_escape(f, result->freetype_version);
  fputs("\",\"harfbuzzVersion\":\"", f);
  if (result) json_escape(f, result->harfbuzz_version);
  fputs("\",\"fribidiVersion\":\"", f);
  if (result) json_escape(f, result->fribidi_version);
  fputs("\",\"scriptTag\":\"", f);
  if (result) json_escape(f, result->script_tag);
  fputs("\",\"languageTag\":\"", f);
  if (result) json_escape(f, result->language_tag);
  fputs("\",\"direction\":\"", f);
  if (result) json_escape(f, result->direction);
  fputs("\",", f);
  if (result) {
    fprintf(f,
            "\"gsubExecuted\":%s,\"gposExecuted\":%s,\"ligatureApplied\":%s,"
            "\"bidiReordered\":%s,\"paragraphRtl\":%s,\"colorColr\":%s,"
            "\"colorSbix\":%s,\"colorCbdt\":%s,\"colorSvg\":%s,"
            "\"unitsPerEm\":%d,\"ascentFUnit\":%d,\"descentFUnit\":%d,",
            result->gsub_executed ? "true" : "false",
            result->gpos_executed ? "true" : "false",
            result->ligature_applied ? "true" : "false",
            result->bidi_reordered ? "true" : "false",
            result->paragraph_rtl ? "true" : "false",
            result->color_colr ? "true" : "false",
            result->color_sbix ? "true" : "false",
            result->color_cbdt ? "true" : "false",
            result->color_svg ? "true" : "false",
            result->units_per_em, result->ascent_funit, result->descent_funit);
    fputs("\"glyphs\":[", f);
    for (int i = 0; i < result->glyph_count; i++) {
      const StudioOtGlyphRec *g = &result->glyphs[i];
      if (i) fputc(',', f);
      fprintf(f,
              "{\"glyphId\":%u,\"cluster\":%u,\"codePoint\":%u,"
              "\"xAdvance266\":%d,\"yAdvance266\":%d,\"xOffset266\":%d,"
              "\"yOffset266\":%d,\"fontIndex\":%d,\"bidiLevel\":%d,"
              "\"fromFallback\":%s,\"uncovered\":%s}",
              g->glyph_id, g->cluster, g->code_point, g->x_advance_26_6,
              g->y_advance_26_6, g->x_offset_26_6, g->y_offset_26_6,
              g->font_index, g->bidi_level,
              g->from_fallback ? "true" : "false",
              g->uncovered ? "true" : "false");
    }
    fputs("]", f);
  } else {
    fputs("\"glyphs\":[]", f);
  }
  fputc('}', f);
  fclose(f);
  if (result) studio_ot_result_free(result);
  return buf;
}

EMSCRIPTEN_KEEPALIVE
void studio_ot_string_free(char *s) { free(s); }
