# Linux build for the I-010 C.5 FreeType + HarfBuzz + FriBidi wrapper
# and the GLES2 SDF/MSDF reference path (Mesa/llvmpipe is acceptable).
CC ?= cc
CFLAGS ?= -O2 -fPIC -Wall -Wextra -Wno-unused-parameter
CPPFLAGS += -Iinclude $(shell pkg-config --cflags freetype2 harfbuzz fribidi egl glesv2)
LIBS += $(shell pkg-config --libs freetype2 harfbuzz fribidi egl glesv2)
BUILD ?= build
TARGET = $(BUILD)/libstudio_text_shaper.so

SRC = src/studio_ot_shape.c src/studio_sdf_gpu.c
OBJ = $(BUILD)/studio_ot_shape.o $(BUILD)/studio_sdf_gpu.o

.PHONY: all clean

all: $(TARGET)

$(BUILD)/%.o: src/%.c include/studio_text_shaper.h
	@mkdir -p $(BUILD)
	$(CC) $(CPPFLAGS) $(CFLAGS) -c $< -o $@

$(TARGET): $(OBJ)
	$(CC) -shared -o $@ $(OBJ) $(LIBS)

clean:
	rm -rf $(BUILD)
