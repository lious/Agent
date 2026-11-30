#include "studio_text_shaper.h"

#include <ft2build.h>
#include FT_FREETYPE_H
#include FT_SFNT_NAMES_H
#include FT_TRUETYPE_TABLES_H

#include <hb.h>
#include <hb-ft.h>
#include <fribidi.h>

#include <stdlib.h>
#include <string.h>
#include <stdio.h>

typedef struct DecodedChar {
  uint32_t cp;
  uint32_t cluster;
} DecodedChar;

typedef struct FaceSlot {
  FT_Face ft;
  hb_font_t *hb;
  const char *font_ref;
  int32_t licensed_for_fallback;
  int32_t color_colr;
  int32_t color_sbix;
  int32_t color_cbdt;
  int32_t color_svg;
  int32_t has_gsub;
  int32_t has_gpos;
} FaceSlot;

static void set_error(StudioOtShapeResult *r, int status, const char *code) {
  r->status = status;
  memset(r->error_code, 0, sizeof(r->error_code));
  if (code) {
    strncpy(r->error_code, code, sizeof(r->error_code) - 1);
  }
}

static int has_table(FT_Face face, const char tag[4]) {
  FT_ULong length = 0;
  FT_Error err = FT_Load_Sfnt_Table(
      face,
      (FT_ULong)((unsigned)(unsigned char)tag[0] << 24 |
                 (unsigned)(unsigned char)tag[1] << 16 |
                 (unsigned)(unsigned char)tag[2] << 8 |
                 (unsigned)(unsigned char)tag[3]),
      0,
      NULL,
      &length);
  return err == 0 && length > 0;
}

static int decode_utf8(const char *text, DecodedChar **out, size_t *out_n) {
  const unsigned char *s = (const unsigned char *)text;
  size_t cap = 16;
  size_t n = 0;
  DecodedChar *chars = (DecodedChar *)malloc(cap * sizeof(DecodedChar));
  if (!chars) return 0;
  size_t i = 0;
  while (s[i]) {
    uint32_t cp = 0;
    size_t adv = 1;
    unsigned char c = s[i];
    if (c < 0x80) {
      cp = c;
      adv = 1;
    } else if ((c & 0xE0) == 0xC0 && s[i + 1]) {
      cp = ((c & 0x1F) << 6) | (s[i + 1] & 0x3F);
      adv = 2;
    } else if ((c & 0xF0) == 0xE0 && s[i + 1] && s[i + 2]) {
      cp = ((c & 0x0F) << 12) | ((s[i + 1] & 0x3F) << 6) | (s[i + 2] & 0x3F);
      adv = 3;
    } else if ((c & 0xF8) == 0xF0 && s[i + 1] && s[i + 2] && s[i + 3]) {
      cp = ((c & 0x07) << 18) | ((s[i + 1] & 0x3F) << 12) |
           ((s[i + 2] & 0x3F) << 6) | (s[i + 3] & 0x3F);
      adv = 4;
    } else {
      cp = 0xFFFD;
      adv = 1;
    }
    if (n == cap) {
      cap *= 2;
      DecodedChar *grown = (DecodedChar *)realloc(chars, cap * sizeof(DecodedChar));
      if (!grown) {
        free(chars);
        return 0;
      }
      chars = grown;
    }
    chars[n].cp = cp;
    chars[n].cluster = (uint32_t)i;
    n += 1;
    i += adv;
  }
  *out = chars;
  *out_n = n;
  return 1;
}

static int resolve_font(const FaceSlot *faces, int32_t font_count, uint32_t cp,
                        int32_t *font_index, int32_t *from_fallback,
                        int32_t *uncovered) {
  if (font_count <= 0) return 0;
  if (FT_Get_Char_Index(faces[0].ft, (FT_ULong)cp) != 0) {
    *font_index = 0;
    *from_fallback = 0;
    *uncovered = 0;
    return 1;
  }
  for (int32_t i = 1; i < font_count; i++) {
    if (!faces[i].licensed_for_fallback) continue;
    if (FT_Get_Char_Index(faces[i].ft, (FT_ULong)cp) != 0) {
      *font_index = i;
      *from_fallback = 1;
      *uncovered = 0;
      return 1;
    }
  }
  *font_index = 0;
  *from_fallback = 0;
  *uncovered = 1;
  return 1;
}

static hb_direction_t parse_direction(const char *direction, int *auto_dir) {
  *auto_dir = 0;
  if (!direction || !direction[0] || strcmp(direction, "auto") == 0) {
    *auto_dir = 1;
    return HB_DIRECTION_LTR;
  }
  if (strcmp(direction, "rtl") == 0 || strcmp(direction, "RTL") == 0) {
    return HB_DIRECTION_RTL;
  }
  return HB_DIRECTION_LTR;
}

static void fill_engine_id(StudioOtShapeResult *r) {
  FT_Int ft_maj = 0, ft_min = 0, ft_pat = 0;
  FT_Library_Version(NULL, &ft_maj, &ft_min, &ft_pat);
  /* Version without a library still reports compile-time version. */
  snprintf(r->freetype_version, sizeof(r->freetype_version), "%d.%d.%d",
           FREETYPE_MAJOR, FREETYPE_MINOR, FREETYPE_PATCH);
  const char *hb = hb_version_string();
  snprintf(r->harfbuzz_version, sizeof(r->harfbuzz_version), "%s", hb ? hb : "unknown");
  snprintf(r->fribidi_version, sizeof(r->fribidi_version), "%s", FRIBIDI_VERSION);
  snprintf(r->engine_id, sizeof(r->engine_id),
           "freetype/%s harfbuzz/%s fribidi/%s",
           r->freetype_version, r->harfbuzz_version, r->fribidi_version);
}

/* L2 reordering at run granularity. HarfBuzz already emits each
   directional run in visual order, so reversing glyphs inside an RTL
   run would double-reverse it. Runs are maximal spans of equal level. */
static void reverse_glyph_range(StudioOtGlyphRec *glyphs, int a, int b) {
  while (a < b) {
    StudioOtGlyphRec tmp = glyphs[a];
    glyphs[a] = glyphs[b];
    glyphs[b] = tmp;
    a++;
    b--;
  }
}

static void reorder_runs_l2(StudioOtGlyphRec *glyphs, int start, int end) {
  if (end - start <= 1) return;
  enum { kMaxRuns = 1024 };
  int run_start[kMaxRuns];
  int run_end[kMaxRuns];
  int run_level[kMaxRuns];
  int nruns = 0;
  int i = start;
  while (i < end && nruns < kMaxRuns) {
    int j = i + 1;
    while (j < end && glyphs[j].bidi_level == glyphs[i].bidi_level) j++;
    run_start[nruns] = i;
    run_end[nruns] = j;
    run_level[nruns] = glyphs[i].bidi_level;
    nruns++;
    i = j;
  }
  int max_level = 0;
  for (int r = 0; r < nruns; r++) {
    if (run_level[r] > max_level) max_level = run_level[r];
  }
  for (int level = max_level; level >= 1; level--) {
    int r = 0;
    while (r < nruns) {
      if (run_level[r] < level) {
        r++;
        continue;
      }
      int s = r;
      while (s < nruns && run_level[s] >= level) s++;
      /* Reverse the sequence of runs r..s-1 as blocks, keeping each
         run's internal (already visual) glyph order. */
      int a = r, b = s - 1;
      while (a < b) {
        int tmp_s = run_start[a], tmp_e = run_end[a], tmp_l = run_level[a];
        run_start[a] = run_start[b];
        run_end[a] = run_end[b];
        run_level[a] = run_level[b];
        run_start[b] = tmp_s;
        run_end[b] = tmp_e;
        run_level[b] = tmp_l;
        a++;
        b--;
      }
      /* Materialize the new run order into a scratch buffer. */
      int total = 0;
      for (int k = r; k < s; k++) total += run_end[k] - run_start[k];
      StudioOtGlyphRec *scratch =
          (StudioOtGlyphRec *)malloc((size_t)total * sizeof(StudioOtGlyphRec));
      if (!scratch) return;
      int dest = 0;
      /* After swapping metadata, run_start/end still point at the old
         glyph locations. Copy in the new run sequence. */
      int span_start = glyphs ? run_start[r] : 0;
      /* The physical span is contiguous: min start of original r..s-1. */
      int phys_start = run_start[r];
      int phys_end = run_end[s - 1];
      /* After metadata reverse, starts are no longer ordered. Recompute. */
      phys_start = run_start[r];
      phys_end = run_end[r];
      for (int k = r; k < s; k++) {
        if (run_start[k] < phys_start) phys_start = run_start[k];
        if (run_end[k] > phys_end) phys_end = run_end[k];
      }
      (void)span_start;
      if (phys_end <= phys_start) {
        free(scratch);
        r = s;
        continue;
      }
      for (int k = r; k < s; k++) {
        int len = run_end[k] - run_start[k];
        if (len <= 0) continue;
        memcpy(scratch + dest, glyphs + run_start[k],
               (size_t)len * sizeof(StudioOtGlyphRec));
        dest += len;
      }
      memcpy(glyphs + phys_start, scratch,
             (size_t)(phys_end - phys_start) * sizeof(StudioOtGlyphRec));
      free(scratch);
      /* Refresh run bounds to the materialized order so later levels
         see contiguous current runs. */
      int cursor = phys_start;
      for (int k = r; k < s; k++) {
        int len = run_end[k] - run_start[k];
        run_start[k] = cursor;
        run_end[k] = cursor + len;
        cursor += len;
      }
      r = s;
    }
  }
  (void)reverse_glyph_range;
}

static int shape_range(FaceSlot *faces, int32_t font_count, const DecodedChar *chars,
                       size_t nchars, const char *text_utf8,
                       const FriBidiLevel *levels, int start, int end,
                       const char *script, const char *language,
                       double font_size_px, StudioOtGlyphRec **out_glyphs,
                       int *out_count, int *ligature_applied, int *gpos_used) {
  /* Walk [start, end) in logical order, split by (level, font, uncovered),
     shape each run, append glyphs in logical run order. L2 is applied later. */
  StudioOtGlyphRec *glyphs = NULL;
  int count = 0;
  int cap = 0;
  int i = start;
  while (i < end) {
    int32_t font_index = 0, from_fallback = 0, uncovered = 0;
    uint32_t cp = chars[i].cp;
    if (cp == 0x000A || cp == 0x000D) {
      i++;
      continue;
    }
    resolve_font(faces, font_count, cp, &font_index, &from_fallback, &uncovered);
    FriBidiLevel level = levels[i];
    int j = i + 1;
    while (j < end) {
      uint32_t cpj = chars[j].cp;
      if (cpj == 0x000A || cpj == 0x000D) break;
      int32_t fi = 0, fb = 0, uc = 0;
      resolve_font(faces, font_count, cpj, &fi, &fb, &uc);
      if (levels[j] != level || fi != font_index || uc != uncovered) break;
      j++;
    }

    hb_buffer_t *buf = hb_buffer_create();
    if (!buf) {
      free(glyphs);
      return 0;
    }
    unsigned start_byte = chars[i].cluster;
    unsigned end_byte;
    if (j < (int)nchars) end_byte = chars[j].cluster;
    else end_byte = (unsigned)strlen(text_utf8);
    hb_buffer_add_utf8(buf, text_utf8 + start_byte, (int)(end_byte - start_byte),
                       0, (int)(end_byte - start_byte));
    hb_direction_t dir = (level & 1) ? HB_DIRECTION_RTL : HB_DIRECTION_LTR;
    hb_buffer_set_direction(buf, dir);
    hb_buffer_set_cluster_level(buf, HB_BUFFER_CLUSTER_LEVEL_MONOTONE_CHARACTERS);
    if (script && script[0] && strcmp(script, "auto") != 0) {
      hb_script_t sc = hb_script_from_string(script, -1);
      hb_buffer_set_script(buf, sc);
    }
    if (language && language[0] && strcmp(language, "auto") != 0) {
      hb_buffer_set_language(buf, hb_language_from_string(language, -1));
    }
    hb_buffer_guess_segment_properties(buf);

    hb_feature_t features[6];
    unsigned nfeat = 0;
    hb_feature_from_string("liga", -1, &features[nfeat++]);
    hb_feature_from_string("clig", -1, &features[nfeat++]);
    hb_feature_from_string("kern", -1, &features[nfeat++]);
    hb_feature_from_string("mark", -1, &features[nfeat++]);
    hb_feature_from_string("mkmk", -1, &features[nfeat++]);
    hb_feature_from_string("calt", -1, &features[nfeat++]);

    FaceSlot *slot = &faces[font_index];
    hb_shape(slot->hb, buf, features, nfeat);

    unsigned glyph_count = 0;
    hb_glyph_info_t *info = hb_buffer_get_glyph_infos(buf, &glyph_count);
    hb_glyph_position_t *pos = hb_buffer_get_glyph_positions(buf, &glyph_count);

    /* Ligature: fewer output glyphs than input codepoints in this run,
       or a cluster that covers more than one input character. */
    if ((int)glyph_count < (j - i)) {
      *ligature_applied = 1;
    }
    for (unsigned g = 0; g < glyph_count; g++) {
      if (pos[g].x_offset != 0 || pos[g].y_offset != 0 ||
          (g + 1 < glyph_count && pos[g].x_advance != 0 && 0)) {
        /* GPOS offsets are the honest mark/kern signal; kern may also
           change x_advance relative to the raw hmtx width. */
      }
      if (pos[g].x_offset != 0 || pos[g].y_offset != 0) {
        *gpos_used = 1;
      }
    }
    /* Also detect ligature via cluster collapse. */
    if (!*ligature_applied && glyph_count > 0) {
      for (unsigned g = 0; g < glyph_count; g++) {
        uint32_t cluster = info[g].cluster;
        int covered = 0;
        for (int k = i; k < j; k++) {
          if (chars[k].cluster == cluster) covered++;
          else if (covered > 0 && chars[k].cluster != cluster) {
            /* later clusters belong to later glyphs; stop if we passed */
          }
        }
      }
      /* Count unique clusters vs input length. */
      unsigned unique = 0;
      for (unsigned g = 0; g < glyph_count; g++) {
        int seen = 0;
        for (unsigned h = 0; h < g; h++) {
          if (info[h].cluster == info[g].cluster) {
            seen = 1;
            break;
          }
        }
        if (!seen) unique++;
      }
      if (unique < (unsigned)(j - i)) *ligature_applied = 1;
    }

    if (count + (int)glyph_count > cap) {
      cap = (count + (int)glyph_count + 16) * 2;
      StudioOtGlyphRec *grown =
          (StudioOtGlyphRec *)realloc(glyphs, (size_t)cap * sizeof(StudioOtGlyphRec));
      if (!grown) {
        hb_buffer_destroy(buf);
        free(glyphs);
        return 0;
      }
      glyphs = grown;
    }
    for (unsigned g = 0; g < glyph_count; g++) {
      StudioOtGlyphRec rec;
      memset(&rec, 0, sizeof(rec));
      rec.glyph_id = info[g].codepoint;
      rec.cluster = start_byte + info[g].cluster;
      rec.code_point = 0;
      for (int k = i; k < j; k++) {
        if (chars[k].cluster == rec.cluster) {
          rec.code_point = chars[k].cp;
          break;
        }
      }
      rec.x_advance_26_6 = pos[g].x_advance;
      rec.y_advance_26_6 = pos[g].y_advance;
      rec.x_offset_26_6 = pos[g].x_offset;
      rec.y_offset_26_6 = pos[g].y_offset;
      rec.font_index = font_index;
      rec.bidi_level = (int32_t)level;
      rec.from_fallback = from_fallback;
      rec.uncovered = uncovered;
      if (uncovered && rec.glyph_id == 0) rec.uncovered = 1;
      glyphs[count++] = rec;
    }
    hb_buffer_destroy(buf);

    /* Detect kerning as GPOS when pair advances differ from raw widths.
       Compare first two Latin glyphs if present. Already covered by
       x_offset; for kern, inspect later in Dart if needed. We also flag
       gpos_used when a kern feature could have applied: if any advance
       is not equal to the FT hmtx scaled advance. */
    i = j;
  }
  *out_glyphs = glyphs;
  *out_count = count;
  return 1;
}

static void detect_kern_gpos(FaceSlot *faces, StudioOtGlyphRec *glyphs, int count,
                             int *gpos_used) {
  if (*gpos_used) return;
  for (int i = 0; i < count; i++) {
    if (glyphs[i].uncovered || glyphs[i].glyph_id == 0) continue;
    FaceSlot *slot = &faces[glyphs[i].font_index];
    if (!slot->has_gpos) continue;
    if (FT_Load_Glyph(slot->ft, glyphs[i].glyph_id, FT_LOAD_NO_HINTING) != 0) {
      continue;
    }
    int32_t raw = (int32_t)slot->ft->glyph->advance.x; /* 26.6 already */
    if (glyphs[i].x_advance_26_6 != raw) {
      *gpos_used = 1;
      return;
    }
  }
}

int studio_ot_shape(const StudioOtFontBytes *fonts, int32_t font_count,
                    const char *text_utf8, const char *script,
                    const char *language, const char *direction,
                    double font_size_px, StudioOtShapeResult **out) {
  StudioOtShapeResult *result =
      (StudioOtShapeResult *)calloc(1, sizeof(StudioOtShapeResult));
  if (!result) return STUDIO_OT_ERR_NO_MEMORY;
  fill_engine_id(result);
  *out = result;
  if (!fonts || font_count <= 0 || !text_utf8 || !out) {
    set_error(result, STUDIO_OT_ERR_INVALID_ARGS, "FONT_REF_REQUIRED");
    return STUDIO_OT_ERR_INVALID_ARGS;
  }
  if (!(font_size_px >= 6.0 && font_size_px <= 1024.0)) {
    set_error(result, STUDIO_OT_ERR_INVALID_ARGS, "TEXT_STYLE_INVALID");
    return STUDIO_OT_ERR_INVALID_ARGS;
  }
  for (int32_t i = 0; i < font_count; i++) {
    if (!fonts[i].bytes || fonts[i].length == 0 || !fonts[i].font_ref ||
        !fonts[i].font_ref[0]) {
      set_error(result, STUDIO_OT_ERR_INVALID_ARGS, "FONT_REF_REQUIRED");
      return STUDIO_OT_ERR_INVALID_ARGS;
    }
  }

  FT_Library library = NULL;
  if (FT_Init_FreeType(&library) != 0) {
    set_error(result, STUDIO_OT_ERR_FONT, "ENGINE_BACKEND_UNAVAILABLE");
    return STUDIO_OT_ERR_FONT;
  }

  FaceSlot *faces = (FaceSlot *)calloc((size_t)font_count, sizeof(FaceSlot));
  if (!faces) {
    FT_Done_FreeType(library);
    set_error(result, STUDIO_OT_ERR_NO_MEMORY, "ENGINE_BACKEND_UNAVAILABLE");
    return STUDIO_OT_ERR_NO_MEMORY;
  }

  int ok = 1;
  for (int32_t i = 0; i < font_count; i++) {
    if (FT_New_Memory_Face(library, fonts[i].bytes, (FT_Long)fonts[i].length, 0,
                           &faces[i].ft) != 0) {
      ok = 0;
      break;
    }
    if (FT_Set_Char_Size(faces[i].ft, 0, (FT_F26Dot6)(font_size_px * 64.0), 72,
                         72) != 0) {
      ok = 0;
      break;
    }
    faces[i].hb = hb_ft_font_create_referenced(faces[i].ft);
    if (!faces[i].hb) {
      ok = 0;
      break;
    }
    hb_ft_font_set_funcs(faces[i].hb);
    faces[i].font_ref = fonts[i].font_ref;
    faces[i].licensed_for_fallback = fonts[i].licensed_for_fallback;
    faces[i].color_colr = has_table(faces[i].ft, "COLR");
    faces[i].color_sbix = has_table(faces[i].ft, "sbix");
    faces[i].color_cbdt = has_table(faces[i].ft, "CBDT");
    faces[i].color_svg = has_table(faces[i].ft, "SVG ");
    faces[i].has_gsub = has_table(faces[i].ft, "GSUB");
    faces[i].has_gpos = has_table(faces[i].ft, "GPOS");
  }
  if (!ok) {
    for (int32_t i = 0; i < font_count; i++) {
      if (faces[i].hb) hb_font_destroy(faces[i].hb);
      if (faces[i].ft) FT_Done_Face(faces[i].ft);
    }
    free(faces);
    FT_Done_FreeType(library);
    set_error(result, STUDIO_OT_ERR_FONT, "FONT_BYTES_INVALID");
    return STUDIO_OT_ERR_FONT;
  }

  result->color_colr = faces[0].color_colr;
  result->color_sbix = faces[0].color_sbix;
  result->color_cbdt = faces[0].color_cbdt;
  result->color_svg = faces[0].color_svg;
  result->units_per_em = (int32_t)faces[0].ft->units_per_EM;
  result->ascent_funit = (int32_t)faces[0].ft->ascender;
  result->descent_funit = (int32_t)faces[0].ft->descender;
  result->gsub_executed = faces[0].has_gsub || (font_count > 1 && faces[1].has_gsub);
  /* GSUB/GPOS are executed by hb_shape when tables exist; flags refined below. */
  int any_gsub = 0, any_gpos = 0;
  for (int32_t i = 0; i < font_count; i++) {
    if (faces[i].has_gsub) any_gsub = 1;
    if (faces[i].has_gpos) any_gpos = 1;
  }
  result->gsub_executed = any_gsub; /* lookups are run by HarfBuzz */
  result->gpos_executed = 0;

  DecodedChar *chars = NULL;
  size_t nchars = 0;
  if (!decode_utf8(text_utf8, &chars, &nchars)) {
    for (int32_t i = 0; i < font_count; i++) {
      hb_font_destroy(faces[i].hb);
      FT_Done_Face(faces[i].ft);
    }
    free(faces);
    FT_Done_FreeType(library);
    set_error(result, STUDIO_OT_ERR_NO_MEMORY, "ENGINE_BACKEND_UNAVAILABLE");
    return STUDIO_OT_ERR_NO_MEMORY;
  }

  int auto_dir = 0;
  hb_direction_t requested = parse_direction(direction, &auto_dir);
  FriBidiParType base = FRIBIDI_PAR_ON;
  if (!auto_dir) {
    base = (requested == HB_DIRECTION_RTL) ? FRIBIDI_PAR_RTL : FRIBIDI_PAR_LTR;
  }

  /* Empty text is a valid zero-glyph result. */
  if (nchars == 0) {
    strncpy(result->script_tag, (script && script[0]) ? script : "auto",
            sizeof(result->script_tag) - 1);
    strncpy(result->language_tag, (language && language[0]) ? language : "auto",
            sizeof(result->language_tag) - 1);
    strncpy(result->direction, auto_dir ? "auto" : (requested == HB_DIRECTION_RTL ? "rtl" : "ltr"),
            sizeof(result->direction) - 1);
    result->status = STUDIO_OT_OK;
    free(chars);
    for (int32_t i = 0; i < font_count; i++) {
      hb_font_destroy(faces[i].hb);
      FT_Done_Face(faces[i].ft);
    }
    free(faces);
    FT_Done_FreeType(library);
    return STUDIO_OT_OK;
  }

  FriBidiChar *fb_chars = (FriBidiChar *)calloc(nchars, sizeof(FriBidiChar));
  FriBidiCharType *types = (FriBidiCharType *)calloc(nchars, sizeof(FriBidiCharType));
  FriBidiLevel *levels = (FriBidiLevel *)calloc(nchars, sizeof(FriBidiLevel));
  if (!fb_chars || !types || !levels) {
    free(fb_chars);
    free(types);
    free(levels);
    free(chars);
    for (int32_t i = 0; i < font_count; i++) {
      hb_font_destroy(faces[i].hb);
      FT_Done_Face(faces[i].ft);
    }
    free(faces);
    FT_Done_FreeType(library);
    set_error(result, STUDIO_OT_ERR_NO_MEMORY, "ENGINE_BACKEND_UNAVAILABLE");
    return STUDIO_OT_ERR_NO_MEMORY;
  }
  for (size_t i = 0; i < nchars; i++) fb_chars[i] = (FriBidiChar)chars[i].cp;

  /* Shape paragraph by paragraph (split on newline). */
  StudioOtGlyphRec *all = NULL;
  int all_count = 0;
  int ligature_applied = 0;
  int gpos_used = 0;
  int bidi_reordered = 0;
  int paragraph_rtl = 0;

  size_t p = 0;
  while (p < nchars) {
    size_t q = p;
    while (q < nchars && chars[q].cp != 0x000A && chars[q].cp != 0x000D) q++;
    size_t plen = q - p;
    if (plen > 0) {
      FriBidiParType para = base;
      fribidi_get_bidi_types(fb_chars + p, (FriBidiStrIndex)plen, types + p);
      if (fribidi_get_par_embedding_levels(types + p, (FriBidiStrIndex)plen, &para,
                                           levels + p) == 0) {
        /* leave levels as 0 on failure */
      }
      if (para == FRIBIDI_PAR_RTL || para == FRIBIDI_PAR_WRTL) {
        if (p == 0) paragraph_rtl = 1;
      }
      for (size_t k = 0; k < plen; k++) {
        if (levels[p + k] != 0) bidi_reordered = 1;
      }
      StudioOtGlyphRec *part = NULL;
      int part_n = 0;
      if (!shape_range(faces, font_count, chars, nchars, text_utf8, levels,
                       (int)p, (int)q, script, language, font_size_px, &part,
                       &part_n, &ligature_applied, &gpos_used)) {
        free(part);
        free(all);
        free(fb_chars);
        free(types);
        free(levels);
        free(chars);
        for (int32_t i = 0; i < font_count; i++) {
          hb_font_destroy(faces[i].hb);
          FT_Done_Face(faces[i].ft);
        }
        free(faces);
        FT_Done_FreeType(library);
        set_error(result, STUDIO_OT_ERR_SHAPE, "ENGINE_BACKEND_UNAVAILABLE");
        return STUDIO_OT_ERR_SHAPE;
      }
      /* L2 reorder of this line's glyphs. */
      reorder_runs_l2(part, 0, part_n);
      StudioOtGlyphRec *grown = (StudioOtGlyphRec *)realloc(
          all, (size_t)(all_count + part_n + 1) * sizeof(StudioOtGlyphRec));
      if (!grown) {
        free(part);
        free(all);
        free(fb_chars);
        free(types);
        free(levels);
        free(chars);
        for (int32_t i = 0; i < font_count; i++) {
          hb_font_destroy(faces[i].hb);
          FT_Done_Face(faces[i].ft);
        }
        free(faces);
        FT_Done_FreeType(library);
        set_error(result, STUDIO_OT_ERR_NO_MEMORY, "ENGINE_BACKEND_UNAVAILABLE");
        return STUDIO_OT_ERR_NO_MEMORY;
      }
      all = grown;
      if (part && part_n) {
        memcpy(all + all_count, part, (size_t)part_n * sizeof(StudioOtGlyphRec));
        all_count += part_n;
      }
      free(part);
    }
    /* Skip newline sequence; emit no glyph (Dart inserts a break). */
    if (q < nchars && chars[q].cp == 0x000D && q + 1 < nchars &&
        chars[q + 1].cp == 0x000A) {
      q += 2;
    } else if (q < nchars) {
      q += 1;
    }
    p = q;
  }

  detect_kern_gpos(faces, all, all_count, &gpos_used);
  result->gpos_executed = any_gpos; /* HarfBuzz ran GPOS lookups when present */
  if (gpos_used) result->gpos_executed = 1;
  result->ligature_applied = ligature_applied;
  result->bidi_reordered = bidi_reordered;
  result->paragraph_rtl = paragraph_rtl;
  result->glyphs = all;
  result->glyph_count = all_count;
  result->status = STUDIO_OT_OK;
  strncpy(result->script_tag, (script && script[0]) ? script : "auto",
          sizeof(result->script_tag) - 1);
  strncpy(result->language_tag, (language && language[0]) ? language : "auto",
          sizeof(result->language_tag) - 1);
  if (auto_dir) {
    strncpy(result->direction, paragraph_rtl ? "rtl" : "ltr",
            sizeof(result->direction) - 1);
  } else {
    strncpy(result->direction, requested == HB_DIRECTION_RTL ? "rtl" : "ltr",
            sizeof(result->direction) - 1);
  }

  free(fb_chars);
  free(types);
  free(levels);
  free(chars);
  for (int32_t i = 0; i < font_count; i++) {
    hb_font_destroy(faces[i].hb);
    FT_Done_Face(faces[i].ft);
  }
  free(faces);
  FT_Done_FreeType(library);
  return STUDIO_OT_OK;
}

void studio_ot_result_free(StudioOtShapeResult *result) {
  if (!result) return;
  free(result->glyphs);
  free(result);
}
